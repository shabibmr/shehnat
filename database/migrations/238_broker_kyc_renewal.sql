BEGIN;
SET LOCAL search_path=public,pg_catalog;

-- Deal Broker KYC renewal. Owner rules: after the approved identity expires no
-- new listing may be submitted or approved until a renewal is approved; existing
-- deals and withdrawals continue; a rejected renewal may be submitted again.
-- So a renewal never changes parties.kyc_status, which withdrawals depend on.

-- Expiry date of the most recently approved identity, or NULL if that approval
-- recorded none (submissions made before 233).
CREATE FUNCTION public.party_identity_expiry(p_party uuid)
RETURNS date LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT e.expiry_date FROM (
  SELECT a.id,a.current_revision FROM public.applications a
  WHERE a.party_id=p_party AND a.application_type IN ('identity_kyc','kyc_renewal') AND a.status='approved'
  ORDER BY a.approved_at DESC NULLS LAST,a.id DESC LIMIT 1
 ) latest
 LEFT JOIN public.application_versions v ON v.application_id=latest.id AND v.revision=latest.current_revision
 LEFT JOIN public.identity_document_expiries e ON e.application_version_id=v.id
$$;
REVOKE ALL ON FUNCTION public.party_identity_expiry(uuid) FROM PUBLIC;

