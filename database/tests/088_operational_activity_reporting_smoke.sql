BEGIN;
DO $$ DECLARE u uuid; denied boolean;
BEGIN
 INSERT INTO public.users(email,password_hash,account_type,status) VALUES(uuidv7()::text||'@example.invalid','!test','staff','active') RETURNING id INTO u;
 INSERT INTO public.user_roles(user_id,role_id) SELECT u,id FROM public.roles WHERE code='reviewer';
 denied:=false;BEGIN PERFORM public.staff_operations_activity(u,current_date-1,current_date,NULL);EXCEPTION WHEN insufficient_privilege THEN denied:=true;END;
 IF NOT denied THEN RAISE EXCEPTION 'unauthorized operations report'; END IF;
 denied:=false;BEGIN PERFORM public.staff_compliance_activity(u,current_date-1,current_date,NULL);EXCEPTION WHEN insufficient_privilege THEN denied:=true;END;
 IF NOT denied THEN RAISE EXCEPTION 'unauthorized compliance report'; END IF;
 denied:=false;BEGIN PERFORM public.staff_treasury_export(u,current_date-1,current_date,NULL);EXCEPTION WHEN insufficient_privilege THEN denied:=true;END;
 IF NOT denied THEN RAISE EXCEPTION 'unauthorized treasury export'; END IF;
 IF has_function_privilege('shehnat_api_onboarding','public.staff_treasury_export(uuid,date,date,text)','EXECUTE') THEN RAISE EXCEPTION 'incorrect ACL'; END IF;
END $$;
ROLLBACK;
