BEGIN;
-- Only migration/test owners may configure this gate; no app role may write it.
INSERT INTO public.system_settings(key,value,value_type,category,is_editable)
VALUES('finance.shareholder_funding_enabled','false','boolean','finance',false) ON CONFLICT(key) DO NOTHING;
CREATE FUNCTION public.shareholder_funding_enabled() RETURNS boolean LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT coalesce((SELECT value='true'::jsonb FROM public.system_settings WHERE key='finance.shareholder_funding_enabled'),false)
$$;
REVOKE ALL ON FUNCTION public.shareholder_funding_enabled() FROM PUBLIC;
-- Separate from immutable submitted plans. This is the authoritative approved relationship and waiver,
-- not the historical draft-only listing_deposit_waivers table.
CREATE TABLE public.listing_shareholder_approvals (
 listing_version_id uuid PRIMARY KEY REFERENCES public.listing_versions(id),
 approval_request_id uuid NOT NULL UNIQUE REFERENCES public.approval_requests(id),
 manager_shareholder boolean NOT NULL,
 buyer_party_id uuid REFERENCES public.parties(id),
 approved_by uuid NOT NULL REFERENCES public.users(id),
 rule_version_id uuid NOT NULL REFERENCES public.financial_rule_versions(id),
 shareholder_share_bps integer NOT NULL CHECK(shareholder_share_bps BETWEEN 0 AND 10000),
 waiver_authorized_by uuid REFERENCES public.users(id),
 waiver_reason text,
 stand_in_bps integer,
 stand_in_cents bigint,
 locked_at timestamptz NOT NULL DEFAULT now(),
 CHECK(manager_shareholder OR buyer_party_id IS NOT NULL),
 CHECK((waiver_authorized_by IS NULL AND waiver_reason IS NULL AND stand_in_bps IS NULL AND stand_in_cents IS NULL)
 OR (waiver_authorized_by IS NOT NULL AND waiver_authorized_by<>approved_by AND buyer_party_id IS NOT NULL AND nullif(btrim(waiver_reason),'') IS NOT NULL AND stand_in_bps IS NOT NULL AND stand_in_bps BETWEEN 1 AND 10000 AND stand_in_cents IS NOT NULL AND stand_in_cents>0))
);
ALTER TABLE public.listing_shareholder_approvals ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.listing_shareholder_approvals FROM PUBLIC;
CREATE TRIGGER immutable_shareholder_approval BEFORE UPDATE OR DELETE ON public.listing_shareholder_approvals FOR EACH ROW EXECUTE FUNCTION public.common_reject_mutation();
CREATE UNIQUE INDEX uq_waiver_stand_in_listing ON public.funding_requests(listing_id) WHERE request_type='waiver_stand_in';
CREATE FUNCTION public.shareholder_lock_approval(p_request uuid,p_actor uuid) RETURNS void LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE r public.approval_requests%ROWTYPE; l public.listings%ROWTYPE; v public.listing_versions%ROWTYPE; x public.listing_shareholder_reviews%ROWTYPE; fr public.financial_rule_versions%ROWTYPE; manager_sh boolean; share_bps integer; stand_bps integer; stand_amount numeric;
BEGIN
 SELECT * INTO STRICT r FROM public.approval_requests WHERE id=p_request AND subject_type='listing_review' AND status='approved' FOR UPDATE;
 SELECT lv.* INTO STRICT v FROM public.approval_subjects s JOIN public.listing_versions lv ON lv.id=s.listing_version_id WHERE s.id=r.subject_id;
 SELECT * INTO STRICT l FROM public.listings WHERE id=v.listing_id FOR UPDATE;
 IF l.status<>'in_review' OR l.current_revision<>v.revision THEN RAISE EXCEPTION 'stale_review' USING ERRCODE='40001'; END IF;
 SELECT * INTO x FROM public.listing_shareholder_reviews WHERE listing_version_id=v.id FOR UPDATE;
 PERFORM 1 FROM public.parties WHERE id IN (l.manager_party_id,x.buyer_party_id) ORDER BY id FOR UPDATE NOWAIT;
 SELECT EXISTS(SELECT 1 FROM public.party_roles WHERE party_id=l.manager_party_id AND role_code='shareholder' AND status='active') INTO manager_sh;
 IF NOT manager_sh AND x.buyer_party_id IS NULL AND NOT coalesce(x.waiver_requested,false) THEN RETURN; END IF;
 IF NOT public.shareholder_funding_enabled() THEN RAISE EXCEPTION 'shareholder_policy_not_activated' USING ERRCODE='23514'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.approval_actions WHERE request_id=r.id AND actor_id=p_actor AND action='approve' AND step_id=r.current_step_id) OR NOT public.common_can_review(p_actor,r.current_step_id) OR p_actor=r.requested_by THEN RAISE EXCEPTION 'independent approval required' USING ERRCODE='42501'; END IF;
 PERFORM 1 FROM public.users u JOIN public.parties p ON p.user_id=u.id WHERE p.id IN(l.manager_party_id,x.buyer_party_id) ORDER BY u.id FOR SHARE OF u NOWAIT;
 PERFORM 1 FROM public.party_roles WHERE party_id IN(l.manager_party_id,x.buyer_party_id) ORDER BY id FOR SHARE NOWAIT;
 IF (manager_sh AND NOT public.shareholder_eligible(l.manager_party_id)) OR (x.buyer_party_id IS NOT NULL AND (NOT public.shareholder_eligible(x.buyer_party_id) OR NOT EXISTS(SELECT 1 FROM public.party_roles WHERE party_id=x.buyer_party_id AND role_code='shareholder' AND status='active'))) THEN RAISE EXCEPTION 'shareholder_not_eligible' USING ERRCODE='23514'; END IF;
 SELECT * INTO STRICT fr FROM public.financial_rule_versions WHERE id=v.financial_rule_version_id AND status='approved' AND effective_from<=now() AND (effective_to IS NULL OR effective_to>now()) FOR SHARE NOWAIT;
 IF (SELECT outcome FROM public.listing_market_assessments WHERE listing_version_id=v.id ORDER BY created_at DESC,id DESC LIMIT 1) IS DISTINCT FROM 'acceptable' THEN RAISE EXCEPTION 'acceptable market assessment required'; END IF;
 -- Explicit approved rule parameters only; no default or rounding policy is assumed.
 IF jsonb_typeof(fr.parameters->'shareholderShareBps') IS DISTINCT FROM 'number' OR coalesce(fr.parameters->>'shareholderShareBps','') !~ '^(0|[1-9][0-9]{0,4})$' THEN RAISE EXCEPTION 'shareholder rule parameters unavailable' USING ERRCODE='23514'; END IF;
 share_bps:=(fr.parameters->>'shareholderShareBps')::integer;
 IF share_bps>10000 THEN RAISE EXCEPTION 'invalid shareholder share' USING ERRCODE='23514'; END IF;
 IF coalesce(x.waiver_requested,false) THEN
   IF NOT public.internal_funding_enabled() OR NOT public.treasury_funding_enabled() THEN RAISE EXCEPTION 'treasury execution disabled'; END IF;
   IF x.waiver_authorized_by IS NULL OR x.waiver_authorized_by=p_actor OR x.buyer_party_id IS NULL OR NOT public.treasury_staff(x.waiver_authorized_by) THEN RAISE EXCEPTION 'independent active waiver authorization required' USING ERRCODE='42501'; END IF;
   PERFORM 1 FROM public.users WHERE id=x.waiver_authorized_by FOR SHARE NOWAIT;
   IF jsonb_typeof(fr.parameters->'waiverStandInBps') IS DISTINCT FROM 'number' OR coalesce(fr.parameters->>'waiverStandInBps','') !~ '^[1-9][0-9]{0,4}$' THEN RAISE EXCEPTION 'stand-in rule parameters unavailable' USING ERRCODE='23514'; END IF;
   stand_bps:=(fr.parameters->>'waiverStandInBps')::integer;
   stand_amount:=v.funding_target_cents::numeric*stand_bps/10000;
   IF stand_bps>10000 OR stand_amount<>trunc(stand_amount) OR stand_amount<=0 THEN RAISE EXCEPTION 'stand-in requires approved exact-cent terms' USING ERRCODE='23514'; END IF;
 END IF;
 INSERT INTO public.listing_shareholder_approvals(listing_version_id,approval_request_id,manager_shareholder,buyer_party_id,approved_by,rule_version_id,shareholder_share_bps,waiver_authorized_by,waiver_reason,stand_in_bps,stand_in_cents)
 VALUES(v.id,r.id,manager_sh,x.buyer_party_id,p_actor,fr.id,share_bps,x.waiver_authorized_by,x.waiver_reason,stand_bps,stand_amount);
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(p_actor,'user','listing.shareholder_locked','listing',l.id,jsonb_build_object('listingVersionId',v.id,'approvalRequestId',r.id,'ruleVersionId',fr.id,'waiverAuthorizedBy',x.waiver_authorized_by,'standInCents',stand_amount));
END $$;
REVOKE ALL ON FUNCTION public.shareholder_lock_approval(uuid,uuid) FROM PUBLIC;