CREATE FUNCTION public.kyc_submit_renewal(p_actor uuid,p_application uuid,p_version integer,p_dob date,p_nationality uuid,p_residence uuid,p_occupation text,p_source text,p_docs uuid[],p_ack boolean,p_snapshot bytea,p_key text,p_hash text,p_first text,p_last text,p_mobile text,p_address jsonb,p_legal uuid[],p_request text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE party public.parties%ROWTYPE; a public.applications%ROWTYPE; required_ids uuid[]; docid uuid; changed_count integer; wid uuid; sid uuid; vid uuid; subid uuid; aid uuid; rev integer; n integer; kinds integer;
BEGIN
 IF p_first IS NULL OR length(btrim(p_first)) NOT BETWEEN 1 AND 100 OR p_last IS NULL OR length(btrim(p_last)) NOT BETWEEN 1 AND 100 OR p_mobile IS NULL OR p_mobile !~ '^[+][1-9][0-9]{7,14}$' OR jsonb_typeof(p_address) IS DISTINCT FROM 'object' OR coalesce(length(btrim(p_address->>'line1')),0) NOT BETWEEN 1 AND 250 OR coalesce(length(btrim(p_address->>'city')),0) NOT BETWEEN 1 AND 100 OR length(p_address->>'line2')>250 OR length(p_address->>'region')>100 OR length(p_address->>'postalCode')>20 OR p_legal IS NULL OR cardinality(p_legal)<>2 OR length(btrim(coalesce(p_request,''))) NOT BETWEEN 1 AND 200 THEN RAISE EXCEPTION 'invalid_profile' USING ERRCODE='22023'; END IF;
 IF p_version IS NULL OR p_version<1 OR p_dob IS NULL OR p_nationality IS NULL OR p_residence IS NULL OR p_occupation IS NULL OR length(btrim(p_occupation)) NOT BETWEEN 1 AND 200 OR p_source IS NULL OR length(btrim(p_source)) NOT BETWEEN 1 AND 200 OR p_ack IS DISTINCT FROM true OR p_docs IS NULL OR cardinality(p_docs)<>2 OR p_snapshot IS NULL OR octet_length(p_snapshot)<28 OR p_key IS NULL OR length(btrim(p_key))=0 OR p_hash IS NULL OR p_hash<>encode(sha256(p_snapshot),'hex') THEN RAISE EXCEPTION 'invalid submission' USING ERRCODE='22023'; END IF;
 SELECT p.* INTO party FROM public.parties p JOIN public.users u ON u.id=p.user_id WHERE u.id=p_actor AND u.status='active' AND u.account_type='customer' AND p.status='active' AND EXISTS (SELECT 1 FROM public.user_roles ur JOIN public.roles r ON r.id=ur.role_id AND r.is_active JOIN public.role_permissions rp ON rp.role_id=r.id JOIN public.permissions pm ON pm.id=rp.permission_id WHERE ur.user_id=u.id AND ur.revoked_at IS NULL AND pm.code='application.submit');
 IF NOT FOUND THEN RAISE EXCEPTION 'customer access denied' USING ERRCODE='42501'; END IF;
 PERFORM d.id FROM public.legal_documents d WHERE d.code IN ('terms_of_service','privacy_notice') AND d.locale='en' AND d.status='published' AND d.effective_from<=now() ORDER BY d.id FOR SHARE;
 SELECT array_agg(d.id ORDER BY d.id) INTO required_ids FROM public.legal_documents d WHERE d.code IN ('terms_of_service','privacy_notice') AND d.locale='en' AND d.status='published' AND d.effective_from<=now();
 IF coalesce(cardinality(required_ids),0)<>2 THEN RAISE EXCEPTION 'legal_documents_unavailable' USING ERRCODE='P0001'; END IF;
 IF NOT (required_ids @> p_legal AND p_legal @> required_ids) THEN RAISE EXCEPTION 'legal_version_changed' USING ERRCODE='40001'; END IF;
 SELECT * INTO a FROM public.applications WHERE id=p_application AND party_id=party.id FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF a.application_type<>'kyc_renewal' OR a.status NOT IN ('draft','returned') OR a.version<>p_version THEN RAISE EXCEPTION 'invalid_application_state' USING ERRCODE='40001'; END IF;
 SELECT * INTO STRICT party FROM public.parties WHERE id=party.id FOR UPDATE;
 -- Only an approved identity can be renewed, and it stays approved meanwhile.
 IF party.status<>'active' OR party.kyc_status<>'approved' THEN RAISE EXCEPTION 'invalid_party_state' USING ERRCODE='40001'; END IF;
 IF p_dob IS DISTINCT FROM party.date_of_birth THEN RAISE EXCEPTION 'identity_mismatch' USING ERRCODE='23514'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.countries WHERE id=p_nationality AND is_active) OR NOT EXISTS(SELECT 1 FROM public.countries WHERE id=p_residence AND is_active) OR EXISTS(SELECT 1 FROM public.country_restrictions WHERE country_id=p_residence AND restriction_type IN ('registration','all') AND effective_from<=now() AND (effective_to IS NULL OR effective_to>now()) AND revoked_at IS NULL) THEN RAISE EXCEPTION 'kyc_eligibility_failed' USING ERRCODE='23514'; END IF;
 PERFORM dv.id FROM public.document_versions dv JOIN public.documents d ON d.id=dv.document_id WHERE dv.id=ANY(p_docs) AND d.owner_party_id=party.id ORDER BY dv.id FOR SHARE OF dv,d;
 SELECT count(*),count(DISTINCT d.document_type) INTO n,kinds FROM public.document_versions dv JOIN public.documents d ON d.id=dv.document_id WHERE dv.id=ANY(p_docs) AND d.owner_party_id=party.id AND d.status='active' AND dv.scan_status='clean' AND d.document_type IN ('photo_id','proof_of_address');
 IF n<>2 OR kinds<>2 THEN RAISE EXCEPTION 'required_evidence_missing' USING ERRCODE='23514'; END IF;
 -- A renewal needs new files, not the ones an earlier approval was based on.
 IF EXISTS(SELECT 1 FROM public.document_links dl JOIN public.application_versions v ON v.id=dl.application_version_id JOIN public.applications x ON x.id=v.application_id WHERE dl.document_version_id=ANY(p_docs) AND x.status='approved') THEN RAISE EXCEPTION 'required_evidence_missing' USING ERRCODE='23514'; END IF;
 BEGIN SELECT w.id,s.id INTO STRICT wid,sid FROM public.approval_workflows w JOIN LATERAL(SELECT id FROM public.approval_workflow_steps WHERE workflow_id=w.id ORDER BY sequence_no LIMIT 1)s ON true WHERE w.code='kyc_renewal' AND w.subject_type='kyc_renewal' AND w.status='published'; EXCEPTION WHEN no_data_found OR too_many_rows THEN RAISE EXCEPTION 'kyc_workflow_unavailable' USING ERRCODE='P0001'; END;
 rev:=a.current_revision+1;
 INSERT INTO public.application_versions(application_id,revision,submitted_data_encrypted,encryption_key_id,submitted_by,content_hash) VALUES(a.id,rev,p_snapshot,p_key,p_actor,p_hash) RETURNING id INTO vid;
 INSERT INTO public.document_links(document_version_id,application_version_id,purpose,linked_by) SELECT dv.id,vid,d.document_type,p_actor FROM public.document_versions dv JOIN public.documents d ON d.id=dv.document_id WHERE dv.id=ANY(p_docs);
 UPDATE public.applications SET status='submitted',current_revision=rev,submitted_at=now(),rejected_at=NULL,decision_reason=NULL,version=version+1,updated_at=now() WHERE id=a.id;
 INSERT INTO public.approval_subjects(subject_type,application_version_id) VALUES('kyc_renewal',vid) RETURNING id INTO subid;
 INSERT INTO public.approval_requests(subject_id,subject_type,workflow_id,requested_by,current_step_id) VALUES(subid,'kyc_renewal',wid,p_actor,sid) RETURNING id INTO aid;
 FOREACH docid IN ARRAY required_ids LOOP
  INSERT INTO public.user_consents(user_id,legal_document_id,request_id) VALUES(p_actor,docid,p_request) ON CONFLICT(user_id,legal_document_id) DO NOTHING;
  GET DIAGNOSTICS changed_count=ROW_COUNT;
  IF changed_count=1 THEN INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,request_id) VALUES(p_actor,'user','legal.accept','legal_document',docid,p_request); END IF;
 END LOOP;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,request_id,details) VALUES(p_actor,'user','kyc.renewal_submit','application',a.id,p_request,jsonb_build_object('from',a.status,'to','submitted','revision',rev));
 INSERT INTO public.outbox_events(event_type,aggregate_type,aggregate_id,dedupe_key) VALUES('kyc.submitted','application',a.id,'kyc:'||vid||':submitted');
 RETURN jsonb_build_object('applicationId',a.id,'revision',rev,'status','submitted','approvalRequestId',aid,'version',a.version+1);
