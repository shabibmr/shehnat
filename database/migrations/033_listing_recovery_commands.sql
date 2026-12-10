BEGIN;
SET LOCAL search_path=public,pg_catalog;
CREATE FUNCTION trade_recover_listing_review(p_actor uuid,p_listing uuid,p_version integer)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE pid uuid; l public.listings%ROWTYPE; vid uuid; wid uuid; sid uuid; subid uuid; r public.approval_requests%ROWTYPE;
BEGIN
 SELECT p.id INTO pid FROM public.parties p JOIN public.users u ON u.id=p.user_id JOIN public.manager_profiles m ON m.party_id=p.id JOIN public.party_roles pr ON pr.party_id=p.id AND pr.role_code='manager' AND pr.status='active'
 WHERE u.id=p_actor AND u.account_type='customer' AND u.status='active' AND p.status='active' AND p.kyc_status='approved'
 AND EXISTS(SELECT 1 FROM public.user_roles ur JOIN public.roles ro ON ro.id=ur.role_id AND ro.is_active JOIN public.role_permissions rp ON rp.role_id=ro.id JOIN public.permissions pm ON pm.id=rp.permission_id WHERE ur.user_id=u.id AND ur.revoked_at IS NULL AND pm.code='listing.create')
 AND NOT EXISTS(SELECT 1 FROM public.party_restrictions x WHERE x.party_id=p.id AND x.restriction_type IN ('listing_block','account_suspension') AND x.effective_from<=now() AND (x.effective_to IS NULL OR x.effective_to>now()) AND x.released_at IS NULL)
 FOR UPDATE OF p;
 IF NOT FOUND THEN RAISE EXCEPTION 'manager_required' USING ERRCODE='42501'; END IF;

 IF p_version IS NULL OR p_version<1 THEN RAISE EXCEPTION 'invalid_version' USING ERRCODE='22023'; END IF;
 SELECT * INTO l FROM public.listings WHERE id=p_listing AND manager_party_id=pid FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF l.status<>'in_review' OR l.version<>p_version THEN RAISE EXCEPTION 'stale_listing' USING ERRCODE='40001'; END IF;
 SELECT id INTO STRICT vid FROM public.listing_versions WHERE listing_id=l.id AND revision=l.current_revision;
 SELECT ar.* INTO r FROM public.approval_subjects s JOIN public.approval_requests ar ON ar.subject_id=s.id WHERE s.listing_version_id=vid AND s.subject_type='listing_review';
 IF FOUND THEN RETURN jsonb_build_object('id',r.id,'status',r.status,'version',r.version); END IF;
 BEGIN
 SELECT w.id,s.id INTO STRICT wid,sid FROM public.approval_workflows w JOIN LATERAL(SELECT id FROM public.approval_workflow_steps WHERE workflow_id=w.id ORDER BY sequence_no LIMIT 1)s ON true WHERE w.code='listing_review' AND w.subject_type='listing_review' AND w.status='published' FOR SHARE OF w;
 EXCEPTION WHEN no_data_found OR too_many_rows THEN RAISE EXCEPTION 'listing_workflow_unavailable' USING ERRCODE='P0001'; END;
 SELECT id INTO subid FROM public.approval_subjects WHERE listing_version_id=vid AND subject_type='listing_review';
 IF NOT FOUND THEN INSERT INTO public.approval_subjects(subject_type,listing_version_id) VALUES('listing_review',vid) RETURNING id INTO subid; END IF;
 INSERT INTO public.approval_requests(subject_id,subject_type,workflow_id,requested_by,current_step_id) VALUES(subid,'listing_review',wid,p_actor,sid) RETURNING * INTO r;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES(p_actor,'user','listing.review_recovered','listing',l.id);
 RETURN jsonb_build_object('id',r.id,'status',r.status,'version',r.version);
END $$;
REVOKE ALL ON FUNCTION trade_recover_listing_review(uuid,uuid,integer) FROM PUBLIC;
CREATE FUNCTION trade_reopen_listing(p_actor uuid,p_listing uuid,p_version integer)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE pid uuid; l public.listings%ROWTYPE;
BEGIN
 SELECT p.id INTO pid FROM public.parties p JOIN public.users u ON u.id=p.user_id JOIN public.manager_profiles m ON m.party_id=p.id JOIN public.party_roles pr ON pr.party_id=p.id AND pr.role_code='manager' AND pr.status='active'
 WHERE u.id=p_actor AND u.account_type='customer' AND u.status='active' AND p.status='active' AND p.kyc_status='approved'
 AND EXISTS(SELECT 1 FROM public.user_roles ur JOIN public.roles ro ON ro.id=ur.role_id AND ro.is_active JOIN public.role_permissions rp ON rp.role_id=ro.id JOIN public.permissions pm ON pm.id=rp.permission_id WHERE ur.user_id=u.id AND ur.revoked_at IS NULL AND pm.code='listing.create')
 AND NOT EXISTS(SELECT 1 FROM public.party_restrictions x WHERE x.party_id=p.id AND x.restriction_type IN ('listing_block','account_suspension') AND x.effective_from<=now() AND (x.effective_to IS NULL OR x.effective_to>now()) AND x.released_at IS NULL)
 FOR UPDATE OF p;
 IF NOT FOUND THEN RAISE EXCEPTION 'manager_required' USING ERRCODE='42501'; END IF;

 IF p_version IS NULL OR p_version<1 THEN RAISE EXCEPTION 'invalid_version' USING ERRCODE='22023'; END IF;
 UPDATE public.listings SET status='draft',version=version+1 WHERE id=p_listing AND manager_party_id=pid AND status='rejected' AND version=p_version RETURNING * INTO l;
 IF NOT FOUND THEN RAISE EXCEPTION 'reopen_rejected' USING ERRCODE='40001'; END IF;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES(p_actor,'user','listing.reopen','listing',l.id);
 RETURN jsonb_build_object('id',l.id,'version',l.version,'status',l.status);
END $$;
REVOKE ALL ON FUNCTION trade_reopen_listing(uuid,uuid,integer) FROM PUBLIC;
COMMIT;