CREATE FUNCTION public.shareholder_waiver_request_valid(p_listing uuid,p_version uuid,p_approval uuid,p_amount bigint,p_authorizer uuid) RETURNS boolean LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT public.shareholder_funding_enabled() AND public.internal_funding_enabled() AND public.treasury_funding_enabled() AND EXISTS(
 SELECT 1 FROM public.listings l JOIN public.listing_shareholder_approvals s ON s.listing_version_id=l.approved_version_id JOIN public.approval_requests r ON r.id=s.approval_request_id
 WHERE l.id=p_listing AND l.status='approved' AND s.listing_version_id=p_version AND s.approval_request_id=p_approval AND s.stand_in_cents=p_amount AND s.waiver_authorized_by=p_authorizer AND r.status='approved' AND s.approved_by<>p_authorizer)
$$;
REVOKE ALL ON FUNCTION public.shareholder_waiver_request_valid(uuid,uuid,uuid,bigint,uuid) FROM PUBLIC;

CREATE OR REPLACE FUNCTION public.guard_shareholder_review_release() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $guard$
BEGIN
 IF OLD.status='in_review' AND NEW.status='approved' THEN
   PERFORM 1 FROM public.parties WHERE id=NEW.manager_party_id FOR UPDATE NOWAIT;
   IF EXISTS(SELECT 1 FROM public.listing_shareholder_reviews x JOIN public.listing_versions v ON v.id=x.listing_version_id WHERE v.listing_id=NEW.id AND v.revision=NEW.current_revision AND (x.buyer_party_id IS NOT NULL OR x.waiver_requested)) OR EXISTS(SELECT 1 FROM public.party_roles r WHERE r.party_id=NEW.manager_party_id AND r.role_code='shareholder' AND r.status='active') THEN
     IF NOT public.shareholder_funding_enabled() OR NOT EXISTS(SELECT 1 FROM public.listing_shareholder_approvals s WHERE s.listing_version_id=NEW.approved_version_id) THEN RAISE EXCEPTION 'shareholder_policy_not_activated' USING ERRCODE='23514'; END IF;
   END IF;
 END IF;
 IF NEW.status='live' AND OLD.status IS DISTINCT FROM NEW.status AND EXISTS(SELECT 1 FROM public.listing_shareholder_approvals s WHERE s.listing_version_id=NEW.approved_version_id) AND NOT public.shareholder_funding_enabled() THEN RAISE EXCEPTION 'shareholder_policy_not_activated' USING ERRCODE='23514'; END IF;
 RETURN NEW;
END $guard$;
CREATE OR REPLACE FUNCTION public.guard_treasury_request() RETURNS trigger LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 IF NEW.request_type='waiver_stand_in' THEN
   IF TG_OP='INSERT' THEN
     IF NEW.status<>'proposed' OR NEW.approval_request_id IS NOT NULL OR NOT EXISTS(SELECT 1 FROM public.listing_shareholder_approvals s WHERE s.listing_version_id=NEW.listing_version_id AND public.shareholder_waiver_request_valid(NEW.listing_id,NEW.listing_version_id,s.approval_request_id,NEW.amount_cents,NEW.requested_by)) THEN RAISE EXCEPTION 'invalid waiver funding request'; END IF;
   ELSE
     IF OLD.request_type<>'waiver_stand_in' OR (to_jsonb(NEW)-'status'-'approval_request_id') IS DISTINCT FROM (to_jsonb(OLD)-'status'-'approval_request_id') OR NOT public.shareholder_waiver_request_valid(NEW.listing_id,NEW.listing_version_id,NEW.approval_request_id,NEW.amount_cents,NEW.requested_by) THEN RAISE EXCEPTION 'invalid waiver funding transition'; END IF;
     IF NOT ((OLD.status='proposed' AND OLD.approval_request_id IS NULL AND NEW.status='approved') OR (OLD.status='approved' AND NEW.status='executed' AND NEW.approval_request_id=OLD.approval_request_id AND EXISTS(SELECT 1 FROM public.contributions c WHERE c.funding_request_id=NEW.id AND c.source='treasury' AND c.amount_cents=NEW.amount_cents))) THEN RAISE EXCEPTION 'invalid waiver funding transition'; END IF;
   END IF;
   RETURN NEW;
 END IF;
 IF TG_OP='UPDATE' AND OLD.request_type='overdue_fill' AND OLD.status='approved' AND NEW.status='cancelled' AND (to_jsonb(NEW)-'status') IS NOT DISTINCT FROM (to_jsonb(OLD)-'status') AND NOT EXISTS(SELECT 1 FROM public.contributions WHERE funding_request_id=OLD.id) THEN RETURN NEW; END IF;
 IF TG_OP='INSERT' THEN
 IF NEW.status<>'proposed' OR NEW.approval_request_id IS NOT NULL THEN RAISE EXCEPTION 'invalid initial funding request'; END IF;
 IF NEW.request_type='overdue_fill' THEN
 IF NOT treasury_staff(NEW.requested_by) THEN RAISE EXCEPTION 'finance staff required'; END IF;
 PERFORM treasury_validate_overdue(NEW.listing_id,NEW.listing_version_id,NEW.amount_cents);
 END IF;
 RETURN NEW;
 END IF;
 IF (to_jsonb(NEW)-'status'-'approval_request_id') IS DISTINCT FROM (to_jsonb(OLD)-'status'-'approval_request_id') THEN RAISE EXCEPTION 'funding request immutable'; END IF;
 IF OLD.request_type<>'overdue_fill' THEN RAISE EXCEPTION 'other treasury flows disabled'; END IF;
 IF OLD.approval_request_id IS NOT NULL AND NEW.approval_request_id IS DISTINCT FROM OLD.approval_request_id THEN RAISE EXCEPTION 'approval link immutable'; END IF;
 IF NEW.approval_request_id IS NULL OR NOT EXISTS(SELECT 1 FROM public.approval_requests r JOIN public.approval_subjects s ON s.id=r.subject_id WHERE r.id=NEW.approval_request_id AND s.funding_request_id=NEW.id AND r.subject_type='treasury_funding') THEN RAISE EXCEPTION 'typed approval link required'; END IF;
 IF OLD.status='proposed' AND NEW.status='proposed' AND OLD.approval_request_id IS NULL THEN RETURN NEW; END IF;
 IF OLD.status='proposed' AND NEW.status='approved' AND EXISTS(SELECT 1 FROM public.approval_requests WHERE id=NEW.approval_request_id AND status='approved') THEN RETURN NEW; END IF;
 IF OLD.status='proposed' AND NEW.status='rejected' AND EXISTS(SELECT 1 FROM public.approval_requests WHERE id=NEW.approval_request_id AND status IN ('rejected','returned','cancelled')) THEN RETURN NEW; END IF;
 IF OLD.status='approved' AND NEW.status='executed' AND EXISTS(SELECT 1 FROM public.contributions WHERE funding_request_id=NEW.id AND source='treasury' AND amount_cents=NEW.amount_cents) THEN RETURN NEW; END IF;
 RAISE EXCEPTION 'invalid treasury state transition';
