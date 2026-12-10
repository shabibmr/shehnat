BEGIN;
SET LOCAL search_path=public,pg_catalog;
CREATE FUNCTION kyc_upload_evidence(p_actor uuid,p_type text,p_filename text,p_mime text,p_size bigint,p_hash text,p_storage text,p_key text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public AS $$
DECLARE pid uuid; did uuid; vid uuid;
BEGIN
 SELECT p.id INTO pid FROM public.parties p JOIN public.users u ON u.id=p.user_id WHERE u.id=p_actor AND u.status='active' AND u.account_type='customer' AND p.status='active' AND EXISTS (SELECT 1 FROM public.user_roles ur JOIN public.roles r ON r.id=ur.role_id AND r.is_active JOIN public.role_permissions rp ON rp.role_id=r.id JOIN public.permissions pm ON pm.id=rp.permission_id WHERE ur.user_id=u.id AND ur.revoked_at IS NULL AND pm.code='application.submit');
 IF NOT FOUND THEN RAISE EXCEPTION 'customer access denied' USING ERRCODE='42501'; END IF;
 IF p_type IS NULL OR p_type NOT IN ('photo_id','proof_of_address','trading_profile','listing_evidence') OR p_mime IS NULL OR p_mime NOT IN ('application/pdf','image/jpeg','image/png') OR p_filename IS NULL OR length(p_filename) NOT BETWEEN 1 AND 200 OR p_size IS NULL OR p_size NOT BETWEEN 1 AND 5242880 OR p_hash IS NULL OR p_hash !~ '^[0-9a-f]{64}$' OR p_storage IS NULL OR length(btrim(p_storage))=0 OR p_key IS NULL OR length(btrim(p_key))=0 THEN RAISE EXCEPTION 'invalid evidence metadata' USING ERRCODE='22023'; END IF;
 INSERT INTO public.documents(owner_party_id,document_type,created_by) VALUES(pid,p_type,p_actor) RETURNING id INTO did;
 INSERT INTO public.document_versions(document_id,revision,original_filename,mime_type,size_bytes,sha256,storage_key,encryption_key_id,scan_status,uploaded_by) VALUES(did,1,p_filename,p_mime,p_size,p_hash,p_storage,p_key,'clean',p_actor) RETURNING id INTO vid;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES(p_actor,'user','document.upload','document_version',vid);
 RETURN jsonb_build_object('documentId',did,'documentVersionId',vid,'scanStatus','clean');
END $$;
REVOKE ALL ON FUNCTION kyc_upload_evidence(uuid,text,text,text,bigint,text,text,text) FROM PUBLIC;

CREATE FUNCTION kyc_submit_identity(p_actor uuid,p_application uuid,p_version integer,p_dob date,p_nationality uuid,p_residence uuid,p_occupation text,p_source text,p_docs uuid[],p_ack boolean,p_snapshot bytea,p_key text,p_hash text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public AS $$
DECLARE pid uuid; a public.applications%ROWTYPE; party public.parties%ROWTYPE; wid uuid; sid uuid; vid uuid; subid uuid; aid uuid; rev integer; n integer; kinds integer;
BEGIN
 SELECT p.id INTO pid FROM public.parties p JOIN public.users u ON u.id=p.user_id WHERE u.id=p_actor AND u.status='active' AND u.account_type='customer' AND p.status='active' AND EXISTS (SELECT 1 FROM public.user_roles ur JOIN public.roles r ON r.id=ur.role_id AND r.is_active JOIN public.role_permissions rp ON rp.role_id=r.id JOIN public.permissions pm ON pm.id=rp.permission_id WHERE ur.user_id=u.id AND ur.revoked_at IS NULL AND pm.code='application.submit');
 IF NOT FOUND THEN RAISE EXCEPTION 'customer access denied' USING ERRCODE='42501'; END IF;
 IF p_version IS NULL OR p_version<1 OR p_dob IS NULL OR p_nationality IS NULL OR p_residence IS NULL OR p_occupation IS NULL OR length(btrim(p_occupation)) NOT BETWEEN 1 AND 200 OR p_source IS NULL OR length(btrim(p_source)) NOT BETWEEN 1 AND 200 OR p_ack IS DISTINCT FROM true OR p_docs IS NULL OR cardinality(p_docs)<>2 OR p_snapshot IS NULL OR octet_length(p_snapshot)<28 OR p_key IS NULL OR length(btrim(p_key))=0 OR p_hash IS NULL OR p_hash<>encode(sha256(p_snapshot),'hex') THEN RAISE EXCEPTION 'invalid submission' USING ERRCODE='22023'; END IF;
 SELECT * INTO a FROM public.applications WHERE id=p_application AND party_id=pid FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF a.application_type<>'identity_kyc' OR a.status NOT IN ('draft','rejected') OR a.version<>p_version THEN RAISE EXCEPTION 'invalid_application_state' USING ERRCODE='40001'; END IF;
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
REVOKE ALL ON FUNCTION kyc_submit_identity(uuid,uuid,integer,date,uuid,uuid,text,text,uuid[],boolean,bytea,text,text) FROM PUBLIC;
COMMIT;
