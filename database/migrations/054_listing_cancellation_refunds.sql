BEGIN;
CREATE TABLE public.listing_cancellations (
 id uuid PRIMARY KEY DEFAULT uuidv7(), listing_id uuid NOT NULL REFERENCES public.listings(id),
 listing_version integer NOT NULL, requested_by uuid NOT NULL REFERENCES public.users(id), reason text NOT NULL,
 status text NOT NULL DEFAULT 'proposed' CHECK(status IN ('proposed','approved','rejected','executed')),
 version integer NOT NULL DEFAULT 1, decided_by uuid REFERENCES public.users(id), decision_reason text,
 created_at timestamptz NOT NULL DEFAULT now(), executed_at timestamptz,
 CHECK(decided_by IS NULL OR decided_by<>requested_by)
);
CREATE UNIQUE INDEX uq_open_listing_cancellation ON public.listing_cancellations(listing_id) WHERE status IN ('proposed','approved','executed');
INSERT INTO public.system_settings(key,value,value_type,category,is_editable) VALUES('finance.cancellation_refunds_enabled','false','boolean','finance',false) ON CONFLICT(key) DO NOTHING;
CREATE FUNCTION public.cancellation_enabled() RETURNS boolean LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $$ SELECT coalesce((SELECT value='true'::jsonb FROM public.system_settings WHERE key='finance.cancellation_refunds_enabled'),false) $$;
CREATE FUNCTION public.cancellation_preflight(p_listing uuid) RETURNS uuid LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE l public.listings%ROWTYPE; esc uuid; total numeric; bal numeric;
BEGIN
 SELECT * INTO l FROM public.listings WHERE id=p_listing FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF l.status NOT IN ('approved','live') THEN RAISE EXCEPTION 'listing not cancellable'; END IF;
 IF EXISTS(SELECT 1 FROM public.funding_requests WHERE listing_id=l.id AND status IN ('proposed','approved')) OR EXISTS(SELECT 1 FROM public.shipments sh JOIN public.listing_versions v ON v.id=sh.listing_version_id JOIN public.shipment_steps st ON st.shipment_id=sh.id WHERE v.listing_id=l.id AND st.status<>'pending') OR EXISTS(SELECT 1 FROM public.shipments sh JOIN public.listing_versions v ON v.id=sh.listing_version_id JOIN public.shipment_expenses e ON e.shipment_id=sh.id WHERE v.listing_id=l.id AND e.status<>'planned') OR EXISTS(SELECT 1 FROM public.shipments sh JOIN public.listing_versions v ON v.id=sh.listing_version_id JOIN public.shipment_sales s ON s.shipment_id=sh.id WHERE v.listing_id=l.id) OR EXISTS(SELECT 1 FROM public.settlements WHERE listing_id=l.id) THEN RAISE EXCEPTION 'financial policy review required'; END IF;
 IF EXISTS(SELECT 1 FROM public.contribution_refunds WHERE listing_id=l.id) THEN RAISE EXCEPTION 'existing refunds require review'; END IF;
 IF EXISTS(SELECT 1 FROM public.contributions c JOIN public.parties p ON p.id=c.party_id JOIN public.users u ON u.id=p.user_id WHERE c.listing_id=l.id AND (p.status<>'active' OR p.kyc_status<>'approved' OR u.status<>'active' OR EXISTS(SELECT 1 FROM public.party_restrictions x WHERE x.party_id=p.id AND x.restriction_type IN ('wallet_hold','account_suspension','withdrawal_block') AND x.effective_from<=now() AND (x.effective_to IS NULL OR x.effective_to>now()) AND x.released_at IS NULL))) THEN RAISE EXCEPTION 'restricted refund destination requires review'; END IF;
 SELECT id INTO esc FROM public.ledger_accounts WHERE listing_id=l.id AND kind='escrow';
 SELECT coalesce(sum(amount_cents),0) INTO total FROM public.contributions WHERE listing_id=l.id;
 SELECT balance_cents INTO bal FROM public.ledger_balances WHERE account_id=esc;
 IF esc IS NULL OR bal IS DISTINCT FROM total THEN RAISE EXCEPTION 'escrow mismatch'; END IF;
 RETURN esc;