END $$;
CREATE OR REPLACE FUNCTION guard_internal_contribution() RETURNS trigger LANGUAGE plpgsql SET search_path=pg_catalog,public AS $$
DECLARE l public.listings%ROWTYPE; v public.listing_versions%ROWTYPE; w uuid; esc uuid; raised numeric; remaining numeric; due numeric;
BEGIN
 IF NOT public.internal_funding_enabled() THEN RAISE EXCEPTION 'internal funding disabled'; END IF;
 IF NEW.source='treasury' THEN
 IF NOT treasury_funding_enabled() THEN RAISE EXCEPTION 'treasury execution disabled'; END IF;
 IF EXISTS(SELECT 1 FROM public.funding_requests WHERE id=NEW.funding_request_id AND request_type='waiver_stand_in') THEN
   PERFORM 1 FROM public.listings WHERE id=NEW.listing_id FOR UPDATE;
   IF NOT EXISTS(SELECT 1 FROM public.funding_requests f JOIN public.listing_shareholder_approvals s ON s.listing_version_id=f.listing_version_id WHERE f.id=NEW.funding_request_id AND f.listing_id=NEW.listing_id AND f.listing_version_id=NEW.listing_version_id AND f.amount_cents=NEW.amount_cents AND f.status='approved' AND s.approved_by=NEW.created_by AND public.shareholder_waiver_request_valid(f.listing_id,f.listing_version_id,f.approval_request_id,f.amount_cents,f.requested_by)) OR EXISTS(SELECT 1 FROM public.contributions WHERE listing_id=NEW.listing_id) THEN RAISE EXCEPTION 'approved exact waiver funding required'; END IF;
 ELSE
 IF EXISTS(SELECT 1 FROM public.listing_shareholder_approvals WHERE listing_version_id=NEW.listing_version_id) AND NOT public.shareholder_funding_enabled() THEN RAISE EXCEPTION 'shareholder_policy_not_activated'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.funding_requests f JOIN public.approval_requests r ON r.id=f.approval_request_id WHERE f.id=NEW.funding_request_id AND f.listing_id=NEW.listing_id AND f.listing_version_id=NEW.listing_version_id AND f.amount_cents=NEW.amount_cents AND f.status='approved' AND f.request_type='overdue_fill' AND r.status='approved') OR NOT treasury_staff(NEW.created_by) THEN RAISE EXCEPTION 'approved treasury request required'; END IF;
 PERFORM treasury_validate_overdue(NEW.listing_id,NEW.listing_version_id,NEW.amount_cents);
 END IF;
 SELECT id INTO w FROM public.ledger_accounts WHERE kind='treasury';
 SELECT id INTO esc FROM public.ledger_accounts WHERE kind='escrow' AND listing_id=NEW.listing_id;
 IF w IS NULL OR esc IS NULL OR w IS DISTINCT FROM NEW.source_account_id OR NOT EXISTS(SELECT 1 FROM public.ledger_transactions t WHERE t.id=NEW.ledger_transaction_id AND t.status='posted' AND t.kind='listing_treasury_funding' AND t.reference=NEW.funding_request_id::text AND t.created_by=NEW.created_by AND t.reverses_transaction_id IS NULL) OR (SELECT count(*) FROM public.ledger_entries WHERE transaction_id=NEW.ledger_transaction_id)<>2 OR NOT EXISTS(SELECT 1 FROM public.ledger_entries WHERE transaction_id=NEW.ledger_transaction_id AND account_id=w AND amount_cents=-NEW.amount_cents) OR NOT EXISTS(SELECT 1 FROM public.ledger_entries WHERE transaction_id=NEW.ledger_transaction_id AND account_id=esc AND amount_cents=NEW.amount_cents) THEN RAISE EXCEPTION 'treasury journal mismatch'; END IF;
 RETURN NEW;
 END IF;
 IF NEW.source NOT IN ('manager','investor') THEN RAISE EXCEPTION 'invalid funding source'; END IF;
 SELECT * INTO l FROM public.listings WHERE id=NEW.listing_id FOR UPDATE;
 SELECT * INTO v FROM public.listing_versions WHERE id=l.approved_version_id;
 IF v.id IS DISTINCT FROM NEW.listing_version_id THEN RAISE EXCEPTION 'approved version mismatch'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.financial_rule_versions WHERE id=v.financial_rule_version_id AND status='approved' AND effective_from<=now() AND (effective_to IS NULL OR effective_to>now())) THEN RAISE EXCEPTION 'effective financial rules required'; END IF;
 SELECT id INTO w FROM public.ledger_accounts WHERE kind='wallet' AND party_id=NEW.party_id;
 SELECT id INTO esc FROM public.ledger_accounts WHERE kind='escrow' AND listing_id=l.id;
 IF w IS NULL OR esc IS NULL OR w IS DISTINCT FROM NEW.source_account_id THEN RAISE EXCEPTION 'funding account mismatch'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.parties p JOIN public.users u ON u.id=p.user_id JOIN public.party_roles pr ON pr.party_id=p.id AND pr.role_code=NEW.source AND pr.status='active' WHERE p.id=NEW.party_id AND u.id=NEW.created_by AND u.status='active' AND p.status='active' AND p.kyc_status='approved' AND NOT EXISTS(SELECT 1 FROM public.party_restrictions x WHERE x.party_id=p.id AND x.restriction_type IN ('wallet_hold','account_suspension','investment_block','listing_block') AND effective_from<=now() AND (effective_to IS NULL OR effective_to>now()) AND released_at IS NULL) AND NOT EXISTS(SELECT 1 FROM public.country_restrictions cr WHERE cr.country_id=p.residence_country_id AND cr.restriction_type IN ('investment','all') AND cr.effective_from<=now() AND (cr.effective_to IS NULL OR cr.effective_to>now()) AND cr.revoked_at IS NULL)) THEN RAISE EXCEPTION 'funding party not eligible'; END IF;
 IF EXISTS(SELECT 1 FROM public.listing_deposit_waivers WHERE listing_version_id=v.id) OR EXISTS(SELECT 1 FROM public.listing_parties WHERE listing_version_id=v.id AND is_shareholder) THEN RAISE EXCEPTION 'shareholder or waiver funding disabled'; END IF;
 IF EXISTS(SELECT 1 FROM public.listing_shareholder_approvals s WHERE s.listing_version_id=v.id AND (NOT public.shareholder_funding_enabled() OR (NEW.source='manager' AND s.waiver_authorized_by IS NOT NULL))) THEN RAISE EXCEPTION 'shareholder funding unavailable'; END IF;
 SELECT coalesce(sum(amount_cents),0) INTO raised FROM public.contributions WHERE listing_id=l.id;
 remaining:=v.funding_target_cents-raised;
 IF NEW.source='manager' THEN
   due:=ceil(v.funding_target_cents::numeric*v.manager_capital_pct/100);
   IF l.status<>'approved' OR l.manager_party_id<>NEW.party_id OR raised<>0 OR NEW.amount_cents<>due THEN RAISE EXCEPTION 'invalid manager deposit'; END IF;
 ELSE
   IF l.status<>'live' OR l.manager_party_id=NEW.party_id OR NEW.amount_cents>remaining OR (NEW.amount_cents<v.minimum_investment_cents AND NEW.amount_cents<>remaining) THEN RAISE EXCEPTION 'invalid investor contribution'; END IF;
 END IF;
 IF NOT EXISTS(SELECT 1 FROM public.ledger_transactions t WHERE t.id=NEW.ledger_transaction_id AND t.status='posted' AND t.kind='listing_'||NEW.source||'_funding' AND t.reference=l.id::text AND t.created_by=NEW.created_by AND t.reverses_transaction_id IS NULL) OR (SELECT count(*) FROM public.ledger_entries WHERE transaction_id=NEW.ledger_transaction_id)<>2 OR NOT EXISTS(SELECT 1 FROM public.ledger_entries WHERE transaction_id=NEW.ledger_transaction_id AND account_id=w AND amount_cents=-NEW.amount_cents) OR NOT EXISTS(SELECT 1 FROM public.ledger_entries WHERE transaction_id=NEW.ledger_transaction_id AND account_id=esc AND amount_cents=NEW.amount_cents) THEN RAISE EXCEPTION 'contribution journal mismatch'; END IF;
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
   IF EXISTS(SELECT 1 FROM public.listing_shareholder_approvals s WHERE s.listing_version_id=NEW.approved_version_id AND s.waiver_authorized_by IS NOT NULL) THEN
     IF NOT EXISTS(SELECT 1 FROM public.listing_shareholder_approvals s JOIN public.funding_requests f ON f.listing_version_id=s.listing_version_id AND f.approval_request_id=s.approval_request_id JOIN public.contributions c ON c.funding_request_id=f.id AND c.listing_version_id=s.listing_version_id AND c.listing_id=NEW.id WHERE s.listing_version_id=NEW.approved_version_id AND f.request_type='waiver_stand_in' AND f.status='executed' AND c.source='treasury' AND c.amount_cents=s.stand_in_cents AND NOT EXISTS(SELECT 1 FROM public.contribution_refunds WHERE contribution_id=c.id)) THEN RAISE EXCEPTION 'treasury stand-in required'; END IF;
   ELSIF NOT EXISTS(SELECT 1 FROM listing_versions lv JOIN contributions c ON c.listing_version_id=lv.id AND c.listing_id=NEW.id AND c.source='manager' AND c.party_id=NEW.manager_party_id WHERE lv.id=NEW.approved_version_id AND c.amount_cents=ceil(lv.funding_target_cents::numeric*lv.manager_capital_pct/100) AND NOT EXISTS(SELECT 1 FROM contribution_refunds WHERE contribution_id=c.id)) THEN RAISE EXCEPTION 'manager deposit required'; END IF;
 END IF;
 ELSIF NEW.status='withdrawn' AND OLD.status IN ('approved','withdrawn') AND NEW.approved_version_id IS NOT DISTINCT FROM OLD.approved_version_id THEN NULL;
 ELSIF NEW.approved_version_id IS NOT NULL THEN RAISE EXCEPTION 'unexpected approved revision'; END IF;
 IF NEW.status IN ('returned','rejected') AND OLD.status='in_review' AND NOT EXISTS(SELECT 1 FROM listing_versions v JOIN approval_subjects s ON s.listing_version_id=v.id JOIN approval_requests r ON r.subject_id=s.id WHERE v.listing_id=NEW.id AND v.revision=NEW.current_revision AND ((NEW.status='returned' AND r.status='returned') OR (NEW.status='rejected' AND r.status IN ('rejected','cancelled')))) THEN RAISE EXCEPTION 'terminal review required'; END IF;
 IF NEW.status='in_review' AND NOT EXISTS(SELECT 1 FROM listing_versions WHERE listing_id=NEW.id AND revision=NEW.current_revision) THEN RAISE EXCEPTION 'missing listing revision'; END IF;
 IF NEW.status='in_review' AND OLD.status='draft' AND EXISTS(SELECT 1 FROM listing_versions v JOIN approval_subjects s ON s.listing_version_id=v.id JOIN approval_requests r ON r.subject_id=s.id WHERE v.listing_id=NEW.id AND v.revision=NEW.current_revision) THEN RAISE EXCEPTION 'new revision required after review'; END IF;
 RETURN NEW;
