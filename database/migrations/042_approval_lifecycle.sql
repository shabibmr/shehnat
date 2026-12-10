BEGIN;
SET LOCAL search_path=public,pg_catalog;
ALTER TABLE public.applications DROP CONSTRAINT applications_status_check;
ALTER TABLE public.applications ADD CONSTRAINT applications_status_check CHECK(status IN ('draft','submitted','under_review','approved','rejected','returned','withdrawn'));
DROP INDEX public.uq_open_application;
CREATE UNIQUE INDEX uq_open_application ON public.applications(party_id,application_type) WHERE status IN ('draft','submitted','under_review','returned');
ALTER TABLE public.listings DROP CONSTRAINT listings_status_check;
ALTER TABLE public.listings ADD CONSTRAINT listings_status_check CHECK(status IN ('draft','in_review','rejected','returned','awaiting_terms','approved','live','withdrawn','cancelled','completed'));
CREATE OR REPLACE FUNCTION trade_guard_listing() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
 IF NEW.status NOT IN ('draft','in_review','rejected','returned','awaiting_terms','approved','withdrawn','live') OR (NEW.status='live')<>(NEW.live_at IS NOT NULL) OR NEW.completed_at IS NOT NULL THEN RAISE EXCEPTION 'live funding adapter not enabled'; END IF;
 IF TG_OP='INSERT' THEN
   IF NEW.status<>'draft' OR NEW.approved_version_id IS NOT NULL THEN RAISE EXCEPTION 'listing must start draft'; END IF;
   RETURN NEW;
 END IF;
 IF OLD.manager_party_id<>NEW.manager_party_id OR OLD.listing_number<>NEW.listing_number OR OLD.created_by<>NEW.created_by THEN RAISE EXCEPTION 'listing identity immutable'; END IF;
 IF NEW.current_revision<>OLD.current_revision AND (OLD.status<>'draft' OR NEW.status<>'draft' OR NEW.current_revision<>OLD.current_revision+1) THEN RAISE EXCEPTION 'invalid revision change'; END IF;
 IF NEW.status<>OLD.status AND NOT ((OLD.status='draft' AND NEW.status IN ('in_review','withdrawn')) OR (OLD.status='in_review' AND NEW.status IN ('approved','rejected','returned','withdrawn')) OR (OLD.status='returned' AND NEW.status='rejected' AND EXISTS(SELECT 1 FROM listing_versions v JOIN listing_terms_offers o ON o.listing_version_id=v.id JOIN listing_terms_responses tr ON tr.offer_id=o.id WHERE v.listing_id=NEW.id AND v.revision=NEW.current_revision AND tr.decision='decline')) OR (OLD.status='approved' AND NEW.status='live') OR (OLD.status IN ('returned','awaiting_terms') AND NEW.status IN ('draft','withdrawn'))) THEN RAISE EXCEPTION 'invalid listing transition'; END IF;
 IF NEW.status IN ('approved','live') THEN
 IF NOT EXISTS(SELECT 1 FROM listing_versions v JOIN approval_subjects s ON s.listing_version_id=v.id JOIN approval_requests r ON r.subject_id=s.id JOIN financial_rule_versions fr ON fr.id=v.financial_rule_version_id WHERE v.id=NEW.approved_version_id AND v.listing_id=NEW.id AND v.revision=NEW.current_revision AND r.status='approved' AND fr.status='approved' AND fr.effective_from<=now() AND (fr.effective_to IS NULL OR fr.effective_to>now())) THEN RAISE EXCEPTION 'approved review and financial rule required'; END IF;
 IF NEW.status='live' THEN
   IF OLD.status='live' AND (NEW.live_at IS DISTINCT FROM OLD.live_at OR NEW.approved_version_id IS DISTINCT FROM OLD.approved_version_id) THEN RAISE EXCEPTION 'live identity immutable'; END IF;
   IF NOT EXISTS(SELECT 1 FROM listing_versions lv JOIN contributions c ON c.listing_version_id=lv.id AND c.listing_id=NEW.id AND c.source='manager' AND c.party_id=NEW.manager_party_id WHERE lv.id=NEW.approved_version_id AND c.amount_cents=ceil(lv.funding_target_cents::numeric*lv.manager_capital_pct/100) AND NOT EXISTS(SELECT 1 FROM contribution_refunds WHERE contribution_id=c.id)) THEN RAISE EXCEPTION 'manager deposit required'; END IF;
 END IF;
 ELSIF NEW.approved_version_id IS NOT NULL THEN RAISE EXCEPTION 'unexpected approved revision'; END IF;
 IF NEW.status IN ('rejected','returned') AND OLD.status='in_review' AND NOT EXISTS(SELECT 1 FROM listing_versions v JOIN approval_subjects s ON s.listing_version_id=v.id JOIN approval_requests r ON r.subject_id=s.id WHERE v.listing_id=NEW.id AND v.revision=NEW.current_revision AND r.status IN ('rejected','returned','cancelled') AND (NEW.status='returned')=(r.status='returned')) THEN RAISE EXCEPTION 'terminal review required'; END IF;
 IF NEW.status='in_review' AND NOT EXISTS(SELECT 1 FROM listing_versions WHERE listing_id=NEW.id AND revision=NEW.current_revision) THEN RAISE EXCEPTION 'missing listing revision'; END IF;
 IF NEW.status='in_review' AND OLD.status='draft' AND EXISTS(SELECT 1 FROM listing_versions v JOIN approval_subjects s ON s.listing_version_id=v.id JOIN approval_requests r ON r.subject_id=s.id WHERE v.listing_id=NEW.id AND v.revision=NEW.current_revision) THEN RAISE EXCEPTION 'new revision required after review'; END IF;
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
CREATE OR REPLACE FUNCTION kyc_decide_identity(p_actor uuid,p_request uuid,p_version integer,p_action text,p_reason text,p_birth date,p_nationality uuid,p_residence uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public AS $$
DECLARE r public.approval_requests%ROWTYPE; v public.application_versions%ROWTYPE; a public.applications%ROWTYPE; p public.parties%ROWTYPE; s public.approval_workflow_steps%ROWTYPE; n integer; role_id_v uuid;
BEGIN
 IF p_action IS NULL OR p_action NOT IN ('approve','reject','return') OR p_version IS NULL OR p_version<1 OR length(p_reason)>1000 OR (p_action<>'approve' AND length(btrim(coalesce(p_reason,'')))=0) THEN RAISE EXCEPTION 'invalid KYC decision' USING ERRCODE='22023'; END IF;
 SELECT * INTO r FROM public.approval_requests WHERE id=p_request AND subject_type='identity_kyc' FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'KYC review not found' USING ERRCODE='P0002'; END IF;
 SELECT * INTO STRICT s FROM public.approval_workflow_steps WHERE id=r.current_step_id;
 SELECT av.* INTO STRICT v FROM public.approval_subjects sub JOIN public.application_versions av ON av.id=sub.application_version_id WHERE sub.id=r.subject_id;
 SELECT * INTO STRICT a FROM public.applications WHERE id=v.application_id FOR UPDATE;
 SELECT * INTO STRICT p FROM public.parties WHERE id=a.party_id FOR UPDATE;
 IF NOT public.common_can_review(p_actor,s.id) OR (r.assigned_to IS DISTINCT FROM p_actor AND NOT (public.common_is_owner(p_actor) AND s.allow_owner_override)) OR p_actor IN (r.requested_by,v.submitted_by) THEN RAISE EXCEPTION 'assigned independent reviewer required' USING ERRCODE='42501'; END IF;
 IF r.status<>'pending' OR r.version IS DISTINCT FROM p_version OR a.current_revision<>v.revision OR a.status NOT IN ('submitted','under_review') THEN RAISE EXCEPTION 'stale KYC review' USING ERRCODE='40001'; END IF;
 IF p_action='approve' THEN
 IF NOT EXISTS(SELECT 1 FROM public.parties pt JOIN public.users u ON u.id=pt.user_id JOIN public.countries nc ON nc.id=pt.nationality_id JOIN public.countries rc ON rc.id=pt.residence_country_id WHERE pt.id=p.id AND pt.status='active' AND pt.kyc_status='pending' AND u.status='active' AND pt.date_of_birth=p_birth AND pt.nationality_id=p_nationality AND pt.residence_country_id=p_residence AND pt.date_of_birth<=current_date-interval '18 years' AND nc.is_active AND rc.is_active AND NOT EXISTS(SELECT 1 FROM public.country_restrictions cr WHERE cr.country_id=rc.id AND cr.restriction_type IN ('registration','all') AND cr.effective_from<=now() AND (cr.effective_to IS NULL OR cr.effective_to>now()) AND cr.revoked_at IS NULL) AND NOT EXISTS(SELECT 1 FROM public.party_restrictions pr WHERE pr.party_id=pt.id AND pr.restriction_type IN ('account_suspension','investment_block') AND pr.effective_from<=now() AND (pr.effective_to IS NULL OR pr.effective_to>now()) AND pr.released_at IS NULL)) THEN RAISE EXCEPTION 'kyc_eligibility_failed' USING ERRCODE='23514'; END IF;
 SELECT count(*) INTO n FROM (SELECT DISTINCT ON (check_type) check_type,result,status,expires_at FROM public.compliance_checks WHERE application_version_id=v.id AND party_id=p.id AND check_type IN ('identity','address','sanctions') ORDER BY check_type,created_at DESC,id DESC) latest WHERE result='pass' AND status='completed' AND expires_at>now();
 IF n<>3 THEN RAISE EXCEPTION 'compliance_checks_required' USING ERRCODE='23514'; END IF;
 SELECT count(DISTINCT d.document_type) INTO n FROM public.document_links dl JOIN public.document_versions dv ON dv.id=dl.document_version_id JOIN public.documents d ON d.id=dv.document_id WHERE dl.application_version_id=v.id AND d.owner_party_id=p.id AND d.status='active' AND dv.scan_status='clean' AND d.document_type IN ('photo_id','proof_of_address');
 IF n<>2 THEN RAISE EXCEPTION 'required_evidence_missing' USING ERRCODE='23514'; END IF;
 END IF;
 INSERT INTO public.approval_actions(request_id,workflow_id,step_id,actor_id,action,reason) VALUES(r.id,r.workflow_id,r.current_step_id,p_actor,p_action,p_reason);
 SELECT * INTO STRICT r FROM public.approval_requests WHERE id=p_request;
 IF r.status='pending' THEN RETURN jsonb_build_object('status',r.status,'version',r.version); END IF;
 IF r.status='approved' THEN
 UPDATE public.applications SET status='approved',approved_at=now(),version=version+1,updated_at=now() WHERE id=a.id;
 UPDATE public.parties SET kyc_status='approved',kyc_verified_at=now(),version=version+1,updated_at=now() WHERE id=p.id;
 INSERT INTO public.party_roles(party_id,role_code,status,approved_by,approved_at) VALUES(p.id,'investor','active',p_actor,now()) ON CONFLICT(party_id,role_code) DO UPDATE SET status='active',approved_by=excluded.approved_by,approved_at=excluded.approved_at,version=party_roles.version+1,updated_at=now() WHERE party_roles.status IN ('pending','rejected') RETURNING id INTO role_id_v;
 IF role_id_v IS NULL THEN RAISE EXCEPTION 'investor_role_requires_review'; END IF;
 ELSE
 UPDATE public.applications SET status=CASE WHEN r.status='returned' THEN 'returned' ELSE 'rejected' END,rejected_at=CASE WHEN r.status='returned' THEN NULL ELSE now() END,decision_reason=p_reason,version=version+1,updated_at=now() WHERE id=a.id;
 UPDATE public.parties SET kyc_status='rejected',version=version+1,updated_at=now() WHERE id=p.id;
 END IF;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES(p_actor,'user','kyc.'||r.status,'application',a.id);
 INSERT INTO public.outbox_events(event_type,aggregate_type,aggregate_id,dedupe_key) VALUES('kyc.'||r.status,'application',a.id,'kyc:'||v.id||':'||r.status);
 INSERT INTO public.notifications(recipient_user_id,channel,template_code,dedupe_key,status,delivered_at) VALUES(p.user_id,'in_app','kyc.'||r.status,'kyc:'||v.id||':notification','delivered',now());
 RETURN jsonb_build_object('status',r.status,'version',r.version,'investorActivated',r.status='approved');
END $$;
CREATE OR REPLACE FUNCTION manager_decide_registration(p_actor uuid,p_request uuid,p_version integer,p_action text,p_reason text,p_profile jsonb,p_limit bigint,p_verified boolean)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public AS $$
DECLARE r public.approval_requests%ROWTYPE; v public.application_versions%ROWTYPE; a public.applications%ROWTYPE; p public.parties%ROWTYPE; s public.approval_workflow_steps%ROWTYPE; country_v uuid; document_v uuid; role_v uuid;
BEGIN
 IF p_action IS NULL OR p_action NOT IN ('approve','reject','return') OR p_version IS NULL OR p_version<1 OR length(p_reason)>1000 OR (p_action<>'approve' AND length(btrim(coalesce(p_reason,'')))=0) THEN RAISE EXCEPTION 'invalid manager decision' USING ERRCODE='22023'; END IF;
 SELECT * INTO r FROM public.approval_requests WHERE id=p_request AND subject_type='manager_registration' FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'manager review not found' USING ERRCODE='P0002'; END IF;
 SELECT * INTO STRICT s FROM public.approval_workflow_steps WHERE id=r.current_step_id;
 SELECT av.* INTO STRICT v FROM public.approval_subjects sub JOIN public.application_versions av ON av.id=sub.application_version_id WHERE sub.id=r.subject_id;
 SELECT * INTO STRICT a FROM public.applications WHERE id=v.application_id FOR UPDATE;
 SELECT * INTO STRICT p FROM public.parties WHERE id=a.party_id FOR UPDATE;
 IF NOT public.common_can_review(p_actor,s.id) OR (r.assigned_to IS DISTINCT FROM p_actor AND NOT (public.common_is_owner(p_actor) AND s.allow_owner_override)) OR p_actor IN (r.requested_by,v.submitted_by) THEN RAISE EXCEPTION 'assigned independent reviewer required' USING ERRCODE='42501'; END IF;
 IF r.status<>'pending' OR r.version IS DISTINCT FROM p_version OR a.current_revision<>v.revision OR a.status NOT IN ('submitted','under_review') THEN RAISE EXCEPTION 'stale manager review' USING ERRCODE='40001'; END IF;
 IF p_action='approve' THEN
 IF p_verified IS DISTINCT FROM true OR p_limit IS NULL OR p_limit<=0 OR p_limit>999999999999999999 OR NOT public.common_is_owner(p_actor) THEN RAISE EXCEPTION 'owner_verification_and_exposure_required' USING ERRCODE='23514'; END IF;
 IF jsonb_typeof(p_profile) IS DISTINCT FROM 'object' OR coalesce(length(btrim(p_profile->>'tradingName')),0) NOT BETWEEN 1 AND 200 OR coalesce(length(btrim(p_profile->>'activities')),0) NOT BETWEEN 1 AND 1500 OR length(p_profile->>'registrationNumber')>100 OR coalesce(p_profile->>'yearsOfExperience','') !~ '^[0-9]{1,3}$' OR coalesce(p_profile->>'previousShipmentCount','') !~ '^[0-9]{1,6}$' OR p_profile->'acknowledged' IS DISTINCT FROM 'true'::jsonb OR p_profile->>'registrationCountryId' IS NULL OR p_profile->>'documentVersionId' IS NULL THEN RAISE EXCEPTION 'invalid_manager_profile' USING ERRCODE='23514'; END IF;
 IF (p_profile->>'yearsOfExperience')::integer>100 OR (p_profile->>'previousShipmentCount')::integer>100000 THEN RAISE EXCEPTION 'invalid_manager_profile' USING ERRCODE='23514'; END IF;
 country_v:=(p_profile->>'registrationCountryId')::uuid; document_v:=(p_profile->>'documentVersionId')::uuid;
 IF NOT EXISTS(SELECT 1 FROM public.parties pt JOIN public.users u ON u.id=pt.user_id JOIN public.countries co ON co.id=country_v WHERE pt.id=p.id AND pt.status='active' AND pt.kyc_status='approved' AND u.status='active' AND co.is_active AND NOT EXISTS(SELECT 1 FROM public.country_restrictions WHERE country_id IN (co.id,pt.residence_country_id) AND restriction_type IN ('registration','all') AND effective_from<=now() AND (effective_to IS NULL OR effective_to>now()) AND revoked_at IS NULL) AND NOT EXISTS(SELECT 1 FROM public.party_restrictions WHERE party_id=pt.id AND restriction_type IN ('listing_block','account_suspension') AND effective_from<=now() AND (effective_to IS NULL OR effective_to>now()) AND released_at IS NULL) AND NOT EXISTS(SELECT 1 FROM public.party_roles WHERE party_id=pt.id AND role_code='manager' AND status IN ('active','suspended','revoked'))) THEN RAISE EXCEPTION 'manager_not_eligible' USING ERRCODE='23514'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.document_links dl JOIN public.document_versions dv ON dv.id=dl.document_version_id JOIN public.documents d ON d.id=dv.document_id WHERE dl.application_version_id=v.id AND d.owner_party_id=p.id AND dv.id=document_v AND d.status='active' AND dv.scan_status='clean' AND d.document_type='trading_profile') THEN RAISE EXCEPTION 'trading_evidence_required' USING ERRCODE='23514'; END IF;
 END IF;
 INSERT INTO public.approval_actions(request_id,workflow_id,step_id,actor_id,action,reason) VALUES(r.id,r.workflow_id,r.current_step_id,p_actor,p_action,p_reason);
 SELECT * INTO STRICT r FROM public.approval_requests WHERE id=p_request;
 IF r.status='pending' THEN RETURN jsonb_build_object('status',r.status,'version',r.version); END IF;
 IF r.status='approved' THEN
 INSERT INTO public.manager_profiles(party_id,trading_name,registration_country_id,registration_number,trading_activities,years_of_experience,previous_shipment_count,exposure_limit,approved_at) VALUES(p.id,p_profile->>'tradingName',country_v,p_profile->>'registrationNumber',p_profile->>'activities',(p_profile->>'yearsOfExperience')::integer,(p_profile->>'previousShipmentCount')::integer,p_limit,now());
 INSERT INTO public.party_roles(party_id,role_code,status,approved_by,approved_at) VALUES(p.id,'manager','active',p_actor,now()) ON CONFLICT(party_id,role_code) DO UPDATE SET status='active',approved_by=excluded.approved_by,approved_at=excluded.approved_at,version=party_roles.version+1,updated_at=now() WHERE party_roles.status IN ('pending','rejected') RETURNING id INTO role_v;
 IF role_v IS NULL THEN RAISE EXCEPTION 'manager_role_requires_review'; END IF;
 UPDATE public.applications SET status='approved',approved_at=now(),version=version+1,updated_at=now() WHERE id=a.id;
 ELSE
 UPDATE public.applications SET status=CASE WHEN r.status='returned' THEN 'returned' ELSE 'rejected' END,rejected_at=CASE WHEN r.status='returned' THEN NULL ELSE now() END,decision_reason=p_reason,version=version+1,updated_at=now() WHERE id=a.id;
 END IF;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(p_actor,'user','manager.'||r.status,'application',a.id,CASE WHEN r.status='approved' THEN jsonb_build_object('tradingVerified',true,'exposureLimitCents',p_limit::text) ELSE '{}'::jsonb END);
 INSERT INTO public.notifications(recipient_user_id,channel,template_code,dedupe_key,status,delivered_at) VALUES(p.user_id,'in_app','manager.'||r.status,'manager:'||v.id||':notification','delivered',now());
 INSERT INTO public.outbox_events(event_type,aggregate_type,aggregate_id,dedupe_key) VALUES('manager.'||r.status,'application',a.id,'manager:'||v.id||':'||r.status);
 RETURN jsonb_build_object('status',r.status,'version',r.version,'managerActivated',r.status='approved');
