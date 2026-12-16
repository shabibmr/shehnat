BEGIN;
-- A02: expose the authoritative application identity of the caller's current
-- assigned registration review, so the staff comment route can bind the write
-- receipt to it inside the same transaction. Same checks and row locks as the
-- existing 140 context (assignment, pending status, current revision); no new
-- data is disclosed beyond the application UUID the comment receipt already returns.
CREATE FUNCTION public.staff_comment_application_id(p_actor uuid,p_request uuid) RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 RETURN public.staff_comment_context(p_actor,p_request);
END $$;
REVOKE ALL ON FUNCTION public.staff_comment_application_id(uuid,uuid) FROM PUBLIC;
DO $$
DECLARE grantee_name text;
BEGIN
 FOR grantee_name IN
  SELECT DISTINCT r.rolname FROM pg_proc p
  CROSS JOIN LATERAL aclexplode(coalesce(p.proacl,acldefault('f',p.proowner))) a
  JOIN pg_roles r ON r.oid=a.grantee
  WHERE p.oid='public.staff_comment_application_id(uuid,uuid)'::regprocedure AND a.grantee<>p.proowner
 LOOP
  EXECUTE format('REVOKE ALL ON FUNCTION public.staff_comment_application_id(uuid,uuid) FROM %I',grantee_name);
 END LOOP;
END $$;
GRANT EXECUTE ON FUNCTION public.staff_comment_application_id(uuid,uuid) TO shehnat_api_staff_review;
COMMIT;