END $$;
CREATE FUNCTION public.cancellation_command(p_actor uuid,p_listing uuid,p_request uuid,p_version integer,p_action text,p_reason text) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE l public.listings%ROWTYPE; r public.listing_cancellations%ROWTYPE; c record; esc uuid; jid uuid;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 IF p_action IS NULL OR p_action NOT IN ('propose','approve','reject','execute') OR p_version IS NULL OR p_version<1 OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 THEN RAISE EXCEPTION 'invalid command' USING ERRCODE='22023'; END IF;
 SELECT * INTO l FROM public.listings WHERE id=p_listing FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF p_action='propose' THEN
 IF l.version<>p_version THEN RAISE EXCEPTION 'stale listing' USING ERRCODE='40001'; END IF;
 PERFORM public.cancellation_preflight(l.id);
 INSERT INTO public.listing_cancellations(listing_id,listing_version,requested_by,reason) VALUES(l.id,l.version,p_actor,btrim(p_reason)) RETURNING * INTO r;
 ELSE
 SELECT * INTO r FROM public.listing_cancellations WHERE id=p_request AND listing_id=l.id FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF NOT public.common_is_owner(p_actor) OR p_actor=r.requested_by THEN RAISE EXCEPTION 'independent owner required' USING ERRCODE='42501'; END IF;
 IF p_action='execute' AND r.status='executed' THEN RETURN jsonb_build_object('id',r.id,'status',r.status,'version',r.version,'replayed',true); END IF;
 IF r.version<>p_version THEN RAISE EXCEPTION 'stale cancellation' USING ERRCODE='40001'; END IF;
 IF p_action IN ('approve','reject') AND r.status='proposed' THEN
 IF p_action='approve' THEN
 IF l.version<>r.listing_version THEN RAISE EXCEPTION 'listing changed' USING ERRCODE='40001'; END IF;
 PERFORM public.cancellation_preflight(l.id);
 END IF;
 UPDATE public.listing_cancellations SET status=CASE WHEN p_action='approve' THEN 'approved' ELSE 'rejected' END,version=version+1,decided_by=p_actor,decision_reason=btrim(p_reason) WHERE id=r.id RETURNING * INTO r;
 ELSIF p_action='execute' AND r.status='approved' THEN
 IF NOT public.cancellation_enabled() OR NOT public.internal_funding_enabled() THEN RAISE EXCEPTION 'cancellation execution disabled' USING ERRCODE='55000'; END IF;
 IF l.version<>r.listing_version THEN RAISE EXCEPTION 'listing changed' USING ERRCODE='40001'; END IF;
 esc:=public.cancellation_preflight(l.id);
 FOR c IN SELECT * FROM public.contributions WHERE listing_id=l.id ORDER BY source_account_id,id LOOP
 jid:=public.ledger_post('listing_contribution_refund','refund:'||c.id,jsonb_build_array(jsonb_build_object('account_id',esc,'amount_cents',(-c.amount_cents)::text),jsonb_build_object('account_id',c.source_account_id,'amount_cents',c.amount_cents::text)),r.id::text,btrim(p_reason),p_actor,c.ledger_transaction_id);
 INSERT INTO public.contribution_refunds(contribution_id,listing_id,amount_cents,ledger_transaction_id,reason,created_by) VALUES(c.id,l.id,c.amount_cents,jid,btrim(p_reason),p_actor);
 END LOOP;
 IF (SELECT balance_cents FROM public.ledger_balances WHERE account_id=esc) IS DISTINCT FROM 0::numeric THEN RAISE EXCEPTION 'refund reconciliation failed'; END IF;
 UPDATE public.listing_cancellations SET status='executed',version=version+1,executed_at=now() WHERE id=r.id RETURNING * INTO r;
 UPDATE public.listings SET status='cancelled',version=version+1 WHERE id=l.id;
 ELSE RAISE EXCEPTION 'invalid cancellation state' USING ERRCODE='40001'; END IF;
 END IF;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(p_actor,'user','cancellation.'||p_action,'listing_cancellation',r.id,jsonb_build_object('reason',btrim(p_reason),'listingId',l.id));
 RETURN jsonb_build_object('id',r.id,'status',r.status,'version',r.version,'replayed',false);
