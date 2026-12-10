BEGIN;
SET LOCAL search_path=public,pg_catalog;
-- Explicit deployment gate: false by default, no API can change it.
INSERT INTO system_settings(key,value,value_type,category,is_editable,description) VALUES('finance.internal_funding_enabled','false','boolean','finance',false,'Release gate for manager deposit and investor contributions') ON CONFLICT(key) DO NOTHING;
CREATE FUNCTION internal_funding_enabled() RETURNS boolean LANGUAGE sql STABLE SET search_path=pg_catalog,public AS $$ SELECT coalesce((SELECT value='true'::jsonb FROM public.system_settings WHERE key='finance.internal_funding_enabled'),false) $$;
CREATE UNIQUE INDEX uq_one_manager_deposit ON contributions(listing_id) WHERE source='manager';
-- Exact two-line journal and source/target checks; keep treasury and refund paths disabled.
CREATE FUNCTION guard_internal_contribution() RETURNS trigger LANGUAGE plpgsql SET search_path=pg_catalog,public AS $$
DECLARE l public.listings%ROWTYPE; v public.listing_versions%ROWTYPE; w uuid; esc uuid; raised numeric; remaining numeric; due numeric;
BEGIN
 IF NOT public.internal_funding_enabled() THEN RAISE EXCEPTION 'internal funding disabled'; END IF;
 IF NEW.source NOT IN ('manager','investor') THEN RAISE EXCEPTION 'treasury funding disabled'; END IF;
 SELECT * INTO l FROM public.listings WHERE id=NEW.listing_id FOR UPDATE;
 SELECT * INTO v FROM public.listing_versions WHERE id=l.approved_version_id;
 IF v.id IS DISTINCT FROM NEW.listing_version_id THEN RAISE EXCEPTION 'approved version mismatch'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.financial_rule_versions WHERE id=v.financial_rule_version_id AND status='approved' AND effective_from<=now() AND (effective_to IS NULL OR effective_to>now())) THEN RAISE EXCEPTION 'effective financial rules required'; END IF;
 SELECT id INTO w FROM public.ledger_accounts WHERE kind='wallet' AND party_id=NEW.party_id;
 SELECT id INTO esc FROM public.ledger_accounts WHERE kind='escrow' AND listing_id=l.id;
 IF w IS NULL OR esc IS NULL OR w IS DISTINCT FROM NEW.source_account_id THEN RAISE EXCEPTION 'funding account mismatch'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.parties p JOIN public.users u ON u.id=p.user_id JOIN public.party_roles pr ON pr.party_id=p.id AND pr.role_code=NEW.source AND pr.status='active' WHERE p.id=NEW.party_id AND u.id=NEW.created_by AND u.status='active' AND p.status='active' AND p.kyc_status='approved' AND NOT EXISTS(SELECT 1 FROM public.party_restrictions x WHERE x.party_id=p.id AND x.restriction_type IN ('wallet_hold','account_suspension','investment_block','listing_block') AND effective_from<=now() AND (effective_to IS NULL OR effective_to>now()) AND released_at IS NULL) AND NOT EXISTS(SELECT 1 FROM public.country_restrictions cr WHERE cr.country_id=p.residence_country_id AND cr.restriction_type IN ('investment','all') AND cr.effective_from<=now() AND (cr.effective_to IS NULL OR cr.effective_to>now()) AND cr.revoked_at IS NULL)) THEN RAISE EXCEPTION 'funding party not eligible'; END IF;
 IF EXISTS(SELECT 1 FROM public.listing_deposit_waivers WHERE listing_version_id=v.id) OR EXISTS(SELECT 1 FROM public.listing_parties WHERE listing_version_id=v.id AND is_shareholder) THEN RAISE EXCEPTION 'shareholder or waiver funding disabled'; END IF;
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
DROP TRIGGER gate_contributions ON contributions;
CREATE TRIGGER gate_contributions BEFORE INSERT ON contributions FOR EACH ROW EXECUTE FUNCTION guard_internal_contribution();
CREATE OR REPLACE FUNCTION trade_guard_listing() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
 IF NEW.status NOT IN ('draft','in_review','rejected','awaiting_terms','approved','withdrawn','live') OR (NEW.status='live')<>(NEW.live_at IS NOT NULL) OR NEW.completed_at IS NOT NULL THEN RAISE EXCEPTION 'live funding adapter not enabled'; END IF;
 IF TG_OP='INSERT' THEN
   IF NEW.status<>'draft' OR NEW.approved_version_id IS NOT NULL THEN RAISE EXCEPTION 'listing must start draft'; END IF;
   RETURN NEW;
 END IF;
 IF OLD.manager_party_id<>NEW.manager_party_id OR OLD.listing_number<>NEW.listing_number OR OLD.created_by<>NEW.created_by THEN RAISE EXCEPTION 'listing identity immutable'; END IF;
 IF NEW.current_revision<>OLD.current_revision AND (OLD.status<>'draft' OR NEW.status<>'draft' OR NEW.current_revision<>OLD.current_revision+1) THEN RAISE EXCEPTION 'invalid revision change'; END IF;
 IF NEW.status<>OLD.status AND NOT ((OLD.status='draft' AND NEW.status IN ('in_review','withdrawn')) OR (OLD.status='in_review' AND NEW.status IN ('approved','rejected','withdrawn')) OR (OLD.status='approved' AND NEW.status='live') OR (OLD.status IN ('rejected','awaiting_terms') AND NEW.status IN ('draft','withdrawn'))) THEN RAISE EXCEPTION 'invalid listing transition'; END IF;
 IF NEW.status IN ('approved','live') THEN
 IF NOT EXISTS(SELECT 1 FROM listing_versions v JOIN approval_subjects s ON s.listing_version_id=v.id JOIN approval_requests r ON r.subject_id=s.id JOIN financial_rule_versions fr ON fr.id=v.financial_rule_version_id WHERE v.id=NEW.approved_version_id AND v.listing_id=NEW.id AND v.revision=NEW.current_revision AND r.status='approved' AND fr.status='approved' AND fr.effective_from<=now() AND (fr.effective_to IS NULL OR fr.effective_to>now())) THEN RAISE EXCEPTION 'approved review and financial rule required'; END IF;
 IF NEW.status='live' THEN
   IF OLD.status='live' AND (NEW.live_at IS DISTINCT FROM OLD.live_at OR NEW.approved_version_id IS DISTINCT FROM OLD.approved_version_id) THEN RAISE EXCEPTION 'live identity immutable'; END IF;
   IF NOT EXISTS(SELECT 1 FROM listing_versions lv JOIN contributions c ON c.listing_version_id=lv.id AND c.listing_id=NEW.id AND c.source='manager' AND c.party_id=NEW.manager_party_id WHERE lv.id=NEW.approved_version_id AND c.amount_cents=ceil(lv.funding_target_cents::numeric*lv.manager_capital_pct/100) AND NOT EXISTS(SELECT 1 FROM contribution_refunds WHERE contribution_id=c.id)) THEN RAISE EXCEPTION 'manager deposit required'; END IF;
 END IF;
 ELSIF NEW.approved_version_id IS NOT NULL THEN RAISE EXCEPTION 'unexpected approved revision'; END IF;
 IF NEW.status='rejected' AND OLD.status='in_review' AND NOT EXISTS(SELECT 1 FROM listing_versions v JOIN approval_subjects s ON s.listing_version_id=v.id JOIN approval_requests r ON r.subject_id=s.id WHERE v.listing_id=NEW.id AND v.revision=NEW.current_revision AND r.status IN ('rejected','returned','cancelled')) THEN RAISE EXCEPTION 'terminal review required'; END IF;
 IF NEW.status='in_review' AND NOT EXISTS(SELECT 1 FROM listing_versions WHERE listing_id=NEW.id AND revision=NEW.current_revision) THEN RAISE EXCEPTION 'missing listing revision'; END IF;
 IF NEW.status='in_review' AND OLD.status='draft' AND EXISTS(SELECT 1 FROM listing_versions v JOIN approval_subjects s ON s.listing_version_id=v.id JOIN approval_requests r ON r.subject_id=s.id WHERE v.listing_id=NEW.id AND v.revision=NEW.current_revision) THEN RAISE EXCEPTION 'new revision required after review'; END IF;
 RETURN NEW;
