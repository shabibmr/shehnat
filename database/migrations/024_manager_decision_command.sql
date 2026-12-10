BEGIN;
SET LOCAL search_path=public,pg_catalog;
-- The trusted OIDC service decrypts and verifies the immutable submitted profile.
CREATE FUNCTION manager_decide_registration(p_actor uuid,p_request uuid,p_version integer,p_action text,p_reason text,p_profile jsonb,p_limit bigint,p_verified boolean)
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
 UPDATE public.applications SET status='rejected',rejected_at=now(),decision_reason=p_reason,version=version+1,updated_at=now() WHERE id=a.id;
 END IF;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(p_actor,'user','manager.'||r.status,'application',a.id,CASE WHEN r.status='approved' THEN jsonb_build_object('tradingVerified',true,'exposureLimitCents',p_limit::text) ELSE '{}'::jsonb END);
 INSERT INTO public.notifications(recipient_user_id,channel,template_code,dedupe_key,status,delivered_at) VALUES(p.user_id,'in_app','manager.'||r.status,'manager:'||v.id||':notification','delivered',now());
 INSERT INTO public.outbox_events(event_type,aggregate_type,aggregate_id,dedupe_key) VALUES('manager.'||r.status,'application',a.id,'manager:'||v.id||':'||r.status);
 RETURN jsonb_build_object('status',r.status,'version',r.version,'managerActivated',r.status='approved');
END $$;
REVOKE ALL ON FUNCTION manager_decide_registration(uuid,uuid,integer,text,text,jsonb,bigint,boolean) FROM PUBLIC;
COMMIT;
