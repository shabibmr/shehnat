BEGIN;
SET LOCAL search_path=public,pg_catalog;
-- Trusted backend binds actor and encrypts the same validated profile.
CREATE FUNCTION manager_submit_registration(p_actor uuid,p_application uuid,p_version integer,p_country uuid,p_document uuid,p_ack boolean,p_snapshot bytea,p_key text,p_hash text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE pid uuid; a public.applications%ROWTYPE; pt public.parties%ROWTYPE; wid uuid; sid uuid; vid uuid; subid uuid; aid uuid; rev integer;
BEGIN
 SELECT p.id INTO pid FROM public.parties p JOIN public.users u ON u.id=p.user_id WHERE u.id=p_actor AND u.status='active' AND u.account_type='customer' AND p.status='active' AND EXISTS (SELECT 1 FROM public.user_roles ur JOIN public.roles r ON r.id=ur.role_id AND r.is_active JOIN public.role_permissions rp ON rp.role_id=r.id JOIN public.permissions pm ON pm.id=rp.permission_id WHERE ur.user_id=u.id AND ur.revoked_at IS NULL AND pm.code='application.submit');
 IF NOT FOUND THEN RAISE EXCEPTION 'customer access denied' USING ERRCODE='42501'; END IF;
 IF p_version IS NULL OR p_version<1 OR p_country IS NULL OR p_document IS NULL OR p_ack IS DISTINCT FROM true OR p_snapshot IS NULL OR octet_length(p_snapshot) NOT BETWEEN 28 AND 65536 OR p_key IS NULL OR length(btrim(p_key))=0 OR p_hash IS NULL OR p_hash<>encode(sha256(p_snapshot),'hex') THEN RAISE EXCEPTION 'invalid submission' USING ERRCODE='22023'; END IF;
 SELECT * INTO a FROM public.applications WHERE id=p_application AND party_id=pid FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF a.application_type<>'manager_registration' OR a.status NOT IN ('draft','rejected') OR a.version<>p_version THEN RAISE EXCEPTION 'invalid_application_state' USING ERRCODE='40001'; END IF;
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
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES(p_actor,'user','manager.submit','application',a.id);
 INSERT INTO public.outbox_events(event_type,aggregate_type,aggregate_id,dedupe_key) VALUES('manager.submitted','application',a.id,'manager:'||vid||':submitted');
 RETURN jsonb_build_object('applicationId',a.id,'revision',rev,'approvalRequestId',aid,'status','submitted','version',a.version+1);
END $$;
REVOKE ALL ON FUNCTION manager_submit_registration(uuid,uuid,integer,uuid,uuid,boolean,bytea,text,text) FROM PUBLIC;
COMMIT;