END $$;
REVOKE ALL ON FUNCTION public.kyc_submit_renewal(uuid,uuid,integer,date,uuid,uuid,text,text,uuid[],boolean,bytea,text,text,text,text,text,jsonb,uuid[],text) FROM PUBLIC;

-- The existing submit endpoint serves renewals too (233, with the expiry date).
CREATE OR REPLACE FUNCTION public.kyc_submit_complete(p_actor uuid,p_application uuid,p_version integer,p_dob date,p_nationality uuid,p_residence uuid,p_occupation text,p_source text,p_docs uuid[],p_ack boolean,p_snapshot bytea,p_key text,p_hash text,p_first text,p_last text,p_mobile text,p_address jsonb,p_legal uuid[],p_request text,p_id_expiry date)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE result jsonb;
BEGIN
 IF p_id_expiry IS NULL THEN RAISE EXCEPTION 'invalid_submission' USING ERRCODE='22023'; END IF;
 IF EXISTS(SELECT 1 FROM public.applications x JOIN public.parties p ON p.id=x.party_id WHERE x.id=p_application AND p.user_id=p_actor AND x.application_type='kyc_renewal') THEN
  result:=public.kyc_submit_renewal(p_actor,p_application,p_version,p_dob,p_nationality,p_residence,p_occupation,p_source,p_docs,p_ack,p_snapshot,p_key,p_hash,p_first,p_last,p_mobile,p_address,p_legal,p_request);
 ELSE
  result:=public.kyc_submit_complete(p_actor,p_application,p_version,p_dob,p_nationality,p_residence,p_occupation,p_source,p_docs,p_ack,p_snapshot,p_key,p_hash,p_first,p_last,p_mobile,p_address,p_legal,p_request);
 END IF;
 IF p_id_expiry<current_date THEN RAISE EXCEPTION 'id_expired' USING ERRCODE='23514'; END IF;
 INSERT INTO public.identity_document_expiries(application_version_id,expiry_date)
 SELECT v.id,p_id_expiry FROM public.application_versions v WHERE v.application_id=p_application AND v.revision=(result->>'revision')::integer;
 RETURN result;
