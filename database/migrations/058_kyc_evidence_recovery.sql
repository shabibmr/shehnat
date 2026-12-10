BEGIN;
CREATE FUNCTION public.kyc_recover_own_evidence(p_actor uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE pid uuid; result jsonb;
BEGIN
 SELECT p.id INTO pid FROM public.parties p JOIN public.users u ON u.id=p.user_id
 WHERE u.id=p_actor AND u.status='active' AND u.account_type='customer' AND p.status='active'
 AND EXISTS(SELECT 1 FROM public.user_roles ur JOIN public.roles r ON r.id=ur.role_id AND r.is_active JOIN public.role_permissions rp ON rp.role_id=r.id JOIN public.permissions pm ON pm.id=rp.permission_id WHERE ur.user_id=u.id AND ur.revoked_at IS NULL AND pm.code='application.submit');
 IF NOT FOUND THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 SELECT coalesce(jsonb_agg(jsonb_build_object('documentVersionId',v.id,'documentType',v.document_type,'filename',v.original_filename,'scanStatus','clean') ORDER BY v.id),'[]'::jsonb) INTO result
 FROM (SELECT dv.id,d.document_type,dv.original_filename FROM public.document_versions dv JOIN public.documents d ON d.id=dv.document_id WHERE d.owner_party_id=pid AND d.status='active' AND d.document_type IN ('photo_id','proof_of_address') AND dv.scan_status='clean' AND dv.mime_type IN ('application/pdf','image/jpeg','image/png') ORDER BY dv.id DESC LIMIT 100) v;
 RETURN jsonb_build_object('items',result);
END $$;
REVOKE ALL ON FUNCTION public.kyc_recover_own_evidence(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.kyc_recover_own_evidence(uuid) TO shehnat_api_onboarding;
COMMIT;
