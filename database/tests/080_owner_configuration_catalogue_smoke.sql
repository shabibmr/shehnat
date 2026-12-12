BEGIN;
DO $$
DECLARE denied boolean:=false;
BEGIN
 IF EXISTS(SELECT 1 FROM pg_proc p CROSS JOIN LATERAL aclexplode(coalesce(p.proacl,acldefault('f',p.proowner))) a WHERE p.oid='public.owner_configuration_catalogue(uuid,text,integer)'::regprocedure AND a.grantee=0 AND a.privilege_type='EXECUTE') THEN RAISE EXCEPTION 'PUBLIC catalogue privilege'; END IF;
 BEGIN PERFORM public.owner_configuration_catalogue(NULL,'financial-rules',0); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'missing owner accepted'; END IF;
END $$;
ROLLBACK;