END $$;

CREATE FUNCTION public.shareholder_execute_stand_in(p_listing uuid,p_actor uuid) RETURNS void LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE l public.listings%ROWTYPE; s public.listing_shareholder_approvals%ROWTYPE; f uuid; w uuid; esc uuid; jid uuid; cid uuid;
BEGIN
 SELECT * INTO STRICT l FROM public.listings WHERE id=p_listing FOR UPDATE;
 SELECT * INTO s FROM public.listing_shareholder_approvals WHERE listing_version_id=l.approved_version_id;
 IF s.waiver_authorized_by IS NULL THEN RETURN; END IF;
 IF s.approved_by<>p_actor OR NOT public.shareholder_waiver_request_valid(l.id,s.listing_version_id,s.approval_request_id,s.stand_in_cents,s.waiver_authorized_by) THEN RAISE EXCEPTION 'waiver execution unavailable'; END IF;
 SELECT id INTO STRICT w FROM public.ledger_accounts WHERE kind='treasury';
 SELECT id INTO STRICT esc FROM public.ledger_accounts WHERE kind='escrow' AND listing_id=l.id;
 INSERT INTO public.funding_requests(listing_id,listing_version_id,request_type,amount_cents,reason,requested_by) VALUES(l.id,s.listing_version_id,'waiver_stand_in',s.stand_in_cents,s.waiver_reason,s.waiver_authorized_by) RETURNING id INTO f;
 UPDATE public.funding_requests SET approval_request_id=s.approval_request_id,status='approved' WHERE id=f;
 jid:=public.ledger_post('listing_treasury_funding','waiver:'||s.listing_version_id,jsonb_build_array(jsonb_build_object('account_id',w,'amount_cents',(-s.stand_in_cents)::text),jsonb_build_object('account_id',esc,'amount_cents',s.stand_in_cents::text)),f::text,NULL,p_actor);
 INSERT INTO public.contributions(listing_id,listing_version_id,source,funding_request_id,source_account_id,amount_cents,ledger_transaction_id,created_by) VALUES(l.id,s.listing_version_id,'treasury',f,w,s.stand_in_cents,jid,p_actor) RETURNING id INTO cid;
 UPDATE public.funding_requests SET status='executed' WHERE id=f;
 IF (SELECT balance_cents FROM public.ledger_balances WHERE account_id=esc) IS DISTINCT FROM s.stand_in_cents::numeric THEN RAISE EXCEPTION 'stand-in reconciliation failed'; END IF;
 UPDATE public.listings SET status='live',live_at=now(),version=version+1 WHERE id=l.id;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(p_actor,'user','listing.waiver_funded','contribution',cid,jsonb_build_object('listingId',l.id,'journalId',jid,'fundingRequestId',f));
 INSERT INTO public.outbox_events(event_type,aggregate_type,aggregate_id,dedupe_key,payload) VALUES('listing.funded','listing',l.id,'contribution:'||cid,jsonb_build_object('contributionId',cid,'fullyFunded',s.stand_in_cents=(SELECT funding_target_cents FROM public.listing_versions WHERE id=s.listing_version_id)));
