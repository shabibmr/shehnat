BEGIN;
-- ADW-062: KYC renewal when an investor's ID expires. Owner rules 2027-01-02:
--  1 remind 30 and 7 days before expiry; 2 after expiry block new investments
--  until the renewal is approved; 3 existing investments and returns continue;
--  4 withdrawals stay open; 5 a rejected renewal can be submitted again.
-- kyc_status therefore stays 'approved' throughout: withdrawals, bank accounts,
-- refunds and returns all depend on it.
-- ACTIVATION: reminders, submission and the investment block all start when the
-- seeded kyc_renewal workflow is published. Publish it only after the Investor
-- app with the renewal page is live: older apps cannot renew and do not know the
-- new notice. Nobody can be blocked while a renewal cannot be approved.

CREATE FUNCTION public.kyc_renewal_enabled() RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT EXISTS(SELECT 1 FROM public.approval_workflows WHERE code='kyc_renewal' AND subject_type='kyc_renewal' AND status='published');
$$;

CREATE FUNCTION public.kyc_read_own_renewal(p_actor uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE p public.parties%ROWTYPE; a public.applications%ROWTYPE; approved boolean;
BEGIN
 SELECT pt.* INTO p FROM public.parties pt JOIN public.users u ON u.id=pt.user_id WHERE u.id=p_actor AND u.status='active' AND u.account_type='customer' AND pt.status='active';
 IF NOT FOUND THEN RAISE EXCEPTION 'customer required' USING ERRCODE='42501'; END IF;
 -- An abandoned draft carries no submission and is not shown.
 SELECT * INTO a FROM public.applications WHERE party_id=p.id AND application_type='kyc_renewal' AND current_revision>0 ORDER BY submitted_at DESC,id DESC LIMIT 1;
 approved:=p.kyc_status='approved';
 RETURN jsonb_build_object('idExpiryDate',CASE WHEN approved THEN public.party_identity_expiry(p.id) END,
  'canSubmit',approved AND public.kyc_renewal_enabled() AND coalesce(a.status NOT IN ('submitted','under_review'),true),
  'status',a.status,'decisionReason',a.decision_reason,'submittedAt',a.submitted_at,
  -- Newest file of each kind that staff uploaded for this renewal, for the investor to confirm.
  'preparedDocuments',(SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q."documentType"),'[]'::jsonb) FROM (
    SELECT DISTINCT ON (d.document_type) v.id "documentVersionId",d.document_type "documentType",v.original_filename "filename"
    FROM public.documents d JOIN public.document_versions v ON v.document_id=d.id JOIN public.users s ON s.id=v.uploaded_by AND s.account_type='staff'
    WHERE approved AND d.owner_party_id=p.id AND d.status='active' AND v.scan_status='clean' AND d.document_type IN ('photo_id','proof_of_address') AND v.created_at>p.kyc_verified_at
    ORDER BY d.document_type,v.id DESC) q));
END $$;

