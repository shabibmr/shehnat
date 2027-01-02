BEGIN;
-- ADW-020/021. Staff create a Deal Broker and register them for trading with
-- the agreement they signed on paper. The identity check stays the customer's
-- own (238): they sign in, accept the terms and submit it. The registration is
-- then reviewed by someone who neither submitted it nor uploaded a document.

-- As staff_create_investor, plus the open registration that marks the party as a
-- broker in progress.
CREATE FUNCTION public.staff_start_broker_registration(p_actor uuid,p_party uuid) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE aid uuid;
BEGIN
 IF NOT public.staff_holds_permission(p_actor,'application.review') THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 PERFORM 1 FROM public.parties p JOIN public.users u ON u.id=p.user_id WHERE p.id=p_party AND u.account_type='customer' FOR UPDATE OF p;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.parties p JOIN public.users u ON u.id=p.user_id WHERE p.id=p_party AND p.status='active' AND u.status IN ('active','pending_verification'))
  OR EXISTS(SELECT 1 FROM public.party_roles WHERE party_id=p_party AND role_code='manager' AND status IN ('active','suspended','revoked')) THEN RAISE EXCEPTION 'manager_not_eligible' USING ERRCODE='23514'; END IF;
 INSERT INTO public.applications(application_number,party_id,application_type,status) VALUES(left(uuidv7()::text,30),p_party,'manager_registration','draft') ON CONFLICT DO NOTHING RETURNING id INTO aid;
 IF aid IS NULL THEN RAISE EXCEPTION 'registration_exists' USING ERRCODE='23505'; END IF;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(p_actor,'user','broker.registration_start','application',aid,jsonb_build_object('partyId',p_party));
 RETURN jsonb_build_object('partyId',p_party);
END $$;

CREATE FUNCTION public.staff_create_broker(p_actor uuid,p_email text,p_first text,p_display text) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 RETURN public.staff_start_broker_registration(p_actor,(public.staff_create_investor(p_actor,p_email,p_first,p_display)->>'partyId')::uuid);
END $$;

-- Registrations nobody has submitted yet, or that were returned. Includes the
-- ones customers opened themselves in the Deal Broker app.
CREATE FUNCTION public.staff_broker_registrations(p_actor uuid,p_before uuid,p_limit integer) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE result jsonb; items jsonb; more boolean;
BEGIN
 IF NOT public.staff_holds_permission(p_actor,'application.review') THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 IF p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 100 THEN RAISE EXCEPTION 'invalid page size' USING ERRCODE='22023'; END IF;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.id DESC),'[]'::jsonb) INTO result FROM (
  SELECT a.id,p.id AS "partyId",p.party_number AS "partyNumber",p.display_name AS "displayName",u.email,u.oidc_issuer IS NOT NULL AS "signedIn",p.kyc_status AS "kycStatus",a.status,a.created_at AS "startedAt"
  FROM public.applications a JOIN public.parties p ON p.id=a.party_id JOIN public.users u ON u.id=p.user_id
  WHERE a.application_type='manager_registration' AND a.status IN ('draft','returned') AND (p_before IS NULL OR a.id<p_before)
  ORDER BY a.id DESC LIMIT p_limit+1) q;
 more:=jsonb_array_length(result)>p_limit;
 items:=CASE WHEN more THEN result-p_limit ELSE result END;
 RETURN jsonb_build_object('items',items,'hasMore',more,'nextCursor',CASE WHEN more THEN items->(p_limit-1)->>'id' ELSE NULL END);
END $$;

