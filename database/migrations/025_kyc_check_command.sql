BEGIN;
SET LOCAL search_path=public,pg_catalog;
CREATE FUNCTION kyc_record_check(p_actor uuid,p_request uuid,p_version integer,p_type text,p_result text,p_notes text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public AS $$
DECLARE r public.approval_requests%ROWTYPE; v public.application_versions%ROWTYPE; a public.applications%ROWTYPE; s public.approval_workflow_steps%ROWTYPE; cid uuid; ver integer;
BEGIN
 IF p_version IS NULL OR p_version<1 OR p_type IS NULL OR p_type NOT IN ('identity','address','sanctions') OR p_result IS NULL OR p_result NOT IN ('pass','fail','review') OR p_notes IS NULL OR length(btrim(p_notes)) NOT BETWEEN 1 AND 1000 THEN RAISE EXCEPTION 'invalid compliance check' USING ERRCODE='22023'; END IF;
 SELECT * INTO r FROM public.approval_requests WHERE id=p_request AND subject_type='identity_kyc' FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'KYC review not found' USING ERRCODE='P0002'; END IF;
 SELECT * INTO STRICT s FROM public.approval_workflow_steps WHERE id=r.current_step_id;
 SELECT av.* INTO STRICT v FROM public.approval_subjects sub JOIN public.application_versions av ON av.id=sub.application_version_id WHERE sub.id=r.subject_id;
 SELECT * INTO STRICT a FROM public.applications WHERE id=v.application_id FOR UPDATE;
 PERFORM 1 FROM public.parties WHERE id=a.party_id FOR UPDATE;
 IF NOT public.common_can_review(p_actor,s.id) OR (r.assigned_to IS DISTINCT FROM p_actor AND NOT (public.common_is_owner(p_actor) AND s.allow_owner_override)) OR p_actor IN (r.requested_by,v.submitted_by) THEN RAISE EXCEPTION 'assigned independent reviewer required' USING ERRCODE='42501'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.users u JOIN public.user_roles ur ON ur.user_id=u.id AND ur.revoked_at IS NULL JOIN public.roles ro ON ro.id=ur.role_id AND ro.is_active JOIN public.role_permissions rp ON rp.role_id=ro.id JOIN public.permissions pm ON pm.id=rp.permission_id WHERE u.id=p_actor AND u.status='active' AND u.account_type='staff' AND pm.code='application.approve') THEN RAISE EXCEPTION 'approval permission required' USING ERRCODE='42501'; END IF;
 IF r.status<>'pending' OR r.version IS DISTINCT FROM p_version OR a.current_revision<>v.revision OR a.status NOT IN ('submitted','under_review') THEN RAISE EXCEPTION 'stale KYC review' USING ERRCODE='40001'; END IF;
 INSERT INTO public.compliance_checks(party_id,application_version_id,check_type,status,result,reviewed_by,reviewed_at,completed_at,notes,expires_at)
 VALUES(a.party_id,v.id,p_type,'completed',p_result,p_actor,now(),now(),p_notes,now()+interval '24 hours') RETURNING id INTO cid;
 UPDATE public.approval_requests SET version=version+1 WHERE id=r.id RETURNING version INTO ver;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES(p_actor,'user','kyc.check_recorded','application',a.id);
 RETURN jsonb_build_object('checkId',cid,'version',ver);
END $$;
REVOKE ALL ON FUNCTION kyc_record_check(uuid,uuid,integer,text,text,text) FROM PUBLIC;
COMMIT;
