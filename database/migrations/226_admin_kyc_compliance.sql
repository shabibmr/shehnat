BEGIN;

-- Owner decision 30. Apply the new window to future checks only.
CREATE FUNCTION public.kyc_record_check(p_actor uuid,p_request uuid,p_version integer,p_type text,p_result text,p_notes text,p_lookup_reference text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE r public.approval_requests%ROWTYPE; v public.application_versions%ROWTYPE; a public.applications%ROWTYPE; s public.approval_workflow_steps%ROWTYPE; cid uuid; ver integer;
BEGIN
 IF p_version IS NULL OR p_version<1 OR p_type IS NULL OR p_type NOT IN ('identity','address','sanctions') OR p_result IS NULL OR p_result NOT IN ('pass','fail','review') OR (p_notes IS NOT NULL AND length(btrim(p_notes)) NOT BETWEEN 1 AND 1000) THEN RAISE EXCEPTION 'invalid compliance check' USING ERRCODE='22023'; END IF;
 IF p_type='sanctions' THEN
  IF p_lookup_reference IS NULL OR length(btrim(p_lookup_reference))>200 OR p_lookup_reference !~ '[^[:space:]]' THEN
   RAISE EXCEPTION 'sanctions_lookup_reference_required' USING ERRCODE='22023';
  END IF;
 ELSIF p_notes IS NULL OR p_lookup_reference IS NOT NULL THEN
  RAISE EXCEPTION 'invalid compliance check' USING ERRCODE='22023';
 END IF;
 SELECT * INTO r FROM public.approval_requests WHERE id=p_request AND subject_type='identity_kyc' FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'KYC review not found' USING ERRCODE='P0002'; END IF;
 SELECT * INTO STRICT s FROM public.approval_workflow_steps WHERE id=r.current_step_id;
 SELECT av.* INTO STRICT v FROM public.approval_subjects sub JOIN public.application_versions av ON av.id=sub.application_version_id WHERE sub.id=r.subject_id;
 SELECT * INTO STRICT a FROM public.applications WHERE id=v.application_id FOR UPDATE;
 PERFORM 1 FROM public.parties WHERE id=a.party_id FOR UPDATE;
 IF NOT public.common_can_review(p_actor,s.id) OR (r.assigned_to IS DISTINCT FROM p_actor AND NOT (public.common_is_owner(p_actor) AND s.allow_owner_override)) OR p_actor IN (r.requested_by,v.submitted_by) THEN RAISE EXCEPTION 'assigned independent reviewer required' USING ERRCODE='42501'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.users u JOIN public.user_roles ur ON ur.user_id=u.id AND ur.revoked_at IS NULL JOIN public.roles ro ON ro.id=ur.role_id AND ro.is_active JOIN public.role_permissions rp ON rp.role_id=ro.id JOIN public.permissions pm ON pm.id=rp.permission_id WHERE u.id=p_actor AND u.status='active' AND u.account_type='staff' AND pm.code='application.approve') THEN RAISE EXCEPTION 'approval permission required' USING ERRCODE='42501'; END IF;
 IF r.status<>'pending' OR r.version IS DISTINCT FROM p_version OR a.current_revision<>v.revision OR a.status NOT IN ('submitted','under_review') THEN RAISE EXCEPTION 'stale KYC review' USING ERRCODE='40001'; END IF;
 INSERT INTO public.compliance_checks(party_id,application_version_id,check_type,status,result,reviewed_by,reviewed_at,completed_at,notes,external_reference,expires_at)
 VALUES(a.party_id,v.id,p_type,'completed',p_result,p_actor,now(),now(),btrim(p_notes),btrim(p_lookup_reference),now()+interval '168 hours') RETURNING id INTO cid;
 UPDATE public.approval_requests SET version=version+1 WHERE id=r.id RETURNING version INTO ver;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES(p_actor,'user','kyc.check_recorded','application',a.id);
 RETURN jsonb_build_object('checkId',cid,'version',ver);
END $$;

-- Existing callers can still record identity and address checks. A legacy
-- generic note never qualifies as a manual sanctions reference.
CREATE OR REPLACE FUNCTION public.kyc_record_check(p_actor uuid,p_request uuid,p_version integer,p_type text,p_result text,p_notes text)
RETURNS jsonb LANGUAGE sql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT public.kyc_record_check(p_actor,p_request,p_version,p_type,p_result,p_notes,NULL::text);
$$;