END $$;
CREATE OR REPLACE FUNCTION public.kyc_read_own_application(p_actor uuid,p_application uuid)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE a public.applications%ROWTYPE; r public.approval_requests%ROWTYPE;
BEGIN
 SELECT ap.* INTO a FROM public.applications ap JOIN public.parties p ON p.id=ap.party_id JOIN public.users u ON u.id=p.user_id WHERE ap.id=p_application AND u.id=p_actor AND u.status='active' AND u.account_type='customer' AND p.status='active' AND ap.application_type IN ('identity_kyc','kyc_renewal');
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.user_roles ur JOIN public.roles permission_role ON permission_role.id=ur.role_id AND permission_role.is_active
 JOIN public.role_permissions rp ON rp.role_id=permission_role.id JOIN public.permissions pm ON pm.id=rp.permission_id
 WHERE ur.user_id=p_actor AND ur.revoked_at IS NULL AND pm.code='application.submit') THEN
  RAISE EXCEPTION 'forbidden' USING ERRCODE='42501';
 END IF;
 SELECT ar.* INTO r FROM public.application_versions v JOIN public.approval_subjects s ON s.application_version_id=v.id JOIN public.approval_requests ar ON ar.subject_id=s.id WHERE v.application_id=a.id AND v.revision=a.current_revision;
 RETURN jsonb_build_object('id',a.id,'status',a.status,'version',a.version,'revision',a.current_revision,'decisionReason',a.decision_reason,'submittedAt',a.submitted_at,'approvalStatus',r.status);
END $$;

-- Review: the identity read, check and history commands also cover renewals.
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
 SELECT v.* INTO dv FROM public.document_links dl JOIN public.document_versions v ON v.id=dl.document_version_id JOIN public.documents d ON d.id=v.document_id WHERE dl.application_version_id=av.id AND v.id=p_document AND d.owner_party_id=p.id AND d.status='active' AND v.scan_status='clean' AND (p_subject<>'manager_registration' OR d.document_type='trading_profile') LIMIT 1 FOR SHARE OF d,v;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 INSERT INTO public.document_access_logs(document_version_id,actor_id,action,request_id) VALUES(dv.id,p_actor,'download',p_trace);
 RETURN jsonb_build_object('storage_key',dv.storage_key,'encryption_key_id',dv.encryption_key_id,'sha256',dv.sha256,'mime_type',dv.mime_type);
 END IF;
 result:=jsonb_build_object('application_id',a.id,'revision_id',av.id,'revision',av.revision,'version',ar.version,'display_name',p.display_name,'submitted_by',av.submitted_by,'requested_by',ar.requested_by,'submitted_data_encrypted',encode(av.submitted_data_encrypted,'hex'),'encryption_key_id',av.encryption_key_id,'content_hash',av.content_hash,'application_type',a.application_type,
  'previous_expiry_date',CASE WHEN a.application_type='kyc_renewal' THEN public.party_identity_expiry(p.id) END);
 IF p_mode='decision' THEN RETURN result; END IF;
 SELECT coalesce(jsonb_agg(jsonb_build_object('id',v.id,'document_type',d.document_type,'mime_type',v.mime_type)||CASE WHEN p_subject='identity_kyc' THEN jsonb_build_object('size_bytes',v.size_bytes::text) ELSE '{}'::jsonb END ORDER BY v.id),'[]'::jsonb) INTO docs FROM public.document_links dl JOIN public.document_versions v ON v.id=dl.document_version_id JOIN public.documents d ON d.id=v.document_id WHERE dl.application_version_id=av.id AND d.owner_party_id=p.id AND d.status='active' AND v.scan_status='clean';
 SELECT coalesce(jsonb_agg(jsonb_build_object('id',c.id,'notes',c.notes,'created_at',c.reviewed_at,'check_type',c.check_type,'result',c.result,'status',c.status,'reviewed_by',c.reviewed_by,'reviewed_at',c.reviewed_at,'expires_at',c.expires_at,'lookup_reference',CASE WHEN c.check_type='sanctions' AND c.provider_code IS NULL THEN c.external_reference END) ORDER BY c.reviewed_at,c.id),'[]'::jsonb) INTO checks FROM public.compliance_checks c WHERE c.application_version_id=av.id AND c.party_id=p.id;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES(p_actor,'user',CASE WHEN p_subject='identity_kyc' THEN 'kyc.review_view' ELSE 'manager.review_view' END,'application',a.id);
 RETURN result||jsonb_build_object('documents',docs,'checks',checks);
