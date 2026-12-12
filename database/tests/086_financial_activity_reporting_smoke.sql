BEGIN;
DO $$
DECLARE reviewer uuid; denied boolean;
BEGIN
 INSERT INTO public.users(email,password_hash,account_type,status) VALUES(uuidv7()::text||'@example.invalid','!test','staff','active') RETURNING id INTO reviewer;
 INSERT INTO public.user_roles(user_id,role_id) SELECT reviewer,id FROM public.roles WHERE code='reviewer';
 denied:=false;BEGIN PERFORM public.staff_financial_activity(reviewer,current_date-1,current_date);EXCEPTION WHEN insufficient_privilege THEN denied:=true;END;
 IF NOT denied THEN RAISE EXCEPTION 'unauthorized journal aggregate';END IF;
 denied:=false;BEGIN PERFORM public.staff_treasury_activity(reviewer,current_date-1,current_date,NULL,NULL,10);EXCEPTION WHEN insufficient_privilege THEN denied:=true;END;
 IF NOT denied THEN RAISE EXCEPTION 'unauthorized funding report';END IF;
 IF has_function_privilege('shehnat_api_onboarding','public.staff_financial_activity(uuid,date,date)','EXECUTE') OR NOT has_function_privilege('shehnat_api_trade','public.staff_treasury_activity(uuid,date,date,text,uuid,integer)','EXECUTE') THEN RAISE EXCEPTION 'incorrect reporting ACL'; END IF;
END $$;
ROLLBACK;
