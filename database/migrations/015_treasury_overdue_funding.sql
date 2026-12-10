BEGIN;
SET LOCAL search_path=public,pg_catalog;
ALTER TABLE approval_workflows DROP CONSTRAINT approval_workflows_subject_type_check;
ALTER TABLE approval_workflows ADD CONSTRAINT approval_workflows_subject_type_check CHECK(subject_type IN ('identity_kyc','investor_registration','manager_registration','kyc_renewal','listing_review','treasury_funding'));
ALTER TABLE approval_subjects ADD COLUMN funding_request_id uuid UNIQUE REFERENCES funding_requests(id);
ALTER TABLE approval_subjects DROP CONSTRAINT approval_subject_typed;
ALTER TABLE approval_subjects ADD CONSTRAINT approval_subject_typed CHECK(num_nonnulls(application_version_id,listing_version_id,settlement_version_id,funding_request_id)=1 AND ((subject_type IN ('identity_kyc','investor_registration','manager_registration','kyc_renewal') AND application_version_id IS NOT NULL) OR (subject_type='listing_review' AND listing_version_id IS NOT NULL) OR (subject_type='settlement_review' AND settlement_version_id IS NOT NULL) OR (subject_type='treasury_funding' AND funding_request_id IS NOT NULL)));
CREATE OR REPLACE FUNCTION common_guard_subject() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE t text;
BEGIN
 IF NEW.subject_type IN ('listing_review','settlement_review','treasury_funding') THEN RETURN NEW; END IF;
 SELECT a.application_type INTO t FROM applications a JOIN application_versions v ON v.application_id=a.id WHERE v.id=NEW.application_version_id;
 IF t IS DISTINCT FROM NEW.subject_type THEN RAISE EXCEPTION 'subject type mismatch'; END IF;
 RETURN NEW;
END $$;
ALTER TABLE funding_requests DROP CONSTRAINT funding_requests_approval_request_id_check;
ALTER TABLE funding_requests ADD CONSTRAINT funding_request_approval_unique UNIQUE(approval_request_id);
CREATE UNIQUE INDEX uq_open_overdue_funding ON funding_requests(listing_id) WHERE request_type='overdue_fill' AND status IN ('proposed','approved');
INSERT INTO system_settings(key,value,value_type,category,is_editable) VALUES('finance.treasury_funding_enabled','false','boolean','finance',false) ON CONFLICT(key) DO NOTHING;
CREATE FUNCTION treasury_funding_enabled() RETURNS boolean LANGUAGE sql STABLE SET search_path=pg_catalog,public AS $$ SELECT coalesce((SELECT value='true'::jsonb FROM public.system_settings WHERE key='finance.treasury_funding_enabled'),false) $$;
CREATE FUNCTION treasury_staff(p_actor uuid) RETURNS boolean LANGUAGE sql STABLE SET search_path=pg_catalog,public AS $$ SELECT EXISTS(SELECT 1 FROM public.users u JOIN public.user_roles ur ON ur.user_id=u.id AND ur.revoked_at IS NULL JOIN public.roles r ON r.id=ur.role_id AND r.is_active WHERE u.id=p_actor AND u.account_type='staff' AND u.status='active' AND r.code IN ('finance','owner')) $$;
CREATE FUNCTION treasury_validate_overdue(p_listing uuid,p_version uuid,p_amount bigint) RETURNS void LANGUAGE plpgsql SET search_path=pg_catalog,public AS $$
DECLARE l public.listings%ROWTYPE; v public.listing_versions%ROWTYPE; days integer; raised numeric;
BEGIN
 SELECT * INTO l FROM public.listings WHERE id=p_listing FOR UPDATE;
 SELECT * INTO v FROM public.listing_versions WHERE id=l.approved_version_id;
 SELECT (value #>> '{}')::integer INTO days FROM public.system_settings WHERE key='funding.overdue_days';
 IF l.status IS DISTINCT FROM 'live' OR v.id IS DISTINCT FROM p_version OR days IS NULL OR days<1 OR l.live_at IS NULL OR l.live_at+make_interval(days=>days)>now() THEN RAISE EXCEPTION 'listing not overdue'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.financial_rule_versions WHERE id=v.financial_rule_version_id AND status='approved' AND effective_from<=now() AND (effective_to IS NULL OR effective_to>now())) THEN RAISE EXCEPTION 'effective financial rule required'; END IF;
 SELECT coalesce(sum(amount_cents),0) INTO raised FROM public.contributions WHERE listing_id=l.id;
 IF p_amount IS NULL OR p_amount<=0 OR p_amount<>v.funding_target_cents-raised THEN RAISE EXCEPTION 'treasury must fill exact remaining amount'; END IF;