END $$;
REVOKE ALL ON FUNCTION public.shareholder_execute_stand_in(uuid,uuid) FROM PUBLIC;
CREATE OR REPLACE FUNCTION common_apply_approval_action() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE r approval_requests%ROWTYPE; s approval_workflow_steps%ROWTYPE; v application_versions%ROWTYPE; a applications%ROWTYPE; next_step uuid; votes integer; owner_actor boolean; lv listing_versions%ROWTYPE; l listings%ROWTYPE; maker uuid; fr funding_requests%ROWTYPE;
BEGIN
 SELECT * INTO r FROM approval_requests WHERE id=NEW.request_id FOR UPDATE;
 IF r.status IS DISTINCT FROM 'pending' OR r.current_step_id IS DISTINCT FROM NEW.step_id OR r.workflow_id IS DISTINCT FROM NEW.workflow_id THEN RAISE EXCEPTION 'stale approval action'; END IF;
 SELECT * INTO s FROM approval_workflow_steps WHERE id=r.current_step_id;
 IF r.subject_type='treasury_funding' THEN
 SELECT f.* INTO fr FROM approval_subjects sub JOIN funding_requests f ON f.id=sub.funding_request_id WHERE sub.id=r.subject_id FOR UPDATE OF f;
 IF fr.status IS DISTINCT FROM 'proposed' OR fr.approval_request_id IS DISTINCT FROM r.id THEN RAISE EXCEPTION 'stale treasury proposal'; END IF;
 maker:=fr.requested_by;
 ELSIF r.subject_type='listing_review' THEN
 SELECT listing_ver.* INTO lv FROM approval_subjects sub JOIN listing_versions listing_ver ON listing_ver.id=sub.listing_version_id WHERE sub.id=r.subject_id;
 SELECT * INTO l FROM listings WHERE id=lv.listing_id FOR UPDATE;
 IF l.current_revision IS DISTINCT FROM lv.revision OR l.status IS DISTINCT FROM 'in_review' THEN RAISE EXCEPTION 'stale listing revision'; END IF;
 maker:=lv.created_by;
 ELSE
 SELECT av.* INTO v FROM approval_subjects sub JOIN application_versions av ON av.id=sub.application_version_id WHERE sub.id=r.subject_id;
 SELECT * INTO a FROM applications WHERE id=v.application_id FOR UPDATE;
 IF a.current_revision<>v.revision OR a.status NOT IN ('submitted','under_review') THEN RAISE EXCEPTION 'stale application revision'; END IF;
 maker:=v.submitted_by;
 END IF;
 owner_actor:=common_is_owner(NEW.actor_id);
 IF NOT common_can_review(NEW.actor_id,s.id) THEN RAISE EXCEPTION 'actor not authorised for step'; END IF;
 IF s.maker_checker AND NEW.actor_id IN (r.requested_by,maker) THEN RAISE EXCEPTION 'maker cannot decide own request'; END IF;
 IF r.subject_type='listing_review' AND NEW.action IN ('approve','reject','return') AND r.assigned_to IS DISTINCT FROM NEW.actor_id AND NOT (owner_actor AND s.allow_owner_override) THEN RAISE EXCEPTION 'assigned listing reviewer required'; END IF;
 IF r.subject_type='listing_review' AND NEW.action='approve' THEN
 IF NOT EXISTS(SELECT 1 FROM financial_rule_versions WHERE id=lv.financial_rule_version_id AND status='approved' AND effective_from<=now() AND (effective_to IS NULL OR effective_to>now())) THEN RAISE EXCEPTION 'approved effective financial rules required'; END IF;
 IF (SELECT outcome FROM listing_market_assessments WHERE listing_version_id=lv.id ORDER BY created_at DESC,id DESC LIMIT 1) IS DISTINCT FROM 'acceptable' THEN RAISE EXCEPTION 'acceptable market assessment required'; END IF;
 IF NOT EXISTS(SELECT 1 FROM parties p JOIN users u ON u.id=p.user_id JOIN party_roles pr ON pr.party_id=p.id AND pr.role_code='manager' AND pr.status='active' JOIN manager_profiles mp ON mp.party_id=p.id WHERE p.id=l.manager_party_id AND p.status='active' AND p.kyc_status='approved' AND u.status='active' AND mp.exposure_limit IS NOT NULL AND NOT EXISTS(SELECT 1 FROM party_restrictions x WHERE x.party_id=p.id AND x.restriction_type IN ('listing_block','account_suspension') AND x.effective_from<=now() AND (x.effective_to IS NULL OR x.effective_to>now()) AND x.released_at IS NULL)) THEN RAISE EXCEPTION 'manager no longer eligible'; END IF;
 IF EXISTS(SELECT 1 FROM country_restrictions c WHERE ((c.country_id=lv.origin_country_id AND c.restriction_type IN ('shipment_origin','all')) OR (c.country_id=lv.destination_country_id AND c.restriction_type IN ('shipment_destination','all'))) AND c.effective_from<=now() AND (c.effective_to IS NULL OR c.effective_to>now()) AND c.revoked_at IS NULL) THEN RAISE EXCEPTION 'restricted shipment country'; END IF;
 IF EXISTS(SELECT 1 FROM listing_deposit_waivers WHERE listing_version_id=lv.id) OR EXISTS(SELECT 1 FROM listing_parties WHERE listing_version_id=lv.id AND is_shareholder) THEN RAISE EXCEPTION 'shareholder and waiver rules not activated'; END IF;
 END IF;
 IF r.subject_type='treasury_funding' AND NEW.action IN ('approve','reject','return') THEN
 IF NOT treasury_staff(NEW.actor_id) OR NEW.actor_id=fr.requested_by OR (r.assigned_to IS DISTINCT FROM NEW.actor_id AND NOT (owner_actor AND s.allow_owner_override)) THEN RAISE EXCEPTION 'independent assigned finance reviewer required'; END IF;
 IF NEW.action='approve' THEN PERFORM treasury_validate_overdue(fr.listing_id,fr.listing_version_id,fr.amount_cents); END IF;
 END IF;
 IF NEW.action IN ('assign','unassign') THEN
   IF r.assigned_to IS NOT NULL AND r.assigned_to<>NEW.actor_id AND NOT owner_actor THEN RAISE EXCEPTION 'assignment belongs to another reviewer'; END IF;
   IF NEW.action='assign' AND NOT common_can_review(NEW.assignee_id,s.id) THEN RAISE EXCEPTION 'assignee not eligible'; END IF;
   UPDATE approval_requests SET assigned_to=NEW.assignee_id,version=version+1 WHERE id=r.id;
 ELSIF NEW.action='cancel' THEN
   IF NOT owner_actor THEN RAISE EXCEPTION 'only owner cancels approval request'; END IF;
   UPDATE approval_requests SET status='cancelled',decided_at=now(),version=version+1 WHERE id=r.id;
 ELSE
   IF r.assigned_to IS NOT NULL AND r.assigned_to<>NEW.actor_id AND NOT (owner_actor AND s.allow_owner_override) THEN RAISE EXCEPTION 'assigned reviewer required'; END IF;
   IF NEW.action='approve' THEN
     SELECT count(*) INTO votes FROM approval_actions WHERE request_id=r.id AND step_id=s.id AND action='approve';
     IF votes>=s.required_approvals THEN
       SELECT id INTO next_step FROM approval_workflow_steps WHERE workflow_id=r.workflow_id AND sequence_no>s.sequence_no ORDER BY sequence_no LIMIT 1;
       IF next_step IS NULL THEN
         UPDATE approval_requests SET status='approved',decided_at=now(),version=version+1 WHERE id=r.id;
       ELSE
         UPDATE approval_requests SET current_step_id=next_step,assigned_to=NULL,version=version+1 WHERE id=r.id;
       END IF;
     ELSE
       UPDATE approval_requests SET version=version+1 WHERE id=r.id;
     END IF;
   ELSE
     UPDATE approval_requests SET status=CASE NEW.action WHEN 'reject' THEN 'rejected' ELSE 'returned' END,decided_at=now(),version=version+1 WHERE id=r.id;
   END IF;
 END IF;
 IF r.subject_type='listing_review' THEN
   IF (SELECT status FROM approval_requests WHERE id=r.id)='approved' THEN
     PERFORM public.shareholder_lock_approval(r.id,NEW.actor_id);
     UPDATE listings SET status='approved',approved_version_id=lv.id,version=version+1 WHERE id=l.id;
     INSERT INTO ledger_accounts(code,kind,listing_id) VALUES('escrow:'||l.id,'escrow',l.id);
     INSERT INTO outbox_events(event_type,aggregate_type,aggregate_id,dedupe_key) VALUES('listing.approved','listing',l.id,'listing:'||lv.id||':approved');
     PERFORM public.shareholder_execute_stand_in(l.id,NEW.actor_id);
   ELSIF (SELECT status FROM approval_requests WHERE id=r.id) IN ('rejected','returned','cancelled') THEN
     UPDATE listings SET status=CASE WHEN (SELECT status FROM approval_requests WHERE id=r.id)='returned' THEN 'returned' ELSE 'rejected' END,version=version+1 WHERE id=l.id;
     INSERT INTO outbox_events(event_type,aggregate_type,aggregate_id,dedupe_key) VALUES('listing.review_closed','listing',l.id,'listing:'||lv.id||':review_closed');
   END IF;
 END IF;
 IF r.subject_type='treasury_funding' THEN
 IF (SELECT status FROM approval_requests WHERE id=r.id)='approved' THEN UPDATE funding_requests SET status='approved' WHERE id=fr.id;
 ELSIF (SELECT status FROM approval_requests WHERE id=r.id) IN ('rejected','returned','cancelled') THEN UPDATE funding_requests SET status='rejected' WHERE id=fr.id; END IF;
 END IF;
 INSERT INTO audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(NEW.actor_id,'user','approval.'||NEW.action,'approval_request',r.id,jsonb_build_object('action_id',NEW.id,'step_id',s.id));
 RETURN NEW;