END $$;
CREATE OR REPLACE FUNCTION public.kyc_record_check(p_actor uuid,p_request uuid,p_version integer,p_type text,p_result text,p_notes text,p_lookup_reference text)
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
 SELECT * INTO r FROM public.approval_requests WHERE id=p_request AND subject_type IN ('identity_kyc','kyc_renewal') FOR UPDATE;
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
CREATE OR REPLACE FUNCTION public.staff_approval_history(p_actor uuid,p_request uuid,p_before uuid)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE r public.approval_requests%ROWTYPE; items jsonb; before_at timestamptz;
BEGIN
 SELECT * INTO r FROM public.approval_requests WHERE id=p_request AND subject_type IN ('identity_kyc','kyc_renewal','manager_registration','listing_review');
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF NOT public.common_can_review(p_actor,r.current_step_id) OR NOT EXISTS(SELECT 1 FROM public.users u JOIN public.user_roles ur ON ur.user_id=u.id AND ur.revoked_at IS NULL JOIN public.roles ro ON ro.id=ur.role_id AND ro.is_active JOIN public.role_permissions rp ON rp.role_id=ro.id JOIN public.permissions pm ON pm.id=rp.permission_id WHERE u.id=p_actor AND u.status='active' AND u.account_type='staff' AND pm.code=CASE WHEN r.subject_type='listing_review' THEN 'listing.review' ELSE 'application.review' END) OR (r.assigned_to IS DISTINCT FROM p_actor AND NOT (public.common_is_owner(p_actor) AND EXISTS(SELECT 1 FROM public.approval_workflow_steps WHERE id=r.current_step_id AND allow_owner_override))) THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 -- Resolve the cursor within this authorized request and retain database timestamp precision.
 IF p_before IS NOT NULL THEN
  SELECT a.created_at INTO before_at FROM public.approval_actions a WHERE a.request_id=r.id AND a.id=p_before;
  IF NOT FOUND THEN RAISE EXCEPTION 'invalid_history_cursor' USING ERRCODE='22023'; END IF;
 END IF;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.created_at DESC,q.id DESC),'[]'::jsonb) INTO items FROM (SELECT id,step_id,actor_id,action,assignee_id,reason,created_at FROM public.approval_actions WHERE request_id=r.id AND (p_before IS NULL OR (created_at,id)<(before_at,p_before)) ORDER BY created_at DESC,id DESC LIMIT 101) q;
 RETURN jsonb_build_object('items',CASE WHEN jsonb_array_length(items)>100 THEN items-100 ELSE items END,'hasMore',jsonb_array_length(items)>100,'nextCursor',CASE WHEN jsonb_array_length(items)>100 THEN items->99->>'id' END,'status',r.status,'version',r.version);
END $$;
CREATE OR REPLACE FUNCTION public.kyc_refuse_expired_id_approval() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 IF EXISTS(SELECT 1 FROM public.approval_requests r JOIN public.approval_subjects s ON s.id=r.subject_id JOIN public.identity_document_expiries e ON e.application_version_id=s.application_version_id WHERE r.id=NEW.request_id AND r.subject_type IN ('identity_kyc','kyc_renewal') AND e.expiry_date<current_date) THEN
  RAISE EXCEPTION 'id_expired' USING ERRCODE='23514';
 END IF;
 RETURN NEW;
END $$;

