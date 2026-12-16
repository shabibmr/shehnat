BEGIN;
-- Read-only keyset recovery of the caller's own clean identity/address
-- evidence. Keep the original migration 058 function and response intact.
CREATE FUNCTION public.kyc_recover_own_evidence_page(p_actor uuid,p_cursor uuid,p_limit integer)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER
SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE pid uuid; result jsonb;
BEGIN
 SELECT p.id INTO pid FROM public.parties p JOIN public.users u ON u.id=p.user_id
 WHERE u.id=p_actor AND u.status='active' AND u.account_type='customer' AND p.status='active'
 AND EXISTS(SELECT 1 FROM public.user_roles ur JOIN public.roles r ON r.id=ur.role_id AND r.is_active
 JOIN public.role_permissions rp ON rp.role_id=r.id JOIN public.permissions pm ON pm.id=rp.permission_id
 WHERE ur.user_id=u.id AND ur.revoked_at IS NULL AND pm.code='application.submit');
 IF NOT FOUND THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 IF p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 100 THEN
  RAISE EXCEPTION 'invalid pagination' USING ERRCODE='22023';
 END IF;
 -- Only an eligible own version is a valid continuation. Missing, archived,
 -- non-clean and foreign cursors have the same error; no ownership disclosure.
 IF p_cursor IS NOT NULL AND NOT EXISTS(
  SELECT 1 FROM public.document_versions dv JOIN public.documents d ON d.id=dv.document_id
  WHERE dv.id=p_cursor AND d.owner_party_id=pid AND d.status='active'
  AND d.document_type IN ('photo_id','proof_of_address') AND dv.scan_status='clean'
  AND dv.mime_type IN ('application/pdf','image/jpeg','image/png')
 ) THEN RAISE EXCEPTION 'invalid pagination' USING ERRCODE='22023'; END IF;
 WITH candidates AS MATERIALIZED (
  SELECT dv.id,d.document_type,dv.original_filename FROM public.document_versions dv
  JOIN public.documents d ON d.id=dv.document_id
  WHERE d.owner_party_id=pid AND d.status='active'
   AND d.document_type IN ('photo_id','proof_of_address') AND dv.scan_status='clean'
   AND dv.mime_type IN ('application/pdf','image/jpeg','image/png')
   AND (p_cursor IS NULL OR dv.id<p_cursor)
  ORDER BY dv.id DESC LIMIT p_limit+1
 ), page AS MATERIALIZED (
  SELECT * FROM candidates ORDER BY id DESC LIMIT p_limit
 ), more AS (
  SELECT count(*)>p_limit AS has_more FROM candidates
 )
 SELECT jsonb_build_object(
  'items',coalesce((SELECT jsonb_agg(jsonb_build_object(
   'documentVersionId',id,'documentType',document_type,'filename',original_filename,'scanStatus','clean'
  ) ORDER BY id DESC) FROM page),'[]'::jsonb),
  'hasMore',has_more,
  'nextCursor',CASE WHEN has_more THEN (SELECT id FROM page ORDER BY id ASC LIMIT 1) ELSE NULL END
 ) INTO result FROM more;
 RETURN result;
END $$;
REVOKE ALL ON FUNCTION public.kyc_recover_own_evidence_page(uuid,uuid,integer) FROM PUBLIC;
-- Creation-time default ACLs can differ across installations. Remove any
-- non-owner default grant on this new function only, then grant the existing
-- internal onboarding capability. Do not alter global defaults or table ACLs.
DO $$
DECLARE grantee_name text;
BEGIN
 FOR grantee_name IN
  SELECT DISTINCT r.rolname FROM pg_proc p
  CROSS JOIN LATERAL aclexplode(coalesce(p.proacl,acldefault('f',p.proowner))) a
  JOIN pg_roles r ON r.oid=a.grantee
  WHERE p.oid='public.kyc_recover_own_evidence_page(uuid,uuid,integer)'::regprocedure
  AND a.grantee<>p.proowner
 LOOP
  EXECUTE format('REVOKE ALL ON FUNCTION public.kyc_recover_own_evidence_page(uuid,uuid,integer) FROM %I',grantee_name);
 END LOOP;
END $$;
GRANT EXECUTE ON FUNCTION public.kyc_recover_own_evidence_page(uuid,uuid,integer) TO shehnat_api_onboarding;
COMMIT;