END $$;
CREATE OR REPLACE FUNCTION kyc_submit_identity(p_actor uuid,p_application uuid,p_version integer,p_dob date,p_nationality uuid,p_residence uuid,p_occupation text,p_source text,p_docs uuid[],p_ack boolean,p_snapshot bytea,p_key text,p_hash text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public AS $$
DECLARE pid uuid; a public.applications%ROWTYPE; party public.parties%ROWTYPE; wid uuid; sid uuid; vid uuid; subid uuid; aid uuid; rev integer; n integer; kinds integer;
BEGIN
 SELECT p.id INTO pid FROM public.parties p JOIN public.users u ON u.id=p.user_id WHERE u.id=p_actor AND u.status='active' AND u.account_type='customer' AND p.status='active' AND EXISTS (SELECT 1 FROM public.user_roles ur JOIN public.roles r ON r.id=ur.role_id AND r.is_active JOIN public.role_permissions rp ON rp.role_id=r.id JOIN public.permissions pm ON pm.id=rp.permission_id WHERE ur.user_id=u.id AND ur.revoked_at IS NULL AND pm.code='application.submit');
 IF NOT FOUND THEN RAISE EXCEPTION 'customer access denied' USING ERRCODE='42501'; END IF;
 IF p_version IS NULL OR p_version<1 OR p_dob IS NULL OR p_nationality IS NULL OR p_residence IS NULL OR p_occupation IS NULL OR length(btrim(p_occupation)) NOT BETWEEN 1 AND 200 OR p_source IS NULL OR length(btrim(p_source)) NOT BETWEEN 1 AND 200 OR p_ack IS DISTINCT FROM true OR p_docs IS NULL OR cardinality(p_docs)<>2 OR p_snapshot IS NULL OR octet_length(p_snapshot)<28 OR p_key IS NULL OR length(btrim(p_key))=0 OR p_hash IS NULL OR p_hash<>encode(sha256(p_snapshot),'hex') THEN RAISE EXCEPTION 'invalid submission' USING ERRCODE='22023'; END IF;
 SELECT * INTO a FROM public.applications WHERE id=p_application AND party_id=pid FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF a.application_type<>'identity_kyc' OR a.status NOT IN ('draft','returned') OR a.version<>p_version THEN RAISE EXCEPTION 'invalid_application_state' USING ERRCODE='40001'; END IF;
 SELECT * INTO STRICT party FROM public.parties WHERE id=pid FOR UPDATE;
 IF party.status<>'active' OR party.kyc_status='approved' THEN RAISE EXCEPTION 'invalid_party_state' USING ERRCODE='40001'; END IF;
 IF p_dob>current_date-interval '18 years' OR NOT EXISTS(SELECT 1 FROM public.countries WHERE id=p_nationality AND is_active) OR NOT EXISTS(SELECT 1 FROM public.countries WHERE id=p_residence AND is_active) OR EXISTS(SELECT 1 FROM public.country_restrictions WHERE country_id=p_residence AND restriction_type IN ('registration','all') AND effective_from<=now() AND (effective_to IS NULL OR effective_to>now()) AND revoked_at IS NULL) THEN RAISE EXCEPTION 'kyc_eligibility_failed' USING ERRCODE='23514'; END IF;
 PERFORM dv.id FROM public.document_versions dv JOIN public.documents d ON d.id=dv.document_id WHERE dv.id=ANY(p_docs) AND d.owner_party_id=pid ORDER BY dv.id FOR SHARE OF dv,d;
 SELECT count(*),count(DISTINCT d.document_type) INTO n,kinds FROM public.document_versions dv JOIN public.documents d ON d.id=dv.document_id WHERE dv.id=ANY(p_docs) AND d.owner_party_id=pid AND d.status='active' AND dv.scan_status='clean' AND d.document_type IN ('photo_id','proof_of_address');
 IF n<>2 OR kinds<>2 THEN RAISE EXCEPTION 'required_evidence_missing' USING ERRCODE='23514'; END IF;
 BEGIN SELECT w.id,s.id INTO STRICT wid,sid FROM public.approval_workflows w JOIN LATERAL(SELECT id FROM public.approval_workflow_steps WHERE workflow_id=w.id ORDER BY sequence_no LIMIT 1)s ON true WHERE w.code='identity_kyc' AND w.subject_type='identity_kyc' AND w.status='published'; EXCEPTION WHEN no_data_found OR too_many_rows THEN RAISE EXCEPTION 'kyc_workflow_unavailable' USING ERRCODE='P0001'; END;
 rev:=a.current_revision+1;
 INSERT INTO public.application_versions(application_id,revision,submitted_data_encrypted,encryption_key_id,submitted_by,content_hash) VALUES(a.id,rev,p_snapshot,p_key,p_actor,p_hash) RETURNING id INTO vid;
 INSERT INTO public.document_links(document_version_id,application_version_id,purpose,linked_by) SELECT dv.id,vid,d.document_type,p_actor FROM public.document_versions dv JOIN public.documents d ON d.id=dv.document_id WHERE dv.id=ANY(p_docs);
 UPDATE public.parties SET date_of_birth=p_dob,nationality_id=p_nationality,residence_country_id=p_residence,occupation=p_occupation,source_of_funds=p_source,kyc_status='pending',version=version+1,updated_at=now() WHERE id=pid;
 UPDATE public.applications SET status='submitted',current_revision=rev,submitted_at=now(),rejected_at=NULL,decision_reason=NULL,version=version+1,updated_at=now() WHERE id=a.id;
 INSERT INTO public.approval_subjects(subject_type,application_version_id) VALUES('identity_kyc',vid) RETURNING id INTO subid;
 INSERT INTO public.approval_requests(subject_id,subject_type,workflow_id,requested_by,current_step_id) VALUES(subid,'identity_kyc',wid,p_actor,sid) RETURNING id INTO aid;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES(p_actor,'user','kyc.submit','application',a.id);
 INSERT INTO public.outbox_events(event_type,aggregate_type,aggregate_id,dedupe_key) VALUES('kyc.submitted','application',a.id,'kyc:'||vid||':submitted');
 RETURN jsonb_build_object('applicationId',a.id,'revision',rev,'status','submitted','approvalRequestId',aid,'version',a.version+1);
END $$;
CREATE OR REPLACE FUNCTION manager_submit_registration(p_actor uuid,p_application uuid,p_version integer,p_country uuid,p_document uuid,p_ack boolean,p_snapshot bytea,p_key text,p_hash text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE pid uuid; a public.applications%ROWTYPE; pt public.parties%ROWTYPE; wid uuid; sid uuid; vid uuid; subid uuid; aid uuid; rev integer;
BEGIN
 SELECT p.id INTO pid FROM public.parties p JOIN public.users u ON u.id=p.user_id WHERE u.id=p_actor AND u.status='active' AND u.account_type='customer' AND p.status='active' AND EXISTS (SELECT 1 FROM public.user_roles ur JOIN public.roles r ON r.id=ur.role_id AND r.is_active JOIN public.role_permissions rp ON rp.role_id=r.id JOIN public.permissions pm ON pm.id=rp.permission_id WHERE ur.user_id=u.id AND ur.revoked_at IS NULL AND pm.code='application.submit');
 IF NOT FOUND THEN RAISE EXCEPTION 'customer access denied' USING ERRCODE='42501'; END IF;
 IF p_version IS NULL OR p_version<1 OR p_country IS NULL OR p_document IS NULL OR p_ack IS DISTINCT FROM true OR p_snapshot IS NULL OR octet_length(p_snapshot) NOT BETWEEN 28 AND 65536 OR p_key IS NULL OR length(btrim(p_key))=0 OR p_hash IS NULL OR p_hash<>encode(sha256(p_snapshot),'hex') THEN RAISE EXCEPTION 'invalid submission' USING ERRCODE='22023'; END IF;
 SELECT * INTO a FROM public.applications WHERE id=p_application AND party_id=pid FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF a.application_type<>'manager_registration' OR a.status NOT IN ('draft','returned') OR a.version<>p_version THEN RAISE EXCEPTION 'invalid_application_state' USING ERRCODE='40001'; END IF;
 SELECT * INTO STRICT pt FROM public.parties WHERE id=pid FOR UPDATE;
 IF pt.status<>'active' OR pt.kyc_status<>'approved' OR NOT EXISTS(SELECT 1 FROM public.users WHERE id=p_actor AND status='active') OR EXISTS(SELECT 1 FROM public.party_roles WHERE party_id=pid AND role_code='manager' AND status IN ('active','suspended','revoked')) OR EXISTS(SELECT 1 FROM public.party_restrictions WHERE party_id=pid AND restriction_type IN ('listing_block','account_suspension') AND effective_from<=now() AND (effective_to IS NULL OR effective_to>now()) AND released_at IS NULL) THEN RAISE EXCEPTION 'manager_not_eligible' USING ERRCODE='23514'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.countries WHERE id=p_country AND is_active) OR EXISTS(SELECT 1 FROM public.country_restrictions WHERE country_id IN (p_country,pt.residence_country_id) AND restriction_type IN ('registration','all') AND effective_from<=now() AND (effective_to IS NULL OR effective_to>now()) AND revoked_at IS NULL) THEN RAISE EXCEPTION 'country_restricted' USING ERRCODE='23514'; END IF;
 PERFORM dv.id FROM public.document_versions dv JOIN public.documents d ON d.id=dv.document_id WHERE dv.id=p_document AND d.owner_party_id=pid AND d.document_type='trading_profile' AND d.status='active' AND dv.scan_status='clean' FOR SHARE OF dv,d;
 IF NOT FOUND THEN RAISE EXCEPTION 'trading_evidence_required' USING ERRCODE='23514'; END IF;
 BEGIN SELECT w.id,s.id INTO STRICT wid,sid FROM public.approval_workflows w JOIN LATERAL(SELECT id FROM public.approval_workflow_steps WHERE workflow_id=w.id ORDER BY sequence_no LIMIT 1)s ON true WHERE w.code='manager_registration' AND w.subject_type='manager_registration' AND w.status='published'; EXCEPTION WHEN no_data_found OR too_many_rows THEN RAISE EXCEPTION 'manager_workflow_unavailable' USING ERRCODE='P0001'; END;
 rev:=a.current_revision+1;
 INSERT INTO public.application_versions(application_id,revision,submitted_data_encrypted,encryption_key_id,submitted_by,content_hash) VALUES(a.id,rev,p_snapshot,p_key,p_actor,p_hash) RETURNING id INTO vid;
 INSERT INTO public.document_links(document_version_id,application_version_id,purpose,linked_by) VALUES(p_document,vid,'trading_profile',p_actor);
 UPDATE public.applications SET status='submitted',current_revision=rev,submitted_at=now(),rejected_at=NULL,decision_reason=NULL,version=version+1,updated_at=now() WHERE id=a.id;
 INSERT INTO public.approval_subjects(subject_type,application_version_id) VALUES('manager_registration',vid) RETURNING id INTO subid;
 INSERT INTO public.approval_requests(subject_id,subject_type,workflow_id,requested_by,current_step_id) VALUES(subid,'manager_registration',wid,p_actor,sid) RETURNING id INTO aid;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES(p_actor,'user','manager.submit','application',a.id);
 INSERT INTO public.outbox_events(event_type,aggregate_type,aggregate_id,dedupe_key) VALUES('manager.submitted','application',a.id,'manager:'||vid||':submitted');
 RETURN jsonb_build_object('applicationId',a.id,'revision',rev,'approvalRequestId',aid,'status','submitted','version',a.version+1);
END $$;
CREATE OR REPLACE FUNCTION iam_create_draft_application(p_actor uuid,p_type text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE pid uuid; a public.applications%ROWTYPE;
BEGIN
 SELECT p.id INTO pid FROM public.parties p JOIN public.users u ON u.id=p.user_id WHERE u.id=p_actor AND u.status='active' AND u.account_type='customer' AND p.status='active' AND EXISTS(SELECT 1 FROM public.user_roles ur JOIN public.roles r ON r.id=ur.role_id AND r.is_active JOIN public.role_permissions rp ON rp.role_id=r.id JOIN public.permissions pm ON pm.id=rp.permission_id WHERE ur.user_id=u.id AND ur.revoked_at IS NULL AND pm.code='application.submit') FOR SHARE OF p,u;
 IF NOT FOUND THEN RAISE EXCEPTION 'customer access denied' USING ERRCODE='42501'; END IF;
 IF p_type IS NULL OR p_type NOT IN ('identity_kyc','investor_registration','manager_registration','kyc_renewal') THEN RAISE EXCEPTION 'invalid application type' USING ERRCODE='22023'; END IF;
 -- A final rejection must be explicitly reopened, not bypassed by a new draft.
 IF EXISTS(SELECT 1 FROM public.applications rejected_app WHERE rejected_app.party_id=pid AND rejected_app.application_type=p_type AND rejected_app.status='rejected' AND NOT EXISTS(SELECT 1 FROM public.applications newer WHERE newer.party_id=pid AND newer.application_type=p_type AND (newer.created_at,newer.id)>(rejected_app.created_at,rejected_app.id))) THEN RAISE EXCEPTION 'registration_rejected' USING ERRCODE='23505'; END IF;
 INSERT INTO public.applications(application_number,party_id,application_type,status) VALUES(left(uuidv7()::text,30),pid,p_type,'draft') ON CONFLICT DO NOTHING RETURNING * INTO a;
 IF NOT FOUND THEN RAISE EXCEPTION 'open_application_exists' USING ERRCODE='23505'; END IF;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES(p_actor,'user','application.create','application',a.id);
 RETURN jsonb_build_object('id',a.id,'status',a.status,'version',a.version);
END $$;
CREATE OR REPLACE FUNCTION trade_reopen_listing(p_actor uuid,p_listing uuid,p_version integer)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE pid uuid; l public.listings%ROWTYPE;
BEGIN
 SELECT p.id INTO pid FROM public.parties p JOIN public.users u ON u.id=p.user_id JOIN public.manager_profiles m ON m.party_id=p.id JOIN public.party_roles pr ON pr.party_id=p.id AND pr.role_code='manager' AND pr.status='active'
 WHERE u.id=p_actor AND u.account_type='customer' AND u.status='active' AND p.status='active' AND p.kyc_status='approved'
 AND EXISTS(SELECT 1 FROM public.user_roles ur JOIN public.roles ro ON ro.id=ur.role_id AND ro.is_active JOIN public.role_permissions rp ON rp.role_id=ro.id JOIN public.permissions pm ON pm.id=rp.permission_id WHERE ur.user_id=u.id AND ur.revoked_at IS NULL AND pm.code='listing.create')
 AND NOT EXISTS(SELECT 1 FROM public.party_restrictions x WHERE x.party_id=p.id AND x.restriction_type IN ('listing_block','account_suspension') AND x.effective_from<=now() AND (x.effective_to IS NULL OR x.effective_to>now()) AND x.released_at IS NULL)
 FOR UPDATE OF p;
 IF NOT FOUND THEN RAISE EXCEPTION 'manager_required' USING ERRCODE='42501'; END IF;

 IF p_version IS NULL OR p_version<1 THEN RAISE EXCEPTION 'invalid_version' USING ERRCODE='22023'; END IF;
 UPDATE public.listings SET status='draft',version=version+1 WHERE id=p_listing AND manager_party_id=pid AND status='returned' AND version=p_version AND NOT EXISTS(SELECT 1 FROM public.listing_versions v JOIN public.listing_terms_offers o ON o.listing_version_id=v.id WHERE v.listing_id=p_listing AND v.revision=listings.current_revision) RETURNING * INTO l;
 IF NOT FOUND THEN RAISE EXCEPTION 'reopen_returned' USING ERRCODE='40001'; END IF;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES(p_actor,'user','listing.reopen','listing',l.id);
 RETURN jsonb_build_object('id',l.id,'version',l.version,'status',l.status);
END $$;
CREATE OR REPLACE FUNCTION trade_respond_listing_terms(p_actor uuid,p_listing uuid,p_version integer,p_offer uuid,p_decision text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE pid uuid; l public.listings%ROWTYPE; o public.listing_terms_offers%ROWTYPE; lv public.listing_versions%ROWTYPE; ar public.approval_requests%ROWTYPE; sh public.shipments%ROWTYPE; st public.shipment_steps%ROWTYPE; vid uuid; sid uuid; stepid uuid; submitted jsonb;
BEGIN
 SELECT p.id INTO pid FROM public.parties p JOIN public.users u ON u.id=p.user_id JOIN public.manager_profiles m ON m.party_id=p.id JOIN public.party_roles pr ON pr.party_id=p.id AND pr.role_code='manager' AND pr.status='active'
 WHERE u.id=p_actor AND u.account_type='customer' AND u.status='active' AND p.status='active' AND p.kyc_status='approved'
 AND EXISTS(SELECT 1 FROM public.user_roles ur JOIN public.roles r ON r.id=ur.role_id AND r.is_active JOIN public.role_permissions rp ON rp.role_id=r.id JOIN public.permissions pm ON pm.id=rp.permission_id WHERE ur.user_id=u.id AND ur.revoked_at IS NULL AND pm.code='listing.create')
 AND NOT EXISTS(SELECT 1 FROM public.party_restrictions x WHERE x.party_id=p.id AND x.restriction_type IN ('listing_block','account_suspension') AND x.effective_from<=now() AND (x.effective_to IS NULL OR x.effective_to>now()) AND x.released_at IS NULL)
 FOR UPDATE OF p;
 IF NOT FOUND THEN RAISE EXCEPTION 'manager_required' USING ERRCODE='42501'; END IF;


 IF p_version IS NULL OR p_version<1 OR p_offer IS NULL OR p_decision IS NULL OR p_decision NOT IN ('accept','decline') THEN RAISE EXCEPTION 'invalid_terms_response' USING ERRCODE='22023'; END IF;
 SELECT * INTO l FROM public.listings WHERE id=p_listing AND manager_party_id=pid FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 SELECT ofr.* INTO o FROM public.listing_terms_offers ofr JOIN public.listing_versions v ON v.id=ofr.listing_version_id WHERE ofr.id=p_offer AND v.listing_id=l.id FOR UPDATE OF ofr;
 IF NOT FOUND THEN RAISE EXCEPTION 'stale_terms_offer' USING ERRCODE='40001'; END IF;
 SELECT * INTO STRICT lv FROM public.listing_versions WHERE id=o.listing_version_id;
 SELECT * INTO STRICT ar FROM public.approval_requests WHERE id=o.approval_request_id;
 IF l.status<>'returned' OR l.version<>p_version OR lv.revision<>l.current_revision OR ar.status<>'returned' OR o.expires_at<=now() OR EXISTS(SELECT 1 FROM public.listing_terms_responses WHERE offer_id=o.id) THEN RAISE EXCEPTION 'stale_terms_offer' USING ERRCODE='40001'; END IF;
 IF p_decision='decline' THEN
 INSERT INTO public.listing_terms_responses(offer_id,actor_id,decision) VALUES(o.id,p_actor,'decline');
 UPDATE public.listings SET status='rejected',version=version+1 WHERE id=l.id;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(p_actor,'user','listing.terms_declined','listing',l.id,jsonb_build_object('offerId',o.id));
 RETURN jsonb_build_object('status','rejected','version',l.version+1);
 END IF;
 IF EXISTS(SELECT 1 FROM public.listing_deposit_waivers WHERE listing_version_id=o.listing_version_id) THEN RAISE EXCEPTION 'waiver_not_supported' USING ERRCODE='23514'; END IF;
 UPDATE public.listings SET status='draft',version=version+1 WHERE id=l.id;
 INSERT INTO public.listing_versions(listing_id,revision,name,category_id,origin_country_id,destination_country_id,manager_capital_pct,investor_profit_pct,minimum_investment_cents,funding_target_cents,expected_sale_cents,cycle_days,product_certificate,financial_rule_version_id,terms_snapshot,created_by)
 SELECT listing_id,revision+1,name,category_id,origin_country_id,destination_country_id,o.manager_capital_pct,o.investor_profit_pct,o.minimum_investment_cents,funding_target_cents,expected_sale_cents,cycle_days,product_certificate,financial_rule_version_id,terms_snapshot||jsonb_build_object('acceptedOfferId',o.id::text),p_actor FROM public.listing_versions WHERE id=o.listing_version_id RETURNING id INTO vid;
 UPDATE public.listings SET current_revision=current_revision+1,version=version+1 WHERE id=l.id;
 INSERT INTO public.listing_parties(listing_version_id,role_code,party_id,counterparty_name,country_id,is_shareholder) SELECT vid,role_code,party_id,counterparty_name,country_id,is_shareholder FROM public.listing_parties WHERE listing_version_id=o.listing_version_id;
 FOR sh IN SELECT * FROM public.shipments WHERE listing_version_id=o.listing_version_id ORDER BY shipment_number LOOP
 INSERT INTO public.shipments(listing_version_id,shipment_number,name,planned_start_days,expected_goods_cost_cents,expected_sale_cents,container_description) VALUES(vid,sh.shipment_number,sh.name,sh.planned_start_days,sh.expected_goods_cost_cents,sh.expected_sale_cents,sh.container_description) RETURNING id INTO sid;
 INSERT INTO public.shipment_items(shipment_id,description,quantity,unit) SELECT sid,description,quantity,unit FROM public.shipment_items WHERE shipment_id=sh.id;
 FOR st IN SELECT * FROM public.shipment_steps WHERE shipment_id=sh.id ORDER BY sequence_no LOOP
 INSERT INTO public.shipment_steps(shipment_id,template_item_id,sequence_no,name,owner_kind,owner_user_id,planned_duration_days,planned_cost_cents,stage_id,verification_required) VALUES(sid,st.template_item_id,st.sequence_no,st.name,st.owner_kind,st.owner_user_id,st.planned_duration_days,st.planned_cost_cents,st.stage_id,st.verification_required) RETURNING id INTO stepid;
 INSERT INTO public.shipment_step_requirements(step_id,document_type,required) SELECT stepid,document_type,required FROM public.shipment_step_requirements WHERE step_id=st.id;
 END LOOP;
 END LOOP;
 INSERT INTO public.document_links(document_version_id,listing_version_id,purpose,linked_by) SELECT document_version_id,vid,purpose,p_actor FROM public.document_links WHERE listing_version_id=o.listing_version_id;
 INSERT INTO public.listing_terms_responses(offer_id,actor_id,decision,accepted_version_id) VALUES(o.id,p_actor,'accept',vid);
 submitted:=public.trade_submit_listing_for_review(p_actor,l.id,l.version+2);
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(p_actor,'user','listing.terms_accepted','listing',l.id,jsonb_build_object('offerId',o.id,'versionId',vid));
 RETURN (submitted-'approvalPendingIntegration')||jsonb_build_object('listingVersionId',vid);
END $$;
-- Preserve old decisions: convert only latest unambiguous returns, no conflicting open registration.
UPDATE public.applications a SET status='returned',rejected_at=NULL,version=a.version+1,updated_at=now()
WHERE a.status='rejected' AND EXISTS(SELECT 1 FROM public.application_versions v JOIN public.approval_subjects s ON s.application_version_id=v.id JOIN public.approval_requests r ON r.subject_id=s.id WHERE v.application_id=a.id AND v.revision=a.current_revision AND r.status='returned')
AND NOT EXISTS(SELECT 1 FROM public.applications b WHERE b.party_id=a.party_id AND b.application_type=a.application_type AND b.id<>a.id AND (b.status IN ('draft','submitted','under_review','returned') OR (b.created_at,b.id)>(a.created_at,a.id)));
-- Historical listing returns are deliberately not reopened automatically: old terms offers
-- and decline records must be reconciled by an operator before any transition.
CREATE FUNCTION public.iam_reopen_registration(p_actor uuid,p_application uuid,p_version integer,p_reason text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE a public.applications%ROWTYPE;
BEGIN
 IF NOT public.common_is_owner(p_actor) THEN RAISE EXCEPTION 'owner required' USING ERRCODE='42501'; END IF;
 IF p_version IS NULL OR p_version<1 OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 THEN RAISE EXCEPTION 'invalid reopen' USING ERRCODE='22023'; END IF;
 SELECT * INTO a FROM public.applications WHERE id=p_application AND application_type IN ('identity_kyc','manager_registration') FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF a.status<>'rejected' OR a.version<>p_version OR EXISTS(SELECT 1 FROM public.applications b WHERE b.party_id=a.party_id AND b.application_type=a.application_type AND b.id<>a.id AND (b.status IN ('draft','submitted','under_review','returned') OR (b.created_at,b.id)>(a.created_at,a.id))) THEN RAISE EXCEPTION 'stale_registration' USING ERRCODE='40001'; END IF;
 UPDATE public.applications SET status='returned',rejected_at=NULL,version=version+1,updated_at=now() WHERE id=a.id;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(p_actor,'user','registration.reopen','application',a.id,jsonb_build_object('reason',btrim(p_reason),'previousVersion',a.version));
 RETURN jsonb_build_object('id',a.id,'status','returned','version',a.version+1);
END $$;
REVOKE ALL ON FUNCTION public.iam_reopen_registration(uuid,uuid,integer,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.iam_reopen_registration(uuid,uuid,integer,text) TO shehnat_api_staff_review;
-- Request-scoped history: only eligible assigned reviewer or permitted owner.
CREATE FUNCTION public.staff_approval_history(p_actor uuid,p_request uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE r public.approval_requests%ROWTYPE; items jsonb;
BEGIN
 SELECT * INTO r FROM public.approval_requests WHERE id=p_request AND subject_type IN ('identity_kyc','manager_registration','listing_review');
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF NOT public.common_can_review(p_actor,r.current_step_id) OR NOT EXISTS(SELECT 1 FROM public.users u JOIN public.user_roles ur ON ur.user_id=u.id AND ur.revoked_at IS NULL JOIN public.roles ro ON ro.id=ur.role_id AND ro.is_active JOIN public.role_permissions rp ON rp.role_id=ro.id JOIN public.permissions pm ON pm.id=rp.permission_id WHERE u.id=p_actor AND u.status='active' AND u.account_type='staff' AND pm.code=CASE WHEN r.subject_type='listing_review' THEN 'listing.review' ELSE 'application.review' END) OR (r.assigned_to IS DISTINCT FROM p_actor AND NOT (public.common_is_owner(p_actor) AND EXISTS(SELECT 1 FROM public.approval_workflow_steps WHERE id=r.current_step_id AND allow_owner_override))) THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.created_at DESC,q.id DESC),'[]'::jsonb) INTO items FROM (SELECT id,step_id,actor_id,action,assignee_id,reason,created_at FROM public.approval_actions WHERE request_id=r.id ORDER BY created_at DESC,id DESC LIMIT 101) q;
 RETURN jsonb_build_object('items',CASE WHEN jsonb_array_length(items)>100 THEN items-100 ELSE items END,'hasMore',jsonb_array_length(items)>100,'status',r.status,'version',r.version);
END $$;
REVOKE ALL ON FUNCTION public.staff_approval_history(uuid,uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.staff_approval_history(uuid,uuid) TO shehnat_api_staff_review;
COMMIT;