END $$;
-- The only supported internal funding write entry point. Caller identity from trusted service.
CREATE FUNCTION fund_listing(p_listing uuid,p_actor uuid,p_source text,p_amount bigint,p_key text) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public AS $$
DECLARE l public.listings%ROWTYPE; v public.listing_versions%ROWTYPE; p uuid; w uuid; esc uuid; jid uuid; cid uuid; prior record; key text; raised numeric;
BEGIN
 IF NOT public.internal_funding_enabled() THEN RAISE EXCEPTION 'internal funding disabled'; END IF;
 IF p_source NOT IN ('manager','investor') OR p_amount IS NULL OR p_amount<=0 OR p_key IS NULL OR length(p_key) NOT BETWEEN 1 AND 100 THEN RAISE EXCEPTION 'invalid funding command'; END IF;
 SELECT id INTO p FROM public.parties WHERE user_id=p_actor FOR UPDATE;
 IF p IS NULL THEN RAISE EXCEPTION 'party required'; END IF;
 SELECT * INTO l FROM public.listings WHERE id=p_listing FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'listing missing'; END IF;
 key:='fund:'||p_actor||':'||p_key;
 PERFORM pg_advisory_xact_lock(hashtextextended(key,0));
 SELECT c.id,c.listing_id,c.source,c.party_id,c.amount_cents,c.ledger_transaction_id INTO prior FROM public.contributions c JOIN public.ledger_transactions t ON t.id=c.ledger_transaction_id WHERE t.idempotency_key=key;
 IF FOUND THEN
 IF prior.listing_id<>p_listing OR prior.source<>p_source OR prior.party_id<>p OR prior.amount_cents<>p_amount THEN RAISE EXCEPTION 'funding idempotency conflict'; END IF;
 RETURN jsonb_build_object('contributionId',prior.id,'journalId',prior.ledger_transaction_id,'replayed',true);
 END IF;
 SELECT * INTO v FROM public.listing_versions WHERE id=l.approved_version_id;
 IF NOT FOUND THEN RAISE EXCEPTION 'listing not approved'; END IF;
 SELECT id INTO w FROM public.ledger_accounts WHERE party_id=p AND kind='wallet';
 SELECT id INTO esc FROM public.ledger_accounts WHERE listing_id=l.id AND kind='escrow';
 IF w IS NULL OR esc IS NULL THEN RAISE EXCEPTION 'funding accounts missing'; END IF;
 -- Journal and contribution validation are atomic; rejection rolls back the journal.
 jid:=public.ledger_post('listing_'||p_source||'_funding',key,jsonb_build_array(jsonb_build_object('account_id',w,'amount_cents',(-p_amount)::text),jsonb_build_object('account_id',esc,'amount_cents',p_amount::text)),l.id::text,NULL,p_actor);
 INSERT INTO public.contributions(listing_id,listing_version_id,source,party_id,source_account_id,amount_cents,ledger_transaction_id,created_by) VALUES(l.id,v.id,p_source,p,w,p_amount,jid,p_actor) RETURNING id INTO cid;
 IF p_source='manager' THEN UPDATE public.listings SET status='live',live_at=now(),version=version+1 WHERE id=l.id; END IF;
 SELECT coalesce(sum(amount_cents),0) INTO raised FROM public.contributions WHERE listing_id=l.id;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES(p_actor,'user','listing.'||p_source||'_funding','contribution',cid);
 INSERT INTO public.outbox_events(event_type,aggregate_type,aggregate_id,dedupe_key,payload) VALUES('listing.funded','listing',l.id,'contribution:'||cid,jsonb_build_object('contributionId',cid,'fullyFunded',raised=v.funding_target_cents));
 RETURN jsonb_build_object('contributionId',cid,'journalId',jid,'replayed',false,'raisedCents',raised::text,'remainingCents',(v.funding_target_cents-raised)::text);
END $$;
REVOKE ALL ON FUNCTION fund_listing(uuid,uuid,text,bigint,text) FROM PUBLIC;
REVOKE INSERT,UPDATE,DELETE,TRUNCATE ON contributions FROM PUBLIC;
COMMIT;