-- 'submitted' is the last submission, still encrypted, while a returned
-- registration is being corrected.
CREATE FUNCTION public.staff_read_broker_registration(p_actor uuid,p_party uuid) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE p public.parties%ROWTYPE; u public.users%ROWTYPE; a public.applications%ROWTYPE; docs jsonb; sent jsonb;
BEGIN
 IF NOT public.staff_holds_permission(p_actor,'application.review') THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 SELECT * INTO p FROM public.parties WHERE id=p_party;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 SELECT * INTO STRICT u FROM public.users WHERE id=p.user_id;
 SELECT * INTO a FROM public.applications WHERE party_id=p.id AND application_type='manager_registration' ORDER BY id DESC LIMIT 1;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 SELECT coalesce(jsonb_agg(jsonb_build_object('documentVersionId',v.id,'documentType',d.document_type,'filename',v.original_filename,'uploadedAt',v.created_at) ORDER BY v.id DESC),'[]'::jsonb) INTO docs
 FROM public.documents d JOIN public.document_versions v ON v.document_id=d.id
 WHERE d.owner_party_id=p.id AND d.document_type IN ('trading_profile','trade_licence','broker_agreement') AND d.status='active' AND v.scan_status='clean';
 IF a.status='returned' THEN
  SELECT jsonb_build_object('data',encode(v.submitted_data_encrypted,'hex'),'keyId',v.encryption_key_id,'hash',v.content_hash) INTO sent FROM public.application_versions v WHERE v.application_id=a.id AND v.revision=a.current_revision;
 END IF;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES(p_actor,'user','broker.registration_view','application',a.id);
 RETURN jsonb_build_object('partyId',p.id,'displayName',p.display_name,'email',u.email,'signedIn',u.oidc_issuer IS NOT NULL,'kycStatus',p.kyc_status,'status',a.status,'version',a.version,'decisionReason',a.decision_reason,'documents',docs,'submitted',sent);
END $$;

CREATE FUNCTION public.staff_upload_broker_document(p_actor uuid,p_party uuid,p_type text,p_filename text,p_mime text,p_size bigint,p_hash text,p_storage text,p_key text) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE did uuid; vid uuid;
BEGIN
 IF NOT public.staff_holds_permission(p_actor,'application.review') THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 IF p_type IS NULL OR p_type NOT IN ('trading_profile','trade_licence','broker_agreement') OR p_mime IS NULL OR p_mime NOT IN ('application/pdf','image/jpeg','image/png') OR p_filename IS NULL OR length(p_filename) NOT BETWEEN 1 AND 200 OR p_size IS NULL OR p_size NOT BETWEEN 1 AND 5242880 OR p_hash IS NULL OR p_hash !~ '^[0-9a-f]{64}$' OR p_storage IS NULL OR length(btrim(p_storage))=0 OR p_key IS NULL OR length(btrim(p_key))=0 THEN RAISE EXCEPTION 'invalid evidence metadata' USING ERRCODE='22023'; END IF;
 PERFORM 1 FROM public.applications WHERE party_id=p_party AND application_type='manager_registration' AND status IN ('draft','returned') FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'registration_closed' USING ERRCODE='23514'; END IF;
 INSERT INTO public.documents(owner_party_id,document_type,created_by) VALUES(p_party,p_type,p_actor) RETURNING id INTO did;
 INSERT INTO public.document_versions(document_id,revision,original_filename,mime_type,size_bytes,sha256,storage_key,encryption_key_id,scan_status,uploaded_by) VALUES(did,1,p_filename,p_mime,p_size,p_hash,p_storage,p_key,'clean',p_actor) RETURNING id INTO vid;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES(p_actor,'user','document.upload','document_version',vid),(p_actor,'user','broker.document_uploaded','party',p_party);
 RETURN jsonb_build_object('documentId',did,'documentVersionId',vid,'scanStatus','clean');
END $$;

