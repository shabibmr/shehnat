BEGIN;
DO $$
DECLARE denied boolean:=false; owner_id uuid; outsider uuid; k text; result jsonb;
BEGIN
 IF EXISTS(SELECT 1 FROM pg_proc p CROSS JOIN LATERAL aclexplode(coalesce(p.proacl,acldefault('f',p.proowner))) a WHERE p.oid='public.owner_configuration_catalogue(uuid,text,integer)'::regprocedure AND a.grantee=0 AND a.privilege_type='EXECUTE') THEN RAISE EXCEPTION 'PUBLIC catalogue privilege'; END IF;
 IF NOT has_function_privilege('shehnat_api_staff_review','public.owner_configuration_catalogue(uuid,text,integer)','EXECUTE') THEN RAISE EXCEPTION 'restricted catalogue grant missing'; END IF;
 BEGIN PERFORM public.owner_configuration_catalogue(NULL,'financial-rules',0); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'missing owner accepted'; END IF;
 INSERT INTO public.users(email,password_hash,account_type,status) VALUES('catalogue-owner@example.invalid','synthetic','staff','active') RETURNING id INTO owner_id;
 INSERT INTO public.user_roles(user_id,role_id) SELECT owner_id,id FROM public.roles WHERE code='owner';
 INSERT INTO public.users(email,password_hash,account_type,status) VALUES('catalogue-outsider@example.invalid','synthetic','staff','active') RETURNING id INTO outsider;
 denied:=false;
 BEGIN PERFORM public.owner_configuration_catalogue(outsider,'financial-rules',0); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'non-owner catalogue accepted'; END IF;
 FOREACH k IN ARRAY ARRAY['financial-rules','approval-workflows','step-templates'] LOOP
  result:=public.owner_configuration_catalogue(owner_id,k,0);
  IF jsonb_typeof(result->'items') IS DISTINCT FROM 'array' OR jsonb_typeof(result->'hasMore') IS DISTINCT FROM 'boolean' OR jsonb_array_length(result->'items')>100 THEN RAISE EXCEPTION 'invalid catalogue shape'; END IF;
 END LOOP;
 denied:=false;
 BEGIN PERFORM public.owner_configuration_catalogue(owner_id,'financial-rules',100001); EXCEPTION WHEN invalid_parameter_value THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'invalid catalogue offset accepted'; END IF;
END $$;
ROLLBACK;