-- The approved profile is not changed here or on approval: a renewal replaces
-- the ID and its proof only.
CREATE FUNCTION public.kyc_submit_renewal(p_actor uuid,p_docs uuid[],p_id_expiry date,p_snapshot bytea,p_key text,p_hash text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE p public.parties%ROWTYPE; a public.applications%ROWTYPE; wid uuid; sid uuid; vid uuid; subid uuid; aid uuid; rev integer; n integer; kinds integer;
BEGIN
 IF p_docs IS NULL OR cardinality(p_docs)<>2 OR p_id_expiry IS NULL OR p_snapshot IS NULL OR octet_length(p_snapshot)<28 OR p_key IS NULL OR length(btrim(p_key))=0 OR p_hash IS NULL OR p_hash<>encode(sha256(p_snapshot),'hex') THEN RAISE EXCEPTION 'invalid submission' USING ERRCODE='22023'; END IF;
 -- The party lock serializes two submissions of the same investor.
 SELECT pt.* INTO p FROM public.parties pt JOIN public.users u ON u.id=pt.user_id WHERE u.id=p_actor AND u.status='active' AND u.account_type='customer' AND pt.status='active' AND EXISTS(SELECT 1 FROM public.user_roles ur JOIN public.roles r ON r.id=ur.role_id AND r.is_active JOIN public.role_permissions rp ON rp.role_id=r.id JOIN public.permissions pm ON pm.id=rp.permission_id WHERE ur.user_id=u.id AND ur.revoked_at IS NULL AND pm.code='application.submit') FOR UPDATE OF pt;
 IF NOT FOUND THEN RAISE EXCEPTION 'customer access denied' USING ERRCODE='42501'; END IF;
 IF p.kyc_status<>'approved' OR EXISTS(SELECT 1 FROM public.applications WHERE party_id=p.id AND application_type='kyc_renewal' AND status IN ('submitted','under_review')) THEN RAISE EXCEPTION 'invalid_application_state' USING ERRCODE='40001'; END IF;
 BEGIN SELECT w.id,s.id INTO STRICT wid,sid FROM public.approval_workflows w JOIN LATERAL(SELECT id FROM public.approval_workflow_steps WHERE workflow_id=w.id ORDER BY sequence_no LIMIT 1)s ON true WHERE w.code='kyc_renewal' AND w.subject_type='kyc_renewal' AND w.status='published'; EXCEPTION WHEN no_data_found OR too_many_rows THEN RAISE EXCEPTION 'kyc_workflow_unavailable' USING ERRCODE='P0001'; END;
 IF p_id_expiry<current_date THEN RAISE EXCEPTION 'id_expired' USING ERRCODE='23514'; END IF;
 IF p_id_expiry<=public.party_identity_expiry(p.id) THEN RAISE EXCEPTION 'id_expiry_not_later' USING ERRCODE='23514'; END IF;
 PERFORM dv.id FROM public.document_versions dv JOIN public.documents d ON d.id=dv.document_id WHERE dv.id=ANY(p_docs) AND d.owner_party_id=p.id ORDER BY dv.id FOR SHARE OF dv,d;
 SELECT count(*),count(DISTINCT d.document_type) INTO n,kinds FROM public.document_versions dv JOIN public.documents d ON d.id=dv.document_id WHERE dv.id=ANY(p_docs) AND d.owner_party_id=p.id AND d.status='active' AND dv.scan_status='clean' AND d.document_type IN ('photo_id','proof_of_address');
 IF n<>2 OR kinds<>2 THEN RAISE EXCEPTION 'required_evidence_missing' USING ERRCODE='23514'; END IF;
 -- Continue an open draft first, then the returned or rejected renewal.
 SELECT * INTO a FROM public.applications WHERE party_id=p.id AND application_type='kyc_renewal' AND status IN ('draft','returned','rejected') ORDER BY (status='draft') DESC,submitted_at DESC NULLS LAST,id DESC LIMIT 1 FOR UPDATE;
 IF NOT FOUND THEN INSERT INTO public.applications(application_number,party_id,application_type,status) VALUES(left(uuidv7()::text,30),p.id,'kyc_renewal','draft') RETURNING * INTO a; END IF;
 rev:=a.current_revision+1;
 INSERT INTO public.application_versions(application_id,revision,submitted_data_encrypted,encryption_key_id,submitted_by,content_hash) VALUES(a.id,rev,p_snapshot,p_key,p_actor,p_hash) RETURNING id INTO vid;
 INSERT INTO public.identity_document_expiries(application_version_id,expiry_date) VALUES(vid,p_id_expiry);
 INSERT INTO public.document_links(document_version_id,application_version_id,purpose,linked_by) SELECT dv.id,vid,d.document_type,p_actor FROM public.document_versions dv JOIN public.documents d ON d.id=dv.document_id WHERE dv.id=ANY(p_docs);
 UPDATE public.applications SET status='submitted',current_revision=rev,submitted_at=now(),rejected_at=NULL,decision_reason=NULL,version=version+1,updated_at=now() WHERE id=a.id;
 INSERT INTO public.approval_subjects(subject_type,application_version_id) VALUES('kyc_renewal',vid) RETURNING id INTO subid;
 INSERT INTO public.approval_requests(subject_id,subject_type,workflow_id,requested_by,current_step_id) VALUES(subid,'kyc_renewal',wid,p_actor,sid) RETURNING id INTO aid;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(p_actor,'user','kyc.renewal_submit','application',a.id,jsonb_build_object('from',a.status,'to','submitted','revision',rev));
 INSERT INTO public.notifications(recipient_user_id,channel,template_code,dedupe_key,status,delivered_at) VALUES(p_actor,'in_app','kyc.submitted','kyc:'||vid||':submitted','delivered',now());
 RETURN jsonb_build_object('status','submitted','approvalRequestId',aid);
END $$;

-- One reminder in the 30-day window and one in the last 7 days, per ID date.
-- Safe to run at any interval.
CREATE FUNCTION public.kyc_send_renewal_reminders() RETURNS integer
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE n integer;
BEGIN
 IF NOT public.kyc_renewal_enabled() THEN RETURN 0; END IF;
 INSERT INTO public.notifications(recipient_user_id,channel,template_code,dedupe_key,status,delivered_at)
 SELECT p.user_id,'in_app','kyc.renewal_due','kyc-renewal:'||p.id||':'||e.expiry||':'||CASE WHEN e.expiry<=current_date+7 THEN '7' ELSE '30' END,'delivered',clock_timestamp()
 FROM public.parties p JOIN public.users u ON u.id=p.user_id AND u.status='active' CROSS JOIN LATERAL (SELECT public.party_identity_expiry(p.id) expiry) e
 WHERE p.status='active' AND p.kyc_status='approved' AND e.expiry BETWEEN current_date AND current_date+30
  AND NOT EXISTS(SELECT 1 FROM public.applications a WHERE a.party_id=p.id AND a.application_type='kyc_renewal' AND a.status IN ('submitted','under_review'))
 ON CONFLICT(dedupe_key) DO NOTHING;
 GET DIAGNOSTICS n=ROW_COUNT;
 RETURN n;
END $$;

-- Only new investor money is refused. An ID is valid through its expiry date; an
-- approval without a recorded date (before migration 233) is never blocked.
CREATE FUNCTION public.kyc_block_expired_id_investment() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 IF public.kyc_renewal_enabled() AND public.party_identity_expiry(NEW.party_id)<current_date THEN RAISE EXCEPTION 'id_expired' USING ERRCODE='23514'; END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER kyc_block_expired_id_investment BEFORE INSERT ON public.contributions FOR EACH ROW WHEN (NEW.source='investor') EXECUTE FUNCTION public.kyc_block_expired_id_investment();

REVOKE ALL ON FUNCTION public.kyc_renewal_enabled(),public.kyc_read_own_renewal(uuid),public.kyc_submit_renewal(uuid,uuid[],date,bytea,text,text),public.kyc_send_renewal_reminders(),public.kyc_block_expired_id_investment() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.kyc_read_own_renewal(uuid),public.kyc_submit_renewal(uuid,uuid[],date,bytea,text,text) TO shehnat_api_onboarding;
GRANT EXECUTE ON FUNCTION public.kyc_send_renewal_reminders() TO shehnat_outbox_worker;

-- The staff review commands below are their latest versions, changed only where
-- they must accept a renewal (226, 233, 227, 140) and the new notice (234).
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

CREATE OR REPLACE FUNCTION public.kyc_decide_identity(p_actor uuid,p_request uuid,p_version integer,p_action text,p_reason text,p_birth date,p_nationality uuid,p_residence uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE r public.approval_requests%ROWTYPE; v public.application_versions%ROWTYPE; a public.applications%ROWTYPE; p public.parties%ROWTYPE; s public.approval_workflow_steps%ROWTYPE; n integer; role_id_v uuid;
BEGIN
 IF p_action IS NULL OR p_action NOT IN ('approve','reject','return') OR p_version IS NULL OR p_version<1 OR length(p_reason)>1000 OR (p_action<>'approve' AND length(btrim(coalesce(p_reason,'')))=0) THEN RAISE EXCEPTION 'invalid KYC decision' USING ERRCODE='22023'; END IF;
 SELECT * INTO r FROM public.approval_requests WHERE id=p_request AND subject_type IN ('identity_kyc','kyc_renewal') FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'KYC review not found' USING ERRCODE='P0002'; END IF;
 SELECT * INTO STRICT s FROM public.approval_workflow_steps WHERE id=r.current_step_id;
 SELECT av.* INTO STRICT v FROM public.approval_subjects sub JOIN public.application_versions av ON av.id=sub.application_version_id WHERE sub.id=r.subject_id;
 SELECT * INTO STRICT a FROM public.applications WHERE id=v.application_id FOR UPDATE;
 SELECT * INTO STRICT p FROM public.parties WHERE id=a.party_id FOR UPDATE;
 IF NOT public.common_can_review(p_actor,s.id) OR (r.assigned_to IS DISTINCT FROM p_actor AND NOT (public.common_is_owner(p_actor) AND s.allow_owner_override)) OR p_actor IN (r.requested_by,v.submitted_by) THEN RAISE EXCEPTION 'assigned independent reviewer required' USING ERRCODE='42501'; END IF;
 IF r.status<>'pending' OR r.version IS DISTINCT FROM p_version OR a.current_revision<>v.revision OR a.status NOT IN ('submitted','under_review') THEN RAISE EXCEPTION 'stale KYC review' USING ERRCODE='40001'; END IF;
 IF p_action='approve' THEN
 IF NOT EXISTS(SELECT 1 FROM public.parties pt JOIN public.users u ON u.id=pt.user_id JOIN public.countries nc ON nc.id=pt.nationality_id JOIN public.countries rc ON rc.id=pt.residence_country_id WHERE pt.id=p.id AND pt.status='active' AND pt.kyc_status=CASE WHEN r.subject_type='kyc_renewal' THEN 'approved' ELSE 'pending' END AND u.status='active' AND pt.date_of_birth=p_birth AND pt.nationality_id=p_nationality AND pt.residence_country_id=p_residence AND pt.date_of_birth<=current_date-interval '18 years' AND nc.is_active AND rc.is_active AND NOT EXISTS(SELECT 1 FROM public.country_restrictions cr WHERE cr.country_id=rc.id AND cr.restriction_type IN ('registration','all') AND cr.effective_from<=now() AND (cr.effective_to IS NULL OR cr.effective_to>now()) AND cr.revoked_at IS NULL) AND NOT EXISTS(SELECT 1 FROM public.party_restrictions pr WHERE pr.party_id=pt.id AND pr.restriction_type IN ('account_suspension','investment_block') AND pr.effective_from<=now() AND (pr.effective_to IS NULL OR pr.effective_to>now()) AND pr.released_at IS NULL)) THEN RAISE EXCEPTION 'kyc_eligibility_failed' USING ERRCODE='23514'; END IF;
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
 -- A renewal leaves roles alone; they were decided with the first approval.
 IF r.subject_type='identity_kyc' THEN
 INSERT INTO public.party_roles(party_id,role_code,status,approved_by,approved_at) VALUES(p.id,'investor','active',p_actor,now()) ON CONFLICT(party_id,role_code) DO UPDATE SET status='active',approved_by=excluded.approved_by,approved_at=excluded.approved_at,version=party_roles.version+1,updated_at=now() WHERE party_roles.status IN ('pending','rejected') RETURNING id INTO role_id_v;
 IF role_id_v IS NULL THEN RAISE EXCEPTION 'investor_role_requires_review'; END IF;
 END IF;
 ELSE
 UPDATE public.applications SET status=r.status,rejected_at=CASE WHEN r.status='rejected' THEN now() ELSE NULL END,decision_reason=btrim(p_reason),version=version+1,updated_at=now() WHERE id=a.id;
 -- A refused renewal never removes the existing approval.
 IF r.subject_type='identity_kyc' THEN UPDATE public.parties SET kyc_status=r.status,version=version+1,updated_at=now() WHERE id=p.id; END IF;
 END IF;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(p_actor,'user','kyc.'||r.status,'application',a.id,jsonb_build_object('from',a.status,'to',r.status,'revision',v.revision,'reason',p_reason,'approvalRequestId',r.id));
 -- The registration worker only knows first applications; the notice below is already delivered.
 IF r.subject_type='identity_kyc' THEN INSERT INTO public.outbox_events(event_type,aggregate_type,aggregate_id,dedupe_key) VALUES('kyc.'||r.status,'application',a.id,'kyc:'||v.id||':'||r.status); END IF;
 INSERT INTO public.notifications(recipient_user_id,channel,template_code,dedupe_key,status,delivered_at) VALUES(p.user_id,'in_app','kyc.'||r.status,'kyc:'||v.id||':notification','delivered',now());
 RETURN jsonb_build_object('status',r.status,'version',r.version,'investorActivated',r.status='approved' AND r.subject_type='identity_kyc');
END $$;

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
 result:=jsonb_build_object('application_id',a.id,'revision_id',av.id,'revision',av.revision,'version',ar.version,'display_name',p.display_name,'submitted_by',av.submitted_by,'requested_by',ar.requested_by,'submitted_data_encrypted',encode(av.submitted_data_encrypted,'hex'),'encryption_key_id',av.encryption_key_id,'content_hash',av.content_hash);
 IF p_mode='decision' THEN RETURN result; END IF;
 SELECT coalesce(jsonb_agg(jsonb_build_object('id',v.id,'document_type',d.document_type,'mime_type',v.mime_type)||CASE WHEN p_subject='identity_kyc' THEN jsonb_build_object('size_bytes',v.size_bytes::text) ELSE '{}'::jsonb END ORDER BY v.id),'[]'::jsonb) INTO docs FROM public.document_links dl JOIN public.document_versions v ON v.id=dl.document_version_id JOIN public.documents d ON d.id=v.document_id WHERE dl.application_version_id=av.id AND d.owner_party_id=p.id AND d.status='active' AND v.scan_status='clean';
 SELECT coalesce(jsonb_agg(jsonb_build_object('id',c.id,'notes',c.notes,'created_at',c.reviewed_at,'check_type',c.check_type,'result',c.result,'status',c.status,'reviewed_by',c.reviewed_by,'reviewed_at',c.reviewed_at,'expires_at',c.expires_at,'lookup_reference',CASE WHEN c.check_type='sanctions' AND c.provider_code IS NULL THEN c.external_reference END) ORDER BY c.reviewed_at,c.id),'[]'::jsonb) INTO checks FROM public.compliance_checks c WHERE c.application_version_id=av.id AND c.party_id=p.id;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES(p_actor,'user',CASE WHEN p_subject='identity_kyc' THEN 'kyc.review_view' ELSE 'manager.review_view' END,'application',a.id);
 RETURN result||jsonb_build_object('documents',docs,'checks',checks);
END $$;

CREATE OR REPLACE FUNCTION public.kyc_refuse_expired_id_approval() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 IF EXISTS(SELECT 1 FROM public.approval_requests r JOIN public.approval_subjects s ON s.id=r.subject_id JOIN public.identity_document_expiries e ON e.application_version_id=s.application_version_id WHERE r.id=NEW.request_id AND r.subject_type IN ('identity_kyc','kyc_renewal') AND e.expiry_date<current_date) THEN
  RAISE EXCEPTION 'id_expired' USING ERRCODE='23514';
 END IF;
 RETURN NEW;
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

CREATE OR REPLACE FUNCTION public.staff_comment_context(p_actor uuid,p_request uuid) RETURNS uuid
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE r public.approval_requests%ROWTYPE; a public.applications%ROWTYPE; v public.application_versions%ROWTYPE; s public.approval_workflow_steps%ROWTYPE;
BEGIN
 IF p_actor IS NULL OR p_request IS NULL THEN RAISE EXCEPTION 'invalid comment scope' USING ERRCODE='22023'; END IF;
 PERFORM 1 FROM public.users u JOIN public.user_roles ur ON ur.user_id=u.id AND ur.revoked_at IS NULL JOIN public.roles ro ON ro.id=ur.role_id AND ro.is_active
 JOIN public.role_permissions rp ON rp.role_id=ro.id JOIN public.permissions pm ON pm.id=rp.permission_id
 WHERE u.id=p_actor AND u.status='active' AND u.account_type='staff' AND pm.code='application.review' FOR SHARE OF u,ur,ro,rp,pm;
 IF NOT FOUND THEN RAISE EXCEPTION 'assigned_reviewer_required' USING ERRCODE='42501'; END IF;
 SELECT * INTO r FROM public.approval_requests WHERE id=p_request AND subject_type IN ('identity_kyc','kyc_renewal','manager_registration') FOR SHARE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 SELECT * INTO STRICT s FROM public.approval_workflow_steps WHERE id=r.current_step_id FOR SHARE;
 IF r.status<>'pending' OR NOT public.common_can_review(p_actor,s.id) OR (r.assigned_to IS DISTINCT FROM p_actor AND NOT (public.common_is_owner(p_actor) AND s.allow_owner_override)) THEN RAISE EXCEPTION 'assigned_reviewer_required' USING ERRCODE='42501'; END IF;
 SELECT av.* INTO STRICT v FROM public.approval_subjects sub JOIN public.application_versions av ON av.id=sub.application_version_id WHERE sub.id=r.subject_id;
 SELECT * INTO STRICT a FROM public.applications WHERE id=v.application_id FOR SHARE;
 IF a.current_revision<>v.revision OR a.status NOT IN ('submitted','under_review') THEN RAISE EXCEPTION 'stale_revision' USING ERRCODE='40001'; END IF;
 RETURN a.id;
END $$;

CREATE OR REPLACE FUNCTION public.investor_inbox(p_actor uuid,p_before uuid,p_unread boolean)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE rows jsonb; unread_count bigint;
BEGIN
 IF NOT EXISTS(SELECT 1 FROM public.users u JOIN public.parties p ON p.user_id=u.id
 WHERE u.id=p_actor AND u.status='active' AND u.account_type='customer') THEN
 RAISE EXCEPTION 'customer required' USING ERRCODE='42501'; END IF;
 IF p_unread IS NULL THEN RAISE EXCEPTION 'invalid filter' USING ERRCODE='22023'; END IF;
 SELECT count(*) INTO unread_count FROM public.notifications
 WHERE recipient_user_id=p_actor AND channel='in_app' AND status='delivered' AND read_at IS NULL;
 SELECT coalesce(jsonb_agg(CASE WHEN q.record_id IS NULL THEN to_jsonb(q)-'record_id' ELSE to_jsonb(q) END ORDER BY q.id DESC),'[]'::jsonb) INTO rows
 FROM (SELECT n.id,n.created_at,n.delivered_at,n.read_at,
  public.notification_record_id(n.template_code,n.payload) AS record_id,
  CASE WHEN n.template_code IN (
   'kyc.submitted','kyc.approved','kyc.rejected','kyc.returned','kyc.renewal_due',
   'manager.submitted','manager.approved','manager.rejected','manager.returned','registration.reopened',
   'listing.approved','listing.review_closed','listing.funded','listing.withdrawn',
   'overrun.approve','overrun.reject','overrun.cancel','overrun.execute',
   'proceeds.approve','proceeds.reject','proceeds.cancel','proceeds.consumed',
   'shipment.activate','shipment.start','shipment.complete','shipment.verify',
   'shipment.amendment_applied','shipment.delay_reported','shipment.delay_resolved',
   'expense.proposed','expense.approved','expense.rejected','expense.closed',
   'withdrawal.pending','withdrawal.review','withdrawal.approved','withdrawal.rejected','withdrawal.paid','withdrawal.failed',
   'contribution.refunded','wallet.topup_credited','wallet.topup_reversed'
  ) THEN n.template_code ELSE 'account_notice' END AS notice
 FROM public.notifications n WHERE n.recipient_user_id=p_actor AND n.channel='in_app'
 AND n.status='delivered' AND (NOT p_unread OR n.read_at IS NULL)
 AND (p_before IS NULL OR n.id<p_before) ORDER BY n.id DESC LIMIT 51) q;
 RETURN jsonb_build_object('items',CASE WHEN jsonb_array_length(rows)>50 THEN rows-50 ELSE rows END,
 'nextCursor',CASE WHEN jsonb_array_length(rows)>50 THEN rows->49->>'id' ELSE NULL END,
 'unreadCount',unread_count::text);
END $$;
COMMIT;