END $$;
CREATE FUNCTION public.guard_cancellation_refund() RETURNS trigger LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 IF NOT public.cancellation_enabled() OR NOT public.internal_funding_enabled() OR NOT EXISTS(SELECT 1 FROM public.listing_cancellations r JOIN public.contributions c ON c.listing_id=r.listing_id JOIN public.ledger_transactions t ON t.id=NEW.ledger_transaction_id WHERE r.listing_id=NEW.listing_id AND r.status='approved' AND c.id=NEW.contribution_id AND c.amount_cents=NEW.amount_cents AND t.status='posted' AND t.kind='listing_contribution_refund' AND t.reference=r.id::text AND t.reverses_transaction_id=c.ledger_transaction_id AND t.created_by=NEW.created_by) THEN RAISE EXCEPTION 'approved exact refund required'; END IF;
 RETURN NEW;
END $$;
DROP TRIGGER gate_contribution_refunds ON public.contribution_refunds;
CREATE TRIGGER gate_contribution_refunds BEFORE INSERT ON public.contribution_refunds FOR EACH ROW EXECUTE FUNCTION public.guard_cancellation_refund();
CREATE FUNCTION public.guard_cancelled_listing() RETURNS trigger LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 IF OLD.status='cancelled' THEN RAISE EXCEPTION 'cancelled listing immutable'; END IF;
 IF NEW.status='cancelled' THEN
 IF OLD.status NOT IN ('approved','live') OR NOT public.cancellation_enabled() OR NOT EXISTS(SELECT 1 FROM public.listing_cancellations WHERE listing_id=OLD.id AND status='executed') OR (to_jsonb(NEW)-'status'-'version') IS DISTINCT FROM (to_jsonb(OLD)-'status'-'version') OR NEW.version<>OLD.version+1 THEN RAISE EXCEPTION 'invalid cancellation transition'; END IF;
 END IF;
 RETURN NEW;
