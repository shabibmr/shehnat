BEGIN;
-- Return recorded notes only through the existing assigned/current-revision staff review boundary.
-- No grants, roles, authorization predicates, or financial rules change.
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
 SELECT coalesce(jsonb_agg(jsonb_build_object('id',c.id,'notes',c.notes,'created_at',c.reviewed_at,'check_type',c.check_type,'result',c.result,'status',c.status,'reviewed_by',c.reviewed_by,'reviewed_at',c.reviewed_at,'expires_at',c.expires_at) ORDER BY c.reviewed_at,c.id),'[]'::jsonb) INTO checks FROM public.compliance_checks c WHERE c.application_version_id=av.id AND c.party_id=p.id;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES(p_actor,'user',CASE WHEN p_subject='identity_kyc' THEN 'kyc.review_view' ELSE 'manager.review_view' END,'application',a.id);
 RETURN result||jsonb_build_object('documents',docs,'checks',checks);
END $$;
COMMIT;