END $$;
-- This projection deliberately exposes no shareholder, authorizer or reviewer identity.
CREATE VIEW public.approved_shareholder_disclosure AS
 SELECT s.listing_version_id,true AS shareholder_listing,s.waiver_authorized_by IS NOT NULL AS deposit_waived,
 s.manager_shareholder,s.stand_in_bps,s.stand_in_cents::text AS stand_in_cents,
 s.shareholder_share_bps,(10000-s.shareholder_share_bps) AS reserve_share_bps,
 EXISTS(SELECT 1 FROM public.funding_requests f JOIN public.contributions c ON c.funding_request_id=f.id WHERE f.listing_version_id=s.listing_version_id AND f.request_type='waiver_stand_in' AND f.status='executed' AND c.amount_cents=s.stand_in_cents) AS stand_in_funded,
 EXISTS(SELECT 1 FROM public.funding_requests f JOIN public.contributions c ON c.funding_request_id=f.id JOIN public.contribution_refunds cr ON cr.contribution_id=c.id WHERE f.listing_version_id=s.listing_version_id AND f.request_type='waiver_stand_in') AS stand_in_refunded
 FROM public.listing_shareholder_approvals s;
REVOKE ALL ON public.approved_shareholder_disclosure FROM PUBLIC;
GRANT SELECT ON public.approved_shareholder_disclosure TO shehnat_api_trade;
CREATE OR REPLACE FUNCTION public.trade_lock_listing_detail(p_actor uuid,p_listing uuid,p_staff boolean)
RETURNS public.listings LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE l public.listings%ROWTYPE;
BEGIN
 IF p_staff IS NULL THEN RAISE EXCEPTION 'invalid mode' USING ERRCODE='22023'; END IF;
 IF p_staff THEN
 IF NOT EXISTS(SELECT 1 FROM public.users u JOIN public.user_roles ur ON ur.user_id=u.id AND ur.revoked_at IS NULL JOIN public.roles ro ON ro.id=ur.role_id AND ro.is_active JOIN public.role_permissions rp ON rp.role_id=ro.id JOIN public.permissions pm ON pm.id=rp.permission_id WHERE u.id=p_actor AND u.status='active' AND u.account_type='staff' AND pm.code='listing.review') THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 SELECT x.* INTO l FROM public.listings x JOIN public.listing_versions v ON v.listing_id=x.id AND v.revision=x.current_revision JOIN public.approval_subjects sub ON sub.listing_version_id=v.id JOIN public.approval_requests ar ON ar.subject_id=sub.id JOIN public.approval_workflow_steps s ON s.id=ar.current_step_id WHERE x.id=p_listing AND ((x.status='in_review' AND ar.status='pending') OR (x.status IN ('approved','live','cancelled') AND ar.status='approved' AND x.approved_version_id=v.id)) AND public.common_can_review(p_actor,ar.current_step_id) AND (ar.assigned_to=p_actor OR (public.common_is_owner(p_actor) AND s.allow_owner_override)) FOR SHARE OF x,ar;
 ELSE
 SELECT x.* INTO l FROM public.listings x JOIN public.parties p ON p.id=x.manager_party_id JOIN public.users u ON u.id=p.user_id WHERE x.id=p_listing AND u.id=p_actor AND u.status='active' AND u.account_type='customer' FOR SHARE OF x;
 END IF;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF p_staff THEN INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES(p_actor,'user','listing.review_view','listing',l.id); END IF;
 RETURN l;