END $$;
DROP TRIGGER gate_funding_requests ON funding_requests;
CREATE FUNCTION guard_treasury_request() RETURNS trigger LANGUAGE plpgsql SET search_path=pg_catalog,public AS $$
BEGIN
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
CREATE TRIGGER gate_funding_requests BEFORE INSERT OR UPDATE ON funding_requests FOR EACH ROW EXECUTE FUNCTION guard_treasury_request();
CREATE TRIGGER immutable_funding_request_delete BEFORE DELETE ON funding_requests FOR EACH ROW EXECUTE FUNCTION common_reject_mutation();
CREATE OR REPLACE FUNCTION common_guard_request_insert() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE w approval_workflows%ROWTYPE; a applications%ROWTYPE; v application_versions%ROWTYPE; first_step uuid; lv listing_versions%ROWTYPE; l listings%ROWTYPE; fr funding_requests%ROWTYPE;
BEGIN
 SELECT * INTO w FROM approval_workflows WHERE id=NEW.workflow_id FOR SHARE;
 IF w.status IS DISTINCT FROM 'published' THEN RAISE EXCEPTION 'workflow not published'; END IF;
 IF NEW.subject_type='treasury_funding' THEN
 SELECT f.* INTO fr FROM approval_subjects sub JOIN funding_requests f ON f.id=sub.funding_request_id WHERE sub.id=NEW.subject_id FOR UPDATE OF f;
 IF fr.status IS DISTINCT FROM 'proposed' OR fr.requested_by IS DISTINCT FROM NEW.requested_by OR NOT treasury_staff(NEW.requested_by) THEN RAISE EXCEPTION 'invalid treasury requester'; END IF;
 ELSIF NEW.subject_type='listing_review' THEN
 SELECT listing_ver.* INTO lv FROM approval_subjects s JOIN listing_versions listing_ver ON listing_ver.id=s.listing_version_id WHERE s.id=NEW.subject_id;
 SELECT * INTO l FROM listings WHERE id=lv.listing_id FOR UPDATE;
 IF l.status IS DISTINCT FROM 'in_review' OR l.current_revision IS DISTINCT FROM lv.revision THEN RAISE EXCEPTION 'stale listing review'; END IF;
 IF NOT EXISTS(SELECT 1 FROM parties p JOIN users u ON u.id=p.user_id JOIN party_roles pr ON pr.party_id=p.id AND pr.role_code='manager' AND pr.status='active' WHERE p.id=l.manager_party_id AND u.id=NEW.requested_by AND u.status='active' AND p.status='active' AND p.kyc_status='approved') THEN RAISE EXCEPTION 'requester not active manager'; END IF;
 ELSE
 SELECT av.* INTO v FROM approval_subjects s JOIN application_versions av ON av.id=s.application_version_id WHERE s.id=NEW.subject_id;
 SELECT * INTO a FROM applications WHERE id=v.application_id FOR UPDATE;
 IF a.status NOT IN ('submitted','under_review') OR a.current_revision<>v.revision THEN RAISE EXCEPTION 'stale or unsubmitted application'; END IF;
 IF NOT EXISTS(SELECT 1 FROM parties p JOIN users u ON u.id=p.user_id WHERE p.id=a.party_id AND u.id=NEW.requested_by AND u.status='active') THEN RAISE EXCEPTION 'requester must be active applicant'; END IF;
 END IF;
 SELECT id INTO first_step FROM approval_workflow_steps WHERE workflow_id=w.id ORDER BY sequence_no LIMIT 1;
 IF NEW.status<>'pending' OR NEW.current_step_id IS DISTINCT FROM first_step OR NEW.assigned_to IS NOT NULL THEN RAISE EXCEPTION 'invalid initial request'; END IF;
 RETURN NEW;
