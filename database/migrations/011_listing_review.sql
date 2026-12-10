BEGIN;
SET LOCAL search_path=public,pg_catalog;
ALTER TABLE approval_workflows DROP CONSTRAINT approval_workflows_subject_type_check;
ALTER TABLE approval_workflows ADD CONSTRAINT approval_workflows_subject_type_check CHECK(subject_type IN ('identity_kyc','investor_registration','manager_registration','kyc_renewal','listing_review'));
CREATE OR REPLACE FUNCTION common_guard_request_insert() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE w approval_workflows%ROWTYPE; a applications%ROWTYPE; v application_versions%ROWTYPE; first_step uuid; lv listing_versions%ROWTYPE; l listings%ROWTYPE;
BEGIN
 SELECT * INTO w FROM approval_workflows WHERE id=NEW.workflow_id FOR SHARE;
 IF w.status IS DISTINCT FROM 'published' THEN RAISE EXCEPTION 'workflow not published'; END IF;
 IF NEW.subject_type='listing_review' THEN
 SELECT v.* INTO lv FROM approval_subjects s JOIN listing_versions v ON v.id=s.listing_version_id WHERE s.id=NEW.subject_id;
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
CREATE OR REPLACE FUNCTION trade_guard_listing() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
 IF NEW.status NOT IN ('draft','in_review','rejected','awaiting_terms','approved','withdrawn') OR NEW.live_at IS NOT NULL OR NEW.completed_at IS NOT NULL THEN RAISE EXCEPTION 'live funding adapter not enabled'; END IF;
 IF TG_OP='INSERT' THEN
   IF NEW.status<>'draft' OR NEW.approved_version_id IS NOT NULL THEN RAISE EXCEPTION 'listing must start draft'; END IF;
   RETURN NEW;
 END IF;
 IF OLD.manager_party_id<>NEW.manager_party_id OR OLD.listing_number<>NEW.listing_number OR OLD.created_by<>NEW.created_by THEN RAISE EXCEPTION 'listing identity immutable'; END IF;
 IF NEW.current_revision<>OLD.current_revision AND (OLD.status<>'draft' OR NEW.status<>'draft' OR NEW.current_revision<>OLD.current_revision+1) THEN RAISE EXCEPTION 'invalid revision change'; END IF;
 IF NEW.status<>OLD.status AND NOT ((OLD.status='draft' AND NEW.status IN ('in_review','withdrawn')) OR (OLD.status='in_review' AND NEW.status IN ('approved','rejected','withdrawn')) OR (OLD.status IN ('rejected','awaiting_terms') AND NEW.status IN ('draft','withdrawn'))) THEN RAISE EXCEPTION 'invalid listing transition'; END IF;
 IF NEW.status='approved' THEN
 IF NOT EXISTS(SELECT 1 FROM listing_versions v JOIN approval_subjects s ON s.listing_version_id=v.id JOIN approval_requests r ON r.subject_id=s.id JOIN financial_rule_versions fr ON fr.id=v.financial_rule_version_id WHERE v.id=NEW.approved_version_id AND v.listing_id=NEW.id AND v.revision=NEW.current_revision AND r.status='approved' AND fr.status='approved' AND fr.effective_from<=now() AND (fr.effective_to IS NULL OR fr.effective_to>now())) THEN RAISE EXCEPTION 'approved review and financial rule required'; END IF;
 ELSIF NEW.approved_version_id IS NOT NULL THEN RAISE EXCEPTION 'unexpected approved revision'; END IF;
 IF NEW.status='rejected' AND OLD.status='in_review' AND NOT EXISTS(SELECT 1 FROM listing_versions v JOIN approval_subjects s ON s.listing_version_id=v.id JOIN approval_requests r ON r.subject_id=s.id WHERE v.listing_id=NEW.id AND v.revision=NEW.current_revision AND r.status IN ('rejected','returned','cancelled')) THEN RAISE EXCEPTION 'terminal review required'; END IF;
 IF NEW.status='in_review' AND NOT EXISTS(SELECT 1 FROM listing_versions WHERE listing_id=NEW.id AND revision=NEW.current_revision) THEN RAISE EXCEPTION 'missing listing revision'; END IF;
 IF NEW.status='in_review' AND OLD.status='draft' AND EXISTS(SELECT 1 FROM listing_versions v JOIN approval_subjects s ON s.listing_version_id=v.id JOIN approval_requests r ON r.subject_id=s.id WHERE v.listing_id=NEW.id AND v.revision=NEW.current_revision) THEN RAISE EXCEPTION 'new revision required after review'; END IF;
 RETURN NEW;
END $$;
CREATE OR REPLACE FUNCTION common_apply_approval_action() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE r approval_requests%ROWTYPE; s approval_workflow_steps%ROWTYPE; v application_versions%ROWTYPE; a applications%ROWTYPE; next_step uuid; votes integer; owner_actor boolean; lv listing_versions%ROWTYPE; l listings%ROWTYPE; maker uuid;
BEGIN
 SELECT * INTO r FROM approval_requests WHERE id=NEW.request_id FOR UPDATE;
 IF r.status IS DISTINCT FROM 'pending' OR r.current_step_id IS DISTINCT FROM NEW.step_id OR r.workflow_id IS DISTINCT FROM NEW.workflow_id THEN RAISE EXCEPTION 'stale approval action'; END IF;
 SELECT * INTO s FROM approval_workflow_steps WHERE id=r.current_step_id;
 IF r.subject_type='listing_review' THEN
 SELECT v.* INTO lv FROM approval_subjects sub JOIN listing_versions v ON v.id=sub.listing_version_id WHERE sub.id=r.subject_id;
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
 INSERT INTO audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(NEW.actor_id,'user','approval.'||NEW.action,'approval_request',r.id,jsonb_build_object('action_id',NEW.id,'step_id',s.id));
 RETURN NEW;
END $$;
COMMIT;