-- Submission notices for renewals are delivered like first-time ones (117).
CREATE OR REPLACE FUNCTION public.outbox_dispatch_local(p_id uuid,p_token uuid) RETURNS boolean
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE e public.outbox_events%ROWTYPE; recipient uuid; vid uuid; prefix text; suffix text; notification_key text; n public.notifications%ROWTYPE;
BEGIN
 SELECT * INTO e FROM public.outbox_events WHERE id=p_id AND status='processing' AND lease_token=p_token AND lease_until>clock_timestamp() FOR UPDATE;
 IF NOT FOUND THEN RETURN false; END IF;
 IF e.aggregate_type='application' AND e.event_type IN ('kyc.submitted','manager.submitted') THEN prefix:=split_part(e.event_type,'.',1);suffix:='submitted';
 ELSIF e.aggregate_type='listing' AND e.event_type IN ('listing.approved','listing.review_closed') THEN prefix:='listing';suffix:=split_part(e.event_type,'.',2);
 ELSE RETURN false; END IF;
 IF split_part(e.dedupe_key,':',1)<>prefix OR split_part(e.dedupe_key,':',3)<>suffix THEN RETURN false; END IF;
 BEGIN vid:=split_part(e.dedupe_key,':',2)::uuid; EXCEPTION WHEN invalid_text_representation THEN RETURN false; END;
 IF e.dedupe_key<>prefix||':'||vid::text||':'||suffix THEN RETURN false; END IF;
 IF e.aggregate_type='application' THEN
 SELECT p.user_id INTO recipient FROM public.application_versions v JOIN public.applications a ON a.id=v.application_id JOIN public.parties p ON p.id=a.party_id JOIN public.users u ON u.id=p.user_id
 WHERE v.id=vid AND a.id=e.aggregate_id AND u.status='active' AND ((prefix='kyc' AND a.application_type IN ('identity_kyc','kyc_renewal')) OR (prefix='manager' AND a.application_type='manager_registration'));
 ELSE
 SELECT p.user_id INTO recipient FROM public.listing_versions v JOIN public.listings l ON l.id=v.listing_id JOIN public.parties p ON p.id=l.manager_party_id JOIN public.users u ON u.id=p.user_id
 WHERE v.id=vid AND l.id=e.aggregate_id AND u.status='active';
 END IF;
 IF recipient IS NULL THEN RETURN false; END IF;
 notification_key:='outbox-local:'||e.id::text;
 INSERT INTO public.notifications(recipient_user_id,channel,template_code,payload,dedupe_key,status,delivered_at)
 VALUES(recipient,'in_app',e.event_type,jsonb_build_object('entityId',e.aggregate_id,'versionId',vid),notification_key,'delivered',clock_timestamp())
 ON CONFLICT(dedupe_key) DO NOTHING;
 SELECT * INTO n FROM public.notifications WHERE dedupe_key=notification_key;
 IF NOT FOUND OR n.recipient_user_id<>recipient OR n.channel<>'in_app' OR n.template_code<>e.event_type OR n.status<>'delivered' OR n.payload IS DISTINCT FROM jsonb_build_object('entityId',e.aggregate_id,'versionId',vid) THEN RAISE EXCEPTION 'notification identity conflict' USING ERRCODE='23514'; END IF;
 -- If lease expires, roll back notification insert rather than committing a partial effect.
 IF NOT public.outbox_finish(p_id,p_token,true,NULL) THEN RAISE EXCEPTION 'lease expired during dispatch' USING ERRCODE='40001'; END IF;
 RETURN true;
END $$;