REVOKE ALL ON FUNCTION public.kyc_record_check(uuid,uuid,integer,text,text,text,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.kyc_record_check(uuid,uuid,integer,text,text,text,text) TO shehnat_api_staff_review;

CREATE OR REPLACE FUNCTION public.kyc_decide_identity(p_actor uuid,p_request uuid,p_version integer,p_action text,p_reason text,p_birth date,p_nationality uuid,p_residence uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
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
 SELECT count(*) INTO n FROM (SELECT DISTINCT ON (check_type) check_type,result,status,expires_at,provider_code,external_reference FROM public.compliance_checks WHERE application_version_id=v.id AND party_id=p.id AND check_type IN ('identity','address','sanctions') ORDER BY check_type,created_at DESC,id DESC) latest WHERE result='pass' AND status='completed' AND expires_at>clock_timestamp()
  AND (check_type<>'sanctions' OR (provider_code IS NULL AND external_reference ~ '[^[:space:]]'));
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

-- Keep the reference inside the existing assigned, current-revision review.
CREATE OR REPLACE FUNCTION public.staff_application_review(p_actor uuid,p_request uuid,p_subject text,p_mode text,p_document uuid DEFAULT NULL,p_trace text DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE ar public.approval_requests%ROWTYPE; av public.application_versions%ROWTYPE; a public.applications%ROWTYPE; p public.parties%ROWTYPE; s public.approval_workflow_steps%ROWTYPE; dv public.document_versions%ROWTYPE; result jsonb; docs jsonb; checks jsonb;
BEGIN
 IF p_subject IS NULL OR p_subject NOT IN ('identity_kyc','manager_registration') OR p_mode IS NULL OR p_mode NOT IN ('detail','download','decision') OR (p_mode='download' AND (p_document IS NULL OR p_trace IS NULL OR length(p_trace) NOT BETWEEN 1 AND 200)) THEN RAISE EXCEPTION 'invalid_review' USING ERRCODE='22023'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.users u JOIN public.user_roles ur ON ur.user_id=u.id AND ur.revoked_at IS NULL JOIN public.roles ro ON ro.id=ur.role_id AND ro.is_active JOIN public.role_permissions rp ON rp.role_id=ro.id JOIN public.permissions pm ON pm.id=rp.permission_id WHERE u.id=p_actor AND u.status='active' AND u.account_type='staff' AND pm.code=CASE WHEN p_mode='decision' THEN 'application.approve' ELSE 'application.review' END) THEN RAISE EXCEPTION 'assigned_reviewer_required' USING ERRCODE='42501'; END IF;
 SELECT * INTO ar FROM public.approval_requests WHERE id=p_request AND subject_type=p_subject FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 SELECT * INTO STRICT s FROM public.approval_workflow_steps WHERE id=ar.current_step_id;
 IF NOT public.common_can_review(p_actor,s.id) OR ar.status<>'pending' OR (ar.assigned_to IS DISTINCT FROM p_actor AND NOT (public.common_is_owner(p_actor) AND s.allow_owner_override)) THEN RAISE EXCEPTION 'assigned_reviewer_required' USING ERRCODE='42501'; END IF;
 SELECT v.* INTO STRICT av FROM public.approval_subjects sub JOIN public.application_versions v ON v.id=sub.application_version_id WHERE sub.id=ar.subject_id;
 SELECT * INTO STRICT a FROM public.applications WHERE id=av.application_id FOR UPDATE;
 SELECT * INTO STRICT p FROM public.parties WHERE id=a.party_id FOR UPDATE;
 IF a.current_revision<>av.revision OR a.status NOT IN ('submitted','under_review') THEN RAISE EXCEPTION 'stale_revision' USING ERRCODE='40001'; END IF;
 IF p_mode='download' THEN
 SELECT v.* INTO dv FROM public.document_links dl JOIN public.document_versions v ON v.id=dl.document_version_id JOIN public.documents d ON d.id=v.document_id WHERE dl.application_version_id=av.id AND v.id=p_document AND d.owner_party_id=p.id AND d.status='active' AND v.scan_status='clean' AND (p_subject<>'manager_registration' OR d.document_type='trading_profile') LIMIT 1 FOR SHARE OF d,v;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 INSERT INTO public.document_access_logs(document_version_id,actor_id,action,request_id) VALUES(dv.id,p_actor,'download',p_trace);
 RETURN jsonb_build_object('storage_key',dv.storage_key,'encryption_key_id',dv.encryption_key_id,'sha256',dv.sha256,'mime_type',dv.mime_type);
 END IF;
 result:=jsonb_build_object('application_id',a.id,'revision_id',av.id,'revision',av.revision,'version',ar.version,'display_name',p.display_name,'submitted_by',av.submitted_by,'requested_by',ar.requested_by,'submitted_data_encrypted',encode(av.submitted_data_encrypted,'hex'),'encryption_key_id',av.encryption_key_id,'content_hash',av.content_hash);
 IF p_mode='decision' THEN RETURN result; END IF;
 SELECT coalesce(jsonb_agg(jsonb_build_object('id',v.id,'document_type',d.document_type,'mime_type',v.mime_type)||CASE WHEN p_subject='identity_kyc' THEN jsonb_build_object('size_bytes',v.size_bytes::text) ELSE '{}'::jsonb END ORDER BY v.id),'[]'::jsonb) INTO docs FROM public.document_links dl JOIN public.document_versions v ON v.id=dl.document_version_id JOIN public.documents d ON d.id=v.document_id WHERE dl.application_version_id=av.id AND d.owner_party_id=p.id AND d.status='active' AND v.scan_status='clean';
 SELECT coalesce(jsonb_agg(jsonb_build_object('id',c.id,'notes',c.notes,'created_at',c.reviewed_at,'check_type',c.check_type,'result',c.result,'status',c.status,'reviewed_by',c.reviewed_by,'reviewed_at',c.reviewed_at,'expires_at',c.expires_at,'lookup_reference',CASE WHEN c.check_type='sanctions' AND c.provider_code IS NULL THEN c.external_reference END) ORDER BY c.reviewed_at,c.id),'[]'::jsonb) INTO checks FROM public.compliance_checks c WHERE c.application_version_id=av.id AND c.party_id=p.id;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES(p_actor,'user',CASE WHEN p_subject='identity_kyc' THEN 'kyc.review_view' ELSE 'manager.review_view' END,'application',a.id);
 RETURN result||jsonb_build_object('documents',docs,'checks',checks);
END $$;

COMMIT;