END $$;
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
     UPDATE listings SET status='approved',approved_version_id=lv.id,version=version+1 WHERE id=l.id;
     INSERT INTO ledger_accounts(code,kind,listing_id) VALUES('escrow:'||l.id,'escrow',l.id);
     INSERT INTO outbox_events(event_type,aggregate_type,aggregate_id,dedupe_key) VALUES('listing.approved','listing',l.id,'listing:'||lv.id||':approved');
   ELSIF (SELECT status FROM approval_requests WHERE id=r.id) IN ('rejected','returned','cancelled') THEN
     UPDATE listings SET status='rejected',version=version+1 WHERE id=l.id;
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
CREATE OR REPLACE FUNCTION guard_internal_contribution() RETURNS trigger LANGUAGE plpgsql SET search_path=pg_catalog,public AS $$
DECLARE l public.listings%ROWTYPE; v public.listing_versions%ROWTYPE; w uuid; esc uuid; raised numeric; remaining numeric; due numeric;
BEGIN
 IF NOT public.internal_funding_enabled() THEN RAISE EXCEPTION 'internal funding disabled'; END IF;
 IF NEW.source='treasury' THEN
 IF NOT treasury_funding_enabled() THEN RAISE EXCEPTION 'treasury execution disabled'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.funding_requests f JOIN public.approval_requests r ON r.id=f.approval_request_id WHERE f.id=NEW.funding_request_id AND f.listing_id=NEW.listing_id AND f.listing_version_id=NEW.listing_version_id AND f.amount_cents=NEW.amount_cents AND f.status='approved' AND f.request_type='overdue_fill' AND r.status='approved') OR NOT treasury_staff(NEW.created_by) THEN RAISE EXCEPTION 'approved treasury request required'; END IF;
 PERFORM treasury_validate_overdue(NEW.listing_id,NEW.listing_version_id,NEW.amount_cents);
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
CREATE FUNCTION execute_overdue_treasury(p_request uuid,p_actor uuid) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public AS $$
DECLARE f public.funding_requests%ROWTYPE; w uuid; esc uuid; jid uuid; cid uuid;
BEGIN
 IF NOT public.internal_funding_enabled() OR NOT public.treasury_funding_enabled() THEN RAISE EXCEPTION 'treasury execution disabled'; END IF;
 IF NOT public.treasury_staff(p_actor) THEN RAISE EXCEPTION 'finance staff required'; END IF;
 SELECT * INTO f FROM public.funding_requests WHERE id=p_request FOR UPDATE;
 IF NOT FOUND OR f.request_type<>'overdue_fill' THEN RAISE EXCEPTION 'overdue request required'; END IF;
 IF f.status='executed' THEN SELECT id,ledger_transaction_id INTO cid,jid FROM public.contributions WHERE funding_request_id=f.id; RETURN jsonb_build_object('contributionId',cid,'journalId',jid,'replayed',true); END IF;
 IF f.status<>'approved' OR f.requested_by=p_actor OR NOT EXISTS(SELECT 1 FROM public.approval_requests WHERE id=f.approval_request_id AND status='approved') THEN RAISE EXCEPTION 'independent approved treasury request required'; END IF;
 PERFORM public.treasury_validate_overdue(f.listing_id,f.listing_version_id,f.amount_cents);
 SELECT id INTO w FROM public.ledger_accounts WHERE kind='treasury';
 SELECT id INTO esc FROM public.ledger_accounts WHERE kind='escrow' AND listing_id=f.listing_id;
 IF w IS NULL OR esc IS NULL THEN RAISE EXCEPTION 'treasury accounts missing'; END IF;
 jid:=public.ledger_post('listing_treasury_funding','treasury:'||f.id,jsonb_build_array(jsonb_build_object('account_id',w,'amount_cents',(-f.amount_cents)::text),jsonb_build_object('account_id',esc,'amount_cents',f.amount_cents::text)),f.id::text,NULL,p_actor);
 INSERT INTO public.contributions(listing_id,listing_version_id,source,funding_request_id,source_account_id,amount_cents,ledger_transaction_id,created_by) VALUES(f.listing_id,f.listing_version_id,'treasury',f.id,w,f.amount_cents,jid,p_actor) RETURNING id INTO cid;
 UPDATE public.funding_requests SET status='executed' WHERE id=f.id;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES(p_actor,'user','treasury.execute','funding_request',f.id);
 INSERT INTO public.outbox_events(event_type,aggregate_type,aggregate_id,dedupe_key,payload) VALUES('listing.funded','listing',f.listing_id,'contribution:'||cid,jsonb_build_object('contributionId',cid,'fullyFunded',true));
 RETURN jsonb_build_object('contributionId',cid,'journalId',jid,'replayed',false);
END $$;
REVOKE ALL ON FUNCTION execute_overdue_treasury(uuid,uuid) FROM PUBLIC;
COMMIT;
