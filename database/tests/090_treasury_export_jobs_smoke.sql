BEGIN;
DO $$ DECLARE u uuid; denied boolean:=false;
BEGIN
 INSERT INTO public.users(email,password_hash,account_type,status) VALUES(uuidv7()::text||'@example.invalid','!test','staff','active') RETURNING id INTO u;
 INSERT INTO public.user_roles(user_id,role_id) SELECT u,id FROM public.roles WHERE code='reviewer';
 BEGIN PERFORM public.enqueue_treasury_export(u,uuidv7(),current_date-1,current_date,NULL); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'unauthorized export enqueue'; END IF;
 IF has_function_privilege('shehnat_api_trade','public.process_next_treasury_export()','EXECUTE') OR has_table_privilege('shehnat_api_trade','public.treasury_export_jobs','SELECT,INSERT,UPDATE,DELETE') OR NOT has_function_privilege('shehnat_api_trade','public.enqueue_treasury_export(uuid,uuid,date,date,text)','EXECUTE') THEN RAISE EXCEPTION 'export ACL mismatch'; END IF;
END $$;
ROLLBACK;
