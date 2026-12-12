BEGIN;
DO $$
DECLARE u uuid; denied boolean:=false;
BEGIN
 INSERT INTO public.users(email,password_hash,account_type,status) VALUES(uuidv7()::text||'@example.invalid','!test','staff','active') RETURNING id INTO u;
 INSERT INTO public.user_roles(user_id,role_id) SELECT u,id FROM public.roles WHERE code='reviewer';
 BEGIN PERFORM public.staff_settlement_diagnostics(u,uuidv7(),NULL,10); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'unauthorized diagnostic access'; END IF;
 IF has_function_privilege('shehnat_api_trade','public.review_settlement_diagnostic(uuid,uuid,text,text,text)','EXECUTE') OR has_function_privilege('shehnat_api_trade','public.capture_settlement_diagnostic(uuid,uuid,integer)','EXECUTE') OR NOT has_function_privilege('shehnat_api_trade','public.staff_settlement_diagnostics(uuid,uuid,integer,integer)','EXECUTE') THEN RAISE EXCEPTION 'unsafe diagnostic ACL'; END IF;
END $$;
ROLLBACK;
