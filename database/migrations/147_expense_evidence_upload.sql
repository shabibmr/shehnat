BEGIN;
-- Let an active manager upload the evidence that expense commands require.
CREATE OR REPLACE FUNCTION public.kyc_upload_evidence(p_actor uuid,p_type text,p_filename text,p_mime text,p_size bigint,p_hash text,p_storage text,p_key text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE pid uuid; did uuid; vid uuid;
BEGIN
 SELECT p.id INTO pid FROM public.parties p JOIN public.users u ON u.id=p.user_id WHERE u.id=p_actor AND u.status='active' AND u.account_type='customer' AND p.status='active' AND EXISTS (SELECT 1 FROM public.user_roles ur JOIN public.roles r ON r.id=ur.role_id AND r.is_active JOIN public.role_permissions rp ON rp.role_id=r.id JOIN public.permissions pm ON pm.id=rp.permission_id WHERE ur.user_id=u.id AND ur.revoked_at IS NULL AND pm.code='application.submit');
 IF NOT FOUND THEN RAISE EXCEPTION 'customer access denied' USING ERRCODE='42501'; END IF;
 IF p_type IS NULL OR p_type NOT IN ('photo_id','proof_of_address','trading_profile','listing_evidence','expense_evidence') OR p_mime IS NULL OR p_mime NOT IN ('application/pdf','image/jpeg','image/png') OR p_filename IS NULL OR length(p_filename) NOT BETWEEN 1 AND 200 OR p_size IS NULL OR p_size NOT BETWEEN 1 AND 5242880 OR p_hash IS NULL OR p_hash !~ '^[0-9a-f]{64}$' OR p_storage IS NULL OR length(btrim(p_storage))=0 OR p_key IS NULL OR length(btrim(p_key))=0 THEN RAISE EXCEPTION 'invalid evidence metadata' USING ERRCODE='22023'; END IF;
 IF p_type='expense_evidence' AND NOT EXISTS(SELECT 1 FROM public.party_roles WHERE party_id=pid AND role_code='manager' AND status='active') THEN RAISE EXCEPTION 'active manager required' USING ERRCODE='42501'; END IF;
 INSERT INTO public.documents(owner_party_id,document_type,created_by) VALUES(pid,p_type,p_actor) RETURNING id INTO did;
 INSERT INTO public.document_versions(document_id,revision,original_filename,mime_type,size_bytes,sha256,storage_key,encryption_key_id,scan_status,uploaded_by) VALUES(did,1,p_filename,p_mime,p_size,p_hash,p_storage,p_key,'clean',p_actor) RETURNING id INTO vid;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES(p_actor,'user','document.upload','document_version',vid);
 RETURN jsonb_build_object('documentId',did,'documentVersionId',vid,'scanStatus','clean');
END $$;
COMMIT;