-- A renewal decision never changes kyc_status: rejecting or returning one
-- leaves the approved identity, roles, deals and withdrawals as they were.
CREATE FUNCTION public.kyc_decide_renewal(p_actor uuid,p_request uuid,p_version integer,p_action text,p_reason text,p_birth date,p_nationality uuid,p_residence uuid,p_profile jsonb)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE r public.approval_requests%ROWTYPE; v public.application_versions%ROWTYPE; a public.applications%ROWTYPE; p public.parties%ROWTYPE; s public.approval_workflow_steps%ROWTYPE; n integer; address jsonb; mobile text;
BEGIN
 IF p_action IS NULL OR p_action NOT IN ('approve','reject','return') OR p_version IS NULL OR p_version<1 OR length(p_reason)>1000 OR (p_action<>'approve' AND length(btrim(coalesce(p_reason,'')))=0) THEN RAISE EXCEPTION 'invalid KYC decision' USING ERRCODE='22023'; END IF;
 SELECT * INTO r FROM public.approval_requests WHERE id=p_request AND subject_type='kyc_renewal' FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'KYC review not found' USING ERRCODE='P0002'; END IF;
 SELECT * INTO STRICT s FROM public.approval_workflow_steps WHERE id=r.current_step_id;
 SELECT av.* INTO STRICT v FROM public.approval_subjects sub JOIN public.application_versions av ON av.id=sub.application_version_id WHERE sub.id=r.subject_id;
 SELECT * INTO STRICT a FROM public.applications WHERE id=v.application_id FOR UPDATE;
 SELECT * INTO STRICT p FROM public.parties WHERE id=a.party_id FOR UPDATE;
 IF NOT public.common_can_review(p_actor,s.id) OR (r.assigned_to IS DISTINCT FROM p_actor AND NOT (public.common_is_owner(p_actor) AND s.allow_owner_override)) OR p_actor IN (r.requested_by,v.submitted_by) THEN RAISE EXCEPTION 'assigned independent reviewer required' USING ERRCODE='42501'; END IF;
 IF r.status<>'pending' OR r.version IS DISTINCT FROM p_version OR a.current_revision<>v.revision OR a.status NOT IN ('submitted','under_review') THEN RAISE EXCEPTION 'stale KYC review' USING ERRCODE='40001'; END IF;
 IF p_action='approve' THEN
  IF p_birth IS DISTINCT FROM p.date_of_birth THEN RAISE EXCEPTION 'identity_mismatch' USING ERRCODE='23514'; END IF;
  IF p.status<>'active' OR p.kyc_status<>'approved' OR NOT EXISTS(SELECT 1 FROM public.users WHERE id=p.user_id AND status='active')
   OR NOT EXISTS(SELECT 1 FROM public.countries WHERE id=p_nationality AND is_active) OR NOT EXISTS(SELECT 1 FROM public.countries WHERE id=p_residence AND is_active)
   OR EXISTS(SELECT 1 FROM public.country_restrictions cr WHERE cr.country_id=p_residence AND cr.restriction_type IN ('registration','all') AND cr.effective_from<=now() AND (cr.effective_to IS NULL OR cr.effective_to>now()) AND cr.revoked_at IS NULL)
   OR EXISTS(SELECT 1 FROM public.party_restrictions pr WHERE pr.party_id=p.id AND pr.restriction_type='account_suspension' AND pr.effective_from<=now() AND (pr.effective_to IS NULL OR pr.effective_to>now()) AND pr.released_at IS NULL)
   THEN RAISE EXCEPTION 'kyc_eligibility_failed' USING ERRCODE='23514'; END IF;
  SELECT count(*) INTO n FROM (SELECT DISTINCT ON (check_type) check_type,result,status,expires_at,provider_code,external_reference FROM public.compliance_checks WHERE application_version_id=v.id AND party_id=p.id AND check_type IN ('identity','address','sanctions') ORDER BY check_type,created_at DESC,id DESC) latest WHERE result='pass' AND status='completed' AND expires_at>clock_timestamp()
   AND (check_type<>'sanctions' OR (provider_code IS NULL AND external_reference ~ '[^[:space:]]'));
  IF n<>3 THEN RAISE EXCEPTION 'compliance_checks_required' USING ERRCODE='23514'; END IF;
  SELECT count(DISTINCT d.document_type) INTO n FROM public.document_links dl JOIN public.document_versions dv ON dv.id=dl.document_version_id JOIN public.documents d ON d.id=dv.document_id WHERE dl.application_version_id=v.id AND d.owner_party_id=p.id AND d.status='active' AND dv.scan_status='clean' AND d.document_type IN ('photo_id','proof_of_address');
  IF n<>2 THEN RAISE EXCEPTION 'required_evidence_missing' USING ERRCODE='23514'; END IF;
 END IF;
 INSERT INTO public.approval_actions(request_id,workflow_id,step_id,actor_id,action,reason) VALUES(r.id,r.workflow_id,r.current_step_id,p_actor,p_action,p_reason);
 SELECT * INTO STRICT r FROM public.approval_requests WHERE id=p_request;
 IF r.status='pending' THEN RETURN jsonb_build_object('status',r.status,'version',r.version,'investorActivated',false); END IF;
 IF r.status='approved' THEN
  address:=p_profile->'address'; mobile:=p_profile->>'mobile';
  IF coalesce(length(btrim(p_profile->>'firstName')),0)=0 OR coalesce(length(btrim(p_profile->>'lastName')),0)=0 OR coalesce(length(btrim(address->>'line1')),0)=0 OR coalesce(length(btrim(address->>'city')),0)=0 OR mobile IS NULL THEN RAISE EXCEPTION 'invalid_profile' USING ERRCODE='22023'; END IF;
  UPDATE public.applications SET status='approved',approved_at=clock_timestamp(),version=version+1,updated_at=now() WHERE id=a.id;
  UPDATE public.parties SET first_name=btrim(p_profile->>'firstName'),last_name=btrim(p_profile->>'lastName'),nationality_id=p_nationality,residence_country_id=p_residence,occupation=p_profile->>'occupation',source_of_funds=p_profile->>'sourceOfFunds',kyc_verified_at=now(),version=version+1,updated_at=now() WHERE id=p.id;
  UPDATE public.party_addresses SET is_active=false,is_primary=false,version=version+1,updated_at=now() WHERE party_id=p.id AND address_type='residential' AND is_primary AND is_active;
  INSERT INTO public.party_addresses(party_id,address_type,address_line_1,address_line_2,city,state_region,postal_code,country_id,is_primary) VALUES(p.id,'residential',btrim(address->>'line1'),nullif(btrim(address->>'line2'),''),btrim(address->>'city'),nullif(btrim(address->>'region'),''),nullif(btrim(address->>'postalCode'),''),p_residence,true);
  UPDATE public.party_contacts SET is_active=false,is_primary=false,version=version+1,updated_at=now() WHERE party_id=p.id AND contact_type='mobile' AND is_primary AND is_active AND value<>mobile;
  IF NOT EXISTS(SELECT 1 FROM public.party_contacts WHERE party_id=p.id AND contact_type='mobile' AND is_primary AND is_active AND value=mobile) THEN
   INSERT INTO public.party_contacts(party_id,contact_type,value,is_primary) VALUES(p.id,'mobile',mobile,true);
  END IF;
 ELSE
  UPDATE public.applications SET status=r.status,rejected_at=CASE WHEN r.status='rejected' THEN now() ELSE NULL END,decision_reason=btrim(p_reason),version=version+1,updated_at=now() WHERE id=a.id;
 END IF;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(p_actor,'user','kyc.'||r.status,'application',a.id,jsonb_build_object('from',a.status,'to',r.status,'revision',v.revision,'reason',p_reason,'approvalRequestId',r.id,'renewal',true));
 INSERT INTO public.outbox_events(event_type,aggregate_type,aggregate_id,dedupe_key) VALUES('kyc.'||r.status,'application',a.id,'kyc:'||v.id||':'||r.status);
 INSERT INTO public.notifications(recipient_user_id,channel,template_code,dedupe_key,status,delivered_at) VALUES(p.user_id,'in_app','kyc.'||r.status,'kyc:'||v.id||':notification','delivered',now());
 RETURN jsonb_build_object('status',r.status,'version',r.version,'investorActivated',false);
