BEGIN;
DO $$
DECLARE reviewer uuid; denied boolean;
BEGIN
 INSERT INTO public.users(email,password_hash,account_type,status) VALUES(uuidv7()::text||'@example.invalid','!test','staff','active') RETURNING id INTO reviewer;
 INSERT INTO public.user_roles(user_id,role_id) SELECT reviewer,id FROM public.roles WHERE code='reviewer';
 denied:=false; BEGIN PERFORM public.staff_treasury_overview(reviewer); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'reviewer treasury leak'; END IF;
 denied:=false; BEGIN PERFORM public.staff_financial_overview(reviewer); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'reviewer finance leak'; END IF;
 denied:=false; BEGIN PERFORM public.own_broker_overview(reviewer); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'staff broker access'; END IF;
 IF has_function_privilege('shehnat_api_onboarding','public.staff_financial_overview(uuid)','EXECUTE') OR NOT has_function_privilege('shehnat_api_trade','public.own_broker_overview(uuid)','EXECUTE') THEN RAISE EXCEPTION 'incorrect ACL'; END IF;
END $$;
ROLLBACK;