END $$;
CREATE OR REPLACE FUNCTION public.staff_shareholder_review(p_actor uuid,p_request uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $read$
DECLARE ar public.approval_requests%ROWTYPE; lv public.listing_versions%ROWTYPE; l public.listings%ROWTYPE; x public.listing_shareholder_reviews%ROWTYPE; items jsonb; owner_actor boolean; finance_actor boolean; rule_params jsonb; amount numeric; bps integer; rules_ready boolean:=false;
BEGIN
 owner_actor:=public.common_is_owner(p_actor);
 SELECT EXISTS(SELECT 1 FROM public.users u JOIN public.user_roles ur ON ur.user_id=u.id AND ur.revoked_at IS NULL JOIN public.roles r ON r.id=ur.role_id AND r.is_active WHERE u.id=p_actor AND u.status='active' AND u.account_type='staff' AND r.code='finance') INTO finance_actor;
 IF NOT(owner_actor OR finance_actor) THEN PERFORM public.trade_read_review(p_actor,p_request); END IF;
 SELECT * INTO ar FROM public.approval_requests WHERE id=p_request AND subject_type='listing_review' FOR SHARE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 SELECT v.* INTO STRICT lv FROM public.approval_subjects sub JOIN public.listing_versions v ON v.id=sub.listing_version_id WHERE sub.id=ar.subject_id;
 SELECT * INTO STRICT l FROM public.listings WHERE id=lv.listing_id FOR SHARE;
 IF ar.status<>'pending' OR l.status<>'in_review' OR l.current_revision<>lv.revision THEN RAISE EXCEPTION 'stale_review' USING ERRCODE='40001'; END IF;
 SELECT * INTO x FROM public.listing_shareholder_reviews WHERE listing_version_id=lv.id;
 SELECT parameters INTO rule_params FROM public.financial_rule_versions WHERE id=lv.financial_rule_version_id AND status='approved' AND effective_from<=now() AND (effective_to IS NULL OR effective_to>now());
 IF jsonb_typeof(rule_params->'shareholderShareBps')='number' AND coalesce(rule_params->>'shareholderShareBps','') ~ '^(0|[1-9][0-9]{0,4})
 IF owner_actor THEN
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.display_name,q.id),'[]'::jsonb) INTO items FROM
 (SELECT p.id,p.display_name FROM public.parties p JOIN public.party_roles r ON r.party_id=p.id AND r.role_code='shareholder' AND r.status='active' WHERE public.shareholder_eligible(p.id) ORDER BY p.display_name,p.id LIMIT 101) q;
 END IF;
 RETURN jsonb_build_object('managerShareholder',EXISTS(SELECT 1 FROM public.party_roles mr WHERE mr.party_id=l.manager_party_id AND mr.role_code='shareholder' AND mr.status='active'),'shareholderListing',(x.buyer_party_id IS NOT NULL OR EXISTS(SELECT 1 FROM public.party_roles mr WHERE mr.party_id=l.manager_party_id AND mr.role_code='shareholder' AND mr.status='active')),'buyerPartyId',x.buyer_party_id,'buyerName',(SELECT display_name FROM public.parties WHERE id=x.buyer_party_id),'buyerEligible',coalesce(public.shareholder_eligible(x.buyer_party_id) AND EXISTS(SELECT 1 FROM public.party_roles WHERE party_id=x.buyer_party_id AND role_code='shareholder' AND status='active'),false),'waiverRequested',coalesce(x.waiver_requested,false),'version',ar.version,'canSelectBuyer',owner_actor,'canAuthorizeWaiver',owner_actor OR finance_actor,'candidates',CASE WHEN jsonb_array_length(items)>100 THEN items-100 ELSE items END,'hasMore',jsonb_array_length(items)>100,'financialExecutionEnabled',public.shareholder_funding_enabled() AND (NOT coalesce(x.waiver_requested,false) OR (public.internal_funding_enabled() AND public.treasury_funding_enabled())),'financialRulesReady',rules_ready,'standInBps',bps,'standInCents',amount::bigint::text,'independentApprover',x.waiver_authorized_by IS DISTINCT FROM p_actor);
END $read$; THEN rules_ready:=(rule_params->>'shareholderShareBps')::integer<=10000; END IF;
 IF x.waiver_requested THEN
   IF jsonb_typeof(rule_params->'waiverStandInBps')='number' AND coalesce(rule_params->>'waiverStandInBps','') ~ '^[1-9][0-9]{0,4}
 IF owner_actor THEN
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.display_name,q.id),'[]'::jsonb) INTO items FROM
 (SELECT p.id,p.display_name FROM public.parties p JOIN public.party_roles r ON r.party_id=p.id AND r.role_code='shareholder' AND r.status='active' WHERE public.shareholder_eligible(p.id) ORDER BY p.display_name,p.id LIMIT 101) q;
 END IF;
 RETURN jsonb_build_object('managerShareholder',EXISTS(SELECT 1 FROM public.party_roles mr WHERE mr.party_id=l.manager_party_id AND mr.role_code='shareholder' AND mr.status='active'),'shareholderListing',(x.buyer_party_id IS NOT NULL OR EXISTS(SELECT 1 FROM public.party_roles mr WHERE mr.party_id=l.manager_party_id AND mr.role_code='shareholder' AND mr.status='active')),'buyerPartyId',x.buyer_party_id,'buyerName',(SELECT display_name FROM public.parties WHERE id=x.buyer_party_id),'buyerEligible',coalesce(public.shareholder_eligible(x.buyer_party_id) AND EXISTS(SELECT 1 FROM public.party_roles WHERE party_id=x.buyer_party_id AND role_code='shareholder' AND status='active'),false),'waiverRequested',coalesce(x.waiver_requested,false),'version',ar.version,'canSelectBuyer',owner_actor,'canAuthorizeWaiver',owner_actor OR finance_actor,'candidates',CASE WHEN jsonb_array_length(items)>100 THEN items-100 ELSE items END,'hasMore',jsonb_array_length(items)>100,'financialExecutionEnabled',false);