-- manager_submit_registration (041) with staff as the submitter. Eligibility is
-- the same; the signed agreement replaces the applicant's own acknowledgement,
-- and a business also needs its trade licence.
-- The broker is the requester and the staff member the submitter; neither can review.
CREATE FUNCTION public.staff_submit_broker_registration(p_actor uuid,p_party uuid,p_version integer,p_trader text,p_country uuid,p_trading uuid,p_licence uuid,p_agreement uuid,p_snapshot bytea,p_key text,p_hash text) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE a public.applications%ROWTYPE; pt public.parties%ROWTYPE; wid uuid; sid uuid; vid uuid; subid uuid; aid uuid; rev integer; n integer;
BEGIN
 IF NOT public.staff_holds_permission(p_actor,'application.review') THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 IF p_version IS NULL OR p_version<1 OR p_trader IS NULL OR p_trader NOT IN ('business','individual') OR p_country IS NULL OR p_trading IS NULL OR p_agreement IS NULL OR (p_trader='business')<>(p_licence IS NOT NULL) OR p_snapshot IS NULL OR octet_length(p_snapshot) NOT BETWEEN 28 AND 65536 OR p_key IS NULL OR length(btrim(p_key))=0 OR p_hash IS NULL OR p_hash<>encode(sha256(p_snapshot),'hex') THEN RAISE EXCEPTION 'invalid submission' USING ERRCODE='22023'; END IF;
 SELECT * INTO a FROM public.applications WHERE party_id=p_party AND application_type='manager_registration' ORDER BY id DESC LIMIT 1 FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF a.status NOT IN ('draft','returned') OR a.version<>p_version THEN RAISE EXCEPTION 'stale_version' USING ERRCODE='40001'; END IF;
 SELECT * INTO STRICT pt FROM public.parties WHERE id=p_party FOR UPDATE;
 IF pt.status<>'active' OR pt.kyc_status<>'approved' OR NOT EXISTS(SELECT 1 FROM public.users WHERE id=pt.user_id AND status='active' AND account_type='customer') OR EXISTS(SELECT 1 FROM public.party_roles WHERE party_id=p_party AND role_code='manager' AND status IN ('active','suspended','revoked')) OR EXISTS(SELECT 1 FROM public.party_restrictions WHERE party_id=p_party AND restriction_type IN ('listing_block','account_suspension') AND effective_from<=now() AND (effective_to IS NULL OR effective_to>now()) AND released_at IS NULL) THEN RAISE EXCEPTION 'manager_not_eligible' USING ERRCODE='23514'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.countries WHERE id=p_country AND is_active) OR EXISTS(SELECT 1 FROM public.country_restrictions WHERE country_id IN (p_country,pt.residence_country_id) AND restriction_type IN ('registration','all') AND effective_from<=now() AND (effective_to IS NULL OR effective_to>now()) AND revoked_at IS NULL) THEN RAISE EXCEPTION 'country_restricted' USING ERRCODE='23514'; END IF;
 PERFORM dv.id FROM public.document_versions dv JOIN public.documents d ON d.id=dv.document_id
 WHERE d.owner_party_id=p_party AND d.status='active' AND dv.scan_status='clean'
  AND (dv.id,d.document_type) IN ((p_trading,'trading_profile'),(p_licence,'trade_licence'),(p_agreement,'broker_agreement')) FOR SHARE OF dv,d;
 GET DIAGNOSTICS n=ROW_COUNT;
 IF n<>2+(p_trader='business')::integer THEN RAISE EXCEPTION 'broker_documents_required' USING ERRCODE='23514'; END IF;
 BEGIN SELECT w.id,s.id INTO STRICT wid,sid FROM public.approval_workflows w JOIN LATERAL(SELECT id FROM public.approval_workflow_steps WHERE workflow_id=w.id ORDER BY sequence_no LIMIT 1)s ON true WHERE w.code='manager_registration' AND w.subject_type='manager_registration' AND w.status='published'; EXCEPTION WHEN no_data_found OR too_many_rows THEN RAISE EXCEPTION 'manager_workflow_unavailable' USING ERRCODE='P0001'; END;
 rev:=a.current_revision+1;
 INSERT INTO public.application_versions(application_id,revision,submitted_data_encrypted,encryption_key_id,submitted_by,content_hash) VALUES(a.id,rev,p_snapshot,p_key,p_actor,p_hash) RETURNING id INTO vid;
 INSERT INTO public.document_links(document_version_id,application_version_id,purpose,linked_by)
 SELECT x.id,vid,x.kind,p_actor FROM (VALUES(p_trading,'trading_profile'),(p_licence,'trade_licence'),(p_agreement,'broker_agreement')) x(id,kind) WHERE x.id IS NOT NULL;
 UPDATE public.applications SET status='submitted',current_revision=rev,submitted_at=now(),rejected_at=NULL,decision_reason=NULL,version=version+1,updated_at=now() WHERE id=a.id;
 INSERT INTO public.approval_subjects(subject_type,application_version_id) VALUES('manager_registration',vid) RETURNING id INTO subid;
 INSERT INTO public.approval_requests(subject_id,subject_type,workflow_id,requested_by,current_step_id) VALUES(subid,'manager_registration',wid,pt.user_id,sid) RETURNING id INTO aid;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(p_actor,'user','manager.submit','application',a.id,jsonb_build_object('from',a.status,'to','submitted','revision',rev,'byStaff',true,'traderType',p_trader));
 INSERT INTO public.outbox_events(event_type,aggregate_type,aggregate_id,dedupe_key) VALUES('manager.submitted','application',a.id,'manager:'||vid||':submitted');
 RETURN jsonb_build_object('approvalRequestId',aid,'status','submitted');