END $$;
CREATE OR REPLACE FUNCTION trade_guard_listing() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
 IF TG_OP='UPDATE' AND NEW.status='cancelled' THEN RETURN NEW; END IF;
 IF NEW.status NOT IN ('draft','in_review','returned','rejected','awaiting_terms','approved','withdrawn','live') OR (NEW.status='live')<>(NEW.live_at IS NOT NULL) OR NEW.completed_at IS NOT NULL THEN RAISE EXCEPTION 'live funding adapter not enabled'; END IF;
 IF TG_OP='INSERT' THEN
   IF NEW.status<>'draft' OR NEW.approved_version_id IS NOT NULL THEN RAISE EXCEPTION 'listing must start draft'; END IF;
   RETURN NEW;
 END IF;
 IF OLD.manager_party_id<>NEW.manager_party_id OR OLD.listing_number<>NEW.listing_number OR OLD.created_by<>NEW.created_by THEN RAISE EXCEPTION 'listing identity immutable'; END IF;
 IF NEW.current_revision<>OLD.current_revision AND (OLD.status<>'draft' OR NEW.status<>'draft' OR NEW.current_revision<>OLD.current_revision+1) THEN RAISE EXCEPTION 'invalid revision change'; END IF;
 IF NEW.status<>OLD.status AND NOT ((OLD.status='draft' AND NEW.status IN ('in_review','withdrawn')) OR (OLD.status='in_review' AND NEW.status IN ('approved','returned','rejected','withdrawn')) OR (OLD.status='rejected' AND NEW.status='returned' AND EXISTS(SELECT 1 FROM public.listing_versions v JOIN public.approval_subjects sub ON sub.listing_version_id=v.id JOIN public.approval_requests ar ON ar.subject_id=sub.id WHERE v.listing_id=OLD.id AND v.revision=OLD.current_revision AND ar.status='returned')) OR (OLD.status='approved' AND NEW.status='withdrawn' AND NOT EXISTS(SELECT 1 FROM contributions WHERE listing_id=OLD.id)) OR (OLD.status='approved' AND NEW.status='live') OR (OLD.status IN ('returned','awaiting_terms') AND NEW.status IN ('draft','withdrawn'))) THEN RAISE EXCEPTION 'invalid listing transition'; END IF;
 IF NEW.status IN ('approved','live') THEN
 IF NOT EXISTS(SELECT 1 FROM listing_versions v JOIN approval_subjects s ON s.listing_version_id=v.id JOIN approval_requests r ON r.subject_id=s.id JOIN financial_rule_versions fr ON fr.id=v.financial_rule_version_id WHERE v.id=NEW.approved_version_id AND v.listing_id=NEW.id AND v.revision=NEW.current_revision AND r.status='approved' AND fr.status='approved' AND fr.effective_from<=now() AND (fr.effective_to IS NULL OR fr.effective_to>now())) THEN RAISE EXCEPTION 'approved review and financial rule required'; END IF;
 IF NEW.status='live' THEN
   IF OLD.status='live' AND (NEW.live_at IS DISTINCT FROM OLD.live_at OR NEW.approved_version_id IS DISTINCT FROM OLD.approved_version_id) THEN RAISE EXCEPTION 'live identity immutable'; END IF;
   IF NOT EXISTS(SELECT 1 FROM listing_versions lv JOIN contributions c ON c.listing_version_id=lv.id AND c.listing_id=NEW.id AND c.source='manager' AND c.party_id=NEW.manager_party_id WHERE lv.id=NEW.approved_version_id AND c.amount_cents=ceil(lv.funding_target_cents::numeric*lv.manager_capital_pct/100) AND NOT EXISTS(SELECT 1 FROM contribution_refunds WHERE contribution_id=c.id)) THEN RAISE EXCEPTION 'manager deposit required'; END IF;
 END IF;
 ELSIF NEW.status='withdrawn' AND OLD.status IN ('approved','withdrawn') AND NEW.approved_version_id IS NOT DISTINCT FROM OLD.approved_version_id THEN NULL;
 ELSIF NEW.approved_version_id IS NOT NULL THEN RAISE EXCEPTION 'unexpected approved revision'; END IF;
 IF NEW.status IN ('returned','rejected') AND OLD.status='in_review' AND NOT EXISTS(SELECT 1 FROM listing_versions v JOIN approval_subjects s ON s.listing_version_id=v.id JOIN approval_requests r ON r.subject_id=s.id WHERE v.listing_id=NEW.id AND v.revision=NEW.current_revision AND ((NEW.status='returned' AND r.status='returned') OR (NEW.status='rejected' AND r.status IN ('rejected','cancelled')))) THEN RAISE EXCEPTION 'terminal review required'; END IF;
 IF NEW.status='in_review' AND NOT EXISTS(SELECT 1 FROM listing_versions WHERE listing_id=NEW.id AND revision=NEW.current_revision) THEN RAISE EXCEPTION 'missing listing revision'; END IF;
 IF NEW.status='in_review' AND OLD.status='draft' AND EXISTS(SELECT 1 FROM listing_versions v JOIN approval_subjects s ON s.listing_version_id=v.id JOIN approval_requests r ON r.subject_id=s.id WHERE v.listing_id=NEW.id AND v.revision=NEW.current_revision) THEN RAISE EXCEPTION 'new revision required after review'; END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER guard_cancelled_listing BEFORE UPDATE ON public.listings FOR EACH ROW EXECUTE FUNCTION public.guard_cancelled_listing();
REVOKE ALL ON FUNCTION public.cancellation_enabled(),public.cancellation_preflight(uuid),public.cancellation_command(uuid,uuid,uuid,integer,text,text),public.guard_cancellation_refund(),public.guard_cancelled_listing() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.cancellation_command(uuid,uuid,uuid,integer,text,text) TO shehnat_api_trade;
COMMIT;