END $read$; THEN
     bps:=(rule_params->>'waiverStandInBps')::integer; amount:=lv.funding_target_cents::numeric*bps/10000;
     rules_ready:=rules_ready AND bps<=10000 AND amount=trunc(amount) AND amount>0;
     IF bps>10000 OR amount<>trunc(amount) OR amount<=0 THEN bps:=NULL;amount:=NULL; END IF;
   ELSE rules_ready:=false; END IF;
 END IF;
 items:='[]'::jsonb;
 IF owner_actor THEN
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.display_name,q.id),'[]'::jsonb) INTO items FROM
 (SELECT p.id,p.display_name FROM public.parties p JOIN public.party_roles r ON r.party_id=p.id AND r.role_code='shareholder' AND r.status='active' WHERE public.shareholder_eligible(p.id) ORDER BY p.display_name,p.id LIMIT 101) q;
 END IF;
 RETURN jsonb_build_object('managerShareholder',EXISTS(SELECT 1 FROM public.party_roles mr WHERE mr.party_id=l.manager_party_id AND mr.role_code='shareholder' AND mr.status='active'),'shareholderListing',(x.buyer_party_id IS NOT NULL OR EXISTS(SELECT 1 FROM public.party_roles mr WHERE mr.party_id=l.manager_party_id AND mr.role_code='shareholder' AND mr.status='active')),'buyerPartyId',x.buyer_party_id,'buyerName',(SELECT display_name FROM public.parties WHERE id=x.buyer_party_id),'buyerEligible',coalesce(public.shareholder_eligible(x.buyer_party_id) AND EXISTS(SELECT 1 FROM public.party_roles WHERE party_id=x.buyer_party_id AND role_code='shareholder' AND status='active'),false),'waiverRequested',coalesce(x.waiver_requested,false),'version',ar.version,'canSelectBuyer',owner_actor,'canAuthorizeWaiver',owner_actor OR finance_actor,'candidates',CASE WHEN jsonb_array_length(items)>100 THEN items-100 ELSE items END,'hasMore',jsonb_array_length(items)>100,'financialExecutionEnabled',false);
END $read$;
CREATE OR REPLACE FUNCTION public.staff_listing_shareholder_flags(p_actor uuid,p_listing uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $flags$
DECLARE result jsonb;
BEGIN
 IF NOT EXISTS(SELECT 1 FROM public.users u JOIN public.user_roles ur ON ur.user_id=u.id AND ur.revoked_at IS NULL JOIN public.roles ro ON ro.id=ur.role_id AND ro.is_active JOIN public.role_permissions rp ON rp.role_id=ro.id JOIN public.permissions pm ON pm.id=rp.permission_id WHERE u.id=p_actor AND u.status='active' AND u.account_type='staff' AND pm.code='listing.review') THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 SELECT jsonb_build_object('shareholderListing',(x.buyer_party_id IS NOT NULL OR EXISTS(SELECT 1 FROM public.party_roles mr WHERE mr.party_id=l.manager_party_id AND mr.role_code='shareholder' AND mr.status='active')),'managerShareholder',EXISTS(SELECT 1 FROM public.party_roles mr WHERE mr.party_id=l.manager_party_id AND mr.role_code='shareholder' AND mr.status='active'),'waiverRequested',coalesce(x.waiver_requested,false),'financialExecutionEnabled',public.shareholder_funding_enabled() AND (NOT coalesce(x.waiver_requested,false) OR (public.internal_funding_enabled() AND public.treasury_funding_enabled()))) INTO result
 FROM public.listings l JOIN public.listing_versions v ON v.listing_id=l.id AND v.revision=l.current_revision JOIN public.approval_subjects sub ON sub.listing_version_id=v.id JOIN public.approval_requests r ON r.subject_id=sub.id JOIN public.approval_workflow_steps st ON st.id=r.current_step_id LEFT JOIN public.listing_shareholder_reviews x ON x.listing_version_id=v.id
 WHERE l.id=p_listing AND l.status='in_review' AND r.status='pending' AND public.common_can_review(p_actor,r.current_step_id) AND (r.assigned_to IS NULL OR r.assigned_to=p_actor OR (public.common_is_owner(p_actor) AND st.allow_owner_override));
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 RETURN result;
END $flags$;
CREATE OR REPLACE FUNCTION public.staff_listing_shareholder_queue(p_actor uuid) RETURNS SETOF jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $queue$
BEGIN
 IF NOT EXISTS(SELECT 1 FROM public.users u JOIN public.user_roles ur ON ur.user_id=u.id AND ur.revoked_at IS NULL JOIN public.roles ro ON ro.id=ur.role_id AND ro.is_active JOIN public.role_permissions rp ON rp.role_id=ro.id JOIN public.permissions pm ON pm.id=rp.permission_id WHERE u.id=p_actor AND u.status='active' AND u.account_type='staff' AND pm.code='listing.review') THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 RETURN QUERY SELECT jsonb_build_object('id',l.id,'listing_number',l.listing_number,'status',l.status,'version',l.version,'name',v.name,'funding_target_cents',v.funding_target_cents::text,'expected_sale_cents',v.expected_sale_cents::text,'cycle_days',v.cycle_days,'shareholder',jsonb_build_object('shareholderListing',(x.buyer_party_id IS NOT NULL OR EXISTS(SELECT 1 FROM public.party_roles mr WHERE mr.party_id=l.manager_party_id AND mr.role_code='shareholder' AND mr.status='active')),'managerShareholder',EXISTS(SELECT 1 FROM public.party_roles mr WHERE mr.party_id=l.manager_party_id AND mr.role_code='shareholder' AND mr.status='active'),'waiverRequested',coalesce(x.waiver_requested,false),'financialExecutionEnabled',public.shareholder_funding_enabled() AND (NOT coalesce(x.waiver_requested,false) OR (public.internal_funding_enabled() AND public.treasury_funding_enabled()))))
 FROM public.listings l JOIN public.listing_versions v ON v.listing_id=l.id AND v.revision=l.current_revision JOIN public.approval_subjects sub ON sub.listing_version_id=v.id JOIN public.approval_requests r ON r.subject_id=sub.id JOIN public.approval_workflow_steps st ON st.id=r.current_step_id LEFT JOIN public.listing_shareholder_reviews x ON x.listing_version_id=v.id
 WHERE l.status='in_review' AND r.status='pending' AND public.common_can_review(p_actor,r.current_step_id) AND (r.assigned_to IS NULL OR r.assigned_to=p_actor OR (public.common_is_owner(p_actor) AND st.allow_owner_override)) ORDER BY l.created_at,l.id LIMIT 100;
END $queue$;
COMMIT;