END $$;
REVOKE ALL ON FUNCTION public.kyc_decide_renewal(uuid,uuid,integer,text,text,date,uuid,uuid,jsonb) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.kyc_decide_renewal(uuid,uuid,integer,text,text,date,uuid,uuid,jsonb) TO shehnat_api_staff_review;

-- An expired broker identity blocks new listings, guarded at the two points every
-- path goes through: a review being requested and a review being approved.
CREATE FUNCTION public.broker_identity_guard() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE subject uuid;
BEGIN
 IF TG_TABLE_NAME='approval_requests' THEN subject:=NEW.subject_id;
 ELSE SELECT r.subject_id INTO subject FROM public.approval_requests r WHERE r.id=NEW.request_id AND r.subject_type='listing_review';
 END IF;
 IF EXISTS(SELECT 1 FROM public.approval_subjects s JOIN public.listing_versions v ON v.id=s.listing_version_id JOIN public.listings l ON l.id=v.listing_id
  WHERE s.id=subject AND public.party_identity_expiry(l.manager_party_id)<current_date) THEN
  RAISE EXCEPTION 'id_expired' USING ERRCODE='23514';
 END IF;
 RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION public.broker_identity_guard() FROM PUBLIC;
CREATE TRIGGER broker_identity_guard_request BEFORE INSERT ON approval_requests FOR EACH ROW WHEN (NEW.subject_type='listing_review') EXECUTE FUNCTION public.broker_identity_guard();
CREATE TRIGGER broker_identity_guard_approval BEFORE INSERT ON approval_actions FOR EACH ROW WHEN (NEW.action='approve') EXECUTE FUNCTION public.broker_identity_guard();

-- The broker profile (236) also shows when the approved identity expires.
ALTER FUNCTION public.owner_deal_broker_profile(uuid,uuid,text) RENAME TO owner_deal_broker_profile_base;
REVOKE EXECUTE ON FUNCTION public.owner_deal_broker_profile_base(uuid,uuid,text) FROM shehnat_api_staff_review;
CREATE FUNCTION public.owner_deal_broker_profile(p_actor uuid,p_party uuid,p_request text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE result jsonb; expiry date;
BEGIN
 result:=public.owner_deal_broker_profile_base(p_actor,p_party,p_request);
 expiry:=public.party_identity_expiry(p_party);
 RETURN jsonb_set(jsonb_set(result,'{party,idExpiryDate}',coalesce(to_jsonb(expiry),'null'::jsonb)),'{party,idExpired}',to_jsonb(coalesce(expiry<current_date,false)));
END $$;
REVOKE ALL ON FUNCTION public.owner_deal_broker_profile(uuid,uuid,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.owner_deal_broker_profile(uuid,uuid,text) TO shehnat_api_staff_review;
COMMIT;
