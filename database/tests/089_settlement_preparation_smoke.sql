BEGIN;
DO $$ DECLARE uid uuid; denied boolean:=false;
BEGIN
 INSERT INTO public.users(email,password_hash,account_type,status) VALUES(uuidv7()::text||'@example.invalid','!test','staff','active') RETURNING id INTO uid;
 INSERT INTO public.user_roles(user_id,role_id) SELECT uid,id FROM public.roles WHERE code='reviewer';
 BEGIN PERFORM public.staff_settlement_preparation_check(uid,uuidv7()); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'unauthorized preparation check'; END IF;
 IF has_function_privilege('shehnat_api_trade','public.staff_settlement_preparation_check(uuid,uuid)','EXECUTE') THEN RAISE EXCEPTION 'preparation capability exposed'; END IF;
END $$;
ROLLBACK;
