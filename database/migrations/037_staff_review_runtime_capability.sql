BEGIN;
SET LOCAL search_path=public,pg_catalog;
DO $$
BEGIN
 IF NOT EXISTS(SELECT 1 FROM pg_roles WHERE rolname='shehnat_api_staff_review') THEN
 CREATE ROLE shehnat_api_staff_review NOLOGIN NOINHERIT NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS;
 END IF;
 IF EXISTS(SELECT 1 FROM pg_roles WHERE rolname='shehnat_api_staff_review' AND (rolcanlogin OR rolinherit OR rolsuper OR rolcreaterole OR rolcreatedb OR rolreplication OR rolbypassrls)) OR EXISTS(SELECT 1 FROM pg_auth_members m JOIN pg_roles r ON r.oid=m.member WHERE r.rolname='shehnat_api_staff_review') THEN RAISE EXCEPTION 'unsafe staff review capability'; END IF;
END $$;
CREATE FUNCTION public.staff_application_review(p_actor uuid,p_request uuid,p_subject text,p_mode text,p_document uuid DEFAULT NULL,p_trace text DEFAULT NULL)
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
 SELECT coalesce(jsonb_agg(jsonb_build_object('check_type',c.check_type,'result',c.result,'status',c.status,'reviewed_by',c.reviewed_by,'reviewed_at',c.reviewed_at,'expires_at',c.expires_at)),'[]'::jsonb) INTO checks FROM public.compliance_checks c WHERE c.application_version_id=av.id AND c.party_id=p.id;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES(p_actor,'user',CASE WHEN p_subject='identity_kyc' THEN 'kyc.review_view' ELSE 'manager.review_view' END,'application',a.id);
 RETURN result||jsonb_build_object('documents',docs,'checks',checks);
END $$;
REVOKE ALL ON FUNCTION staff_application_review(uuid,uuid,text,text,uuid,text) FROM PUBLIC;
CREATE FUNCTION public.staff_approval_queue(p_actor uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE can_listing boolean; result jsonb;
BEGIN
 IF NOT EXISTS(SELECT 1 FROM public.users u JOIN public.user_roles ur ON ur.user_id=u.id AND ur.revoked_at IS NULL JOIN public.roles ro ON ro.id=ur.role_id AND ro.is_active JOIN public.role_permissions rp ON rp.role_id=ro.id JOIN public.permissions pm ON pm.id=rp.permission_id WHERE u.id=p_actor AND u.status='active' AND u.account_type='staff' AND pm.code='application.review') THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 SELECT EXISTS(SELECT 1 FROM public.user_roles ur JOIN public.roles ro ON ro.id=ur.role_id AND ro.is_active JOIN public.role_permissions rp ON rp.role_id=ro.id JOIN public.permissions pm ON pm.id=rp.permission_id WHERE ur.user_id=p_actor AND ur.revoked_at IS NULL AND pm.code='listing.review') INTO can_listing;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.requested_at,q.id),'[]'::jsonb) INTO result FROM (SELECT r.id,r.subject_type,r.status,r.current_step_id,r.assigned_to,r.version,r.requested_at FROM public.approval_requests r WHERE r.status='pending' AND (r.subject_type<>'listing_review' OR can_listing) AND public.common_can_review(p_actor,r.current_step_id) AND (r.assigned_to IS NULL OR r.assigned_to=p_actor OR public.common_is_owner(p_actor)) ORDER BY r.requested_at,r.id LIMIT 100) q;
 RETURN result;
END $$;
REVOKE ALL ON FUNCTION staff_approval_queue(uuid) FROM PUBLIC;
GRANT USAGE ON SCHEMA public TO shehnat_api_staff_review;
GRANT EXECUTE ON FUNCTION public.staff_application_review(uuid,uuid,text,text,uuid,text),public.staff_approval_queue(uuid),public.approval_assign_request(uuid,uuid,integer,text,uuid,text),public.kyc_record_check(uuid,uuid,integer,text,text,text),public.kyc_decide_identity(uuid,uuid,integer,text,text,date,uuid,uuid),public.manager_decide_registration(uuid,uuid,integer,text,text,jsonb,bigint,boolean) TO shehnat_api_staff_review;
GRANT SELECT (party_id,trading_name,registration_country_id,registration_number,trading_activities,years_of_experience,previous_shipment_count,exposure_limit,approved_at,version) ON public.manager_profiles TO shehnat_api_onboarding;
GRANT SELECT (party_id,role_code,status) ON public.party_roles TO shehnat_api_onboarding;
DO $$
BEGIN
 IF has_schema_privilege('shehnat_api_staff_review','public','CREATE') OR has_function_privilege('shehnat_api_staff_review','public.ledger_post(text,text,jsonb,text,text,uuid,uuid)','EXECUTE') OR EXISTS(SELECT 1 FROM pg_class c WHERE c.relnamespace='public'::regnamespace AND c.relkind IN ('r','p','v','m','f') AND (has_table_privilege('shehnat_api_staff_review',c.oid,'INSERT,UPDATE,DELETE,TRUNCATE') OR has_any_column_privilege('shehnat_api_staff_review',c.oid,'INSERT,UPDATE'))) THEN RAISE EXCEPTION 'unsafe staff review grants'; END IF;
END $$;
COMMIT;
