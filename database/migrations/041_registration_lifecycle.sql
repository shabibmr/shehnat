BEGIN;
SET LOCAL search_path=public,pg_catalog;
ALTER TABLE public.applications DROP CONSTRAINT applications_status_check;
ALTER TABLE public.applications ADD CONSTRAINT applications_status_check CHECK (status IN ('draft','submitted','under_review','approved','returned','rejected','withdrawn'));
ALTER TABLE public.parties DROP CONSTRAINT parties_kyc_status_check;
ALTER TABLE public.parties ADD CONSTRAINT parties_kyc_status_check CHECK (kyc_status IN ('not_submitted','pending','approved','returned','rejected','expired'));
-- Legacy rejects may have been returns. Only classify from the immutable current revision's decision.
-- Refuse ambiguous duplicate histories rather than silently choosing or discarding an application.
DO $$
BEGIN
 IF EXISTS(SELECT 1 FROM public.applications WHERE application_type IN ('identity_kyc','manager_registration') AND status IN ('draft','submitted','under_review','rejected') GROUP BY party_id,application_type HAVING count(*)>1) THEN
  RAISE EXCEPTION 'registration lifecycle migration requires reconciliation of duplicate open/rejected applications';
 END IF;
END $$;
UPDATE public.applications a SET status='returned',rejected_at=NULL,version=a.version+1,updated_at=now()
WHERE a.status='rejected' AND a.application_type IN ('identity_kyc','manager_registration')
AND EXISTS(SELECT 1 FROM public.application_versions v JOIN public.approval_subjects s ON s.application_version_id=v.id JOIN public.approval_requests r ON r.subject_id=s.id WHERE v.application_id=a.id AND v.revision=a.current_revision AND r.status='returned');
UPDATE public.parties p SET kyc_status='returned',version=p.version+1,updated_at=now()
WHERE p.kyc_status='rejected' AND EXISTS(SELECT 1 FROM public.applications a WHERE a.party_id=p.id AND a.application_type='identity_kyc' AND a.status='returned');
CREATE UNIQUE INDEX uq_registration_unresolved ON public.applications(party_id,application_type)
WHERE application_type IN ('identity_kyc','manager_registration') AND status IN ('draft','submitted','under_review','returned','rejected');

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
 UPDATE public.applications SET status=r.status,rejected_at=CASE WHEN r.status='rejected' THEN now() ELSE NULL END,decision_reason=btrim(p_reason),version=version+1,updated_at=now() WHERE id=a.id;
 UPDATE public.parties SET kyc_status=r.status,version=version+1,updated_at=now() WHERE id=p.id;
 END IF;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(p_actor,'user','kyc.'||r.status,'application',a.id,jsonb_build_object('from',a.status,'to',r.status,'revision',v.revision,'reason',p_reason,'approvalRequestId',r.id));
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
 UPDATE public.applications SET status=r.status,rejected_at=CASE WHEN r.status='rejected' THEN now() ELSE NULL END,decision_reason=btrim(p_reason),version=version+1,updated_at=now() WHERE id=a.id;
 END IF;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(p_actor,'user','manager.'||r.status,'application',a.id,CASE WHEN r.status='approved' THEN jsonb_build_object('tradingVerified',true,'exposureLimitCents',p_limit::text) ELSE jsonb_build_object('from',a.status,'to',r.status,'revision',v.revision,'reason',p_reason,'approvalRequestId',r.id) END);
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
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(p_actor,'user','kyc.submit','application',a.id,jsonb_build_object('from',a.status,'to','submitted','revision',rev));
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
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(p_actor,'user','manager.submit','application',a.id,jsonb_build_object('from',a.status,'to','submitted','revision',rev));
 INSERT INTO public.outbox_events(event_type,aggregate_type,aggregate_id,dedupe_key) VALUES('manager.submitted','application',a.id,'manager:'||vid||':submitted');
 RETURN jsonb_build_object('applicationId',a.id,'revision',rev,'approvalRequestId',aid,'status','submitted','version',a.version+1);
END $$;

CREATE FUNCTION public.registration_reopen(p_actor uuid,p_application uuid,p_version integer,p_reason text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE a public.applications%ROWTYPE; pt public.parties%ROWTYPE;
BEGIN
 IF NOT public.common_is_owner(p_actor) THEN RAISE EXCEPTION 'owner_required' USING ERRCODE='42501'; END IF;
 IF p_version IS NULL OR p_version<1 OR p_reason IS NULL OR length(btrim(p_reason)) NOT BETWEEN 1 AND 1000 THEN RAISE EXCEPTION 'invalid_reopen' USING ERRCODE='22023'; END IF;
 SELECT * INTO a FROM public.applications WHERE id=p_application AND application_type IN ('identity_kyc','manager_registration') FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF a.status<>'rejected' OR a.version<>p_version THEN RAISE EXCEPTION 'invalid_application_state' USING ERRCODE='40001'; END IF;
 SELECT * INTO STRICT pt FROM public.parties WHERE id=a.party_id FOR UPDATE;
 IF pt.status<>'active' OR NOT EXISTS(SELECT 1 FROM public.users WHERE id=pt.user_id AND status='active') OR (a.application_type='identity_kyc' AND pt.kyc_status<>'rejected') OR (a.application_type='manager_registration' AND (pt.kyc_status<>'approved' OR EXISTS(SELECT 1 FROM public.party_roles WHERE party_id=pt.id AND role_code='manager' AND status IN ('active','suspended','revoked')))) THEN RAISE EXCEPTION 'invalid_party_state' USING ERRCODE='40001'; END IF;
 UPDATE public.applications SET status='returned',rejected_at=NULL,decision_reason=btrim(p_reason),version=version+1,updated_at=now() WHERE id=a.id;
 IF a.application_type='identity_kyc' THEN UPDATE public.parties SET kyc_status='returned',version=version+1,updated_at=now() WHERE id=pt.id; END IF;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(p_actor,'user','registration.reopen','application',a.id,jsonb_build_object('from','rejected','to','returned','reason',btrim(p_reason),'revision',a.current_revision,'previousReason',a.decision_reason));
 INSERT INTO public.outbox_events(event_type,aggregate_type,aggregate_id,dedupe_key) VALUES('registration.reopened','application',a.id,'registration:'||a.id||':reopen:'||(a.version+1));
 INSERT INTO public.notifications(recipient_user_id,channel,template_code,dedupe_key,payload,status,delivered_at) VALUES(pt.user_id,'in_app','registration.reopened','registration:'||a.id||':reopen:'||(a.version+1),jsonb_build_object('applicationId',a.id,'reason',btrim(p_reason)),'delivered',now());
 RETURN jsonb_build_object('applicationId',a.id,'status','returned','version',a.version+1,'revision',a.current_revision);
END $$;
REVOKE ALL ON FUNCTION public.registration_reopen(uuid,uuid,integer,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.registration_reopen(uuid,uuid,integer,text) TO shehnat_api_staff_review;
COMMIT;