END $$;

-- Migration 237 version, except that a registration's reviewer can also open the
-- trade licence and the signed agreement.
CREATE OR REPLACE FUNCTION public.staff_application_review(p_actor uuid,p_request uuid,p_subject text,p_mode text,p_document uuid DEFAULT NULL,p_trace text DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE ar public.approval_requests%ROWTYPE; av public.application_versions%ROWTYPE; a public.applications%ROWTYPE; p public.parties%ROWTYPE; s public.approval_workflow_steps%ROWTYPE; dv public.document_versions%ROWTYPE; result jsonb; docs jsonb; checks jsonb;
BEGIN
 IF p_subject IS NULL OR p_subject NOT IN ('identity_kyc','manager_registration') OR p_mode IS NULL OR p_mode NOT IN ('detail','download','decision') OR (p_mode='download' AND (p_document IS NULL OR p_trace IS NULL OR length(p_trace) NOT BETWEEN 1 AND 200)) THEN RAISE EXCEPTION 'invalid_review' USING ERRCODE='22023'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.users u JOIN public.user_roles ur ON ur.user_id=u.id AND ur.revoked_at IS NULL JOIN public.roles ro ON ro.id=ur.role_id AND ro.is_active JOIN public.role_permissions rp ON rp.role_id=ro.id JOIN public.permissions pm ON pm.id=rp.permission_id WHERE u.id=p_actor AND u.status='active' AND u.account_type='staff' AND pm.code=CASE WHEN p_mode='decision' THEN 'application.approve' ELSE 'application.review' END) THEN RAISE EXCEPTION 'assigned_reviewer_required' USING ERRCODE='42501'; END IF;
 SELECT * INTO ar FROM public.approval_requests WHERE id=p_request AND (subject_type=p_subject OR (p_subject='identity_kyc' AND subject_type='kyc_renewal')) FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 SELECT * INTO STRICT s FROM public.approval_workflow_steps WHERE id=ar.current_step_id;
 IF NOT public.common_can_review(p_actor,s.id) OR ar.status<>'pending' OR (ar.assigned_to IS DISTINCT FROM p_actor AND NOT (public.common_is_owner(p_actor) AND s.allow_owner_override)) THEN RAISE EXCEPTION 'assigned_reviewer_required' USING ERRCODE='42501'; END IF;
 SELECT v.* INTO STRICT av FROM public.approval_subjects sub JOIN public.application_versions v ON v.id=sub.application_version_id WHERE sub.id=ar.subject_id;
 SELECT * INTO STRICT a FROM public.applications WHERE id=av.application_id FOR UPDATE;
 SELECT * INTO STRICT p FROM public.parties WHERE id=a.party_id FOR UPDATE;
 IF a.current_revision<>av.revision OR a.status NOT IN ('submitted','under_review') THEN RAISE EXCEPTION 'stale_revision' USING ERRCODE='40001'; END IF;
 IF p_mode='download' THEN
 SELECT v.* INTO dv FROM public.document_links dl JOIN public.document_versions v ON v.id=dl.document_version_id JOIN public.documents d ON d.id=v.document_id WHERE dl.application_version_id=av.id AND v.id=p_document AND d.owner_party_id=p.id AND d.status='active' AND v.scan_status='clean' AND (p_subject<>'manager_registration' OR d.document_type IN ('trading_profile','trade_licence','broker_agreement')) LIMIT 1 FOR SHARE OF d,v;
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

REVOKE ALL ON FUNCTION public.staff_start_broker_registration(uuid,uuid),public.staff_create_broker(uuid,text,text,text),public.staff_broker_registrations(uuid,uuid,integer),public.staff_read_broker_registration(uuid,uuid),public.staff_upload_broker_document(uuid,uuid,text,text,text,bigint,text,text,text),public.staff_submit_broker_registration(uuid,uuid,integer,text,uuid,uuid,uuid,uuid,bytea,text,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.staff_start_broker_registration(uuid,uuid),public.staff_create_broker(uuid,text,text,text),public.staff_broker_registrations(uuid,uuid,integer),public.staff_read_broker_registration(uuid,uuid),public.staff_upload_broker_document(uuid,uuid,text,text,text,bigint,text,text,text),public.staff_submit_broker_registration(uuid,uuid,integer,text,uuid,uuid,uuid,uuid,bytea,text,text) TO shehnat_api_staff_review;
COMMIT;
