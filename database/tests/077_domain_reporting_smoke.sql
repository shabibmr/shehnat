BEGIN;
DO $$
DECLARE owner_id uuid; other_id uuid; denied boolean; result jsonb;
BEGIN
 INSERT INTO public.users(email,password_hash,account_type,status) VALUES(uuidv7()::text||'@example.invalid','!test','staff','active') RETURNING id INTO owner_id;
 INSERT INTO public.user_roles(user_id,role_id) SELECT owner_id,id FROM public.roles WHERE code='owner';
 INSERT INTO public.users(email,password_hash,account_type,status) VALUES(uuidv7()::text||'@example.invalid','!test','staff','active') RETURNING id INTO other_id;
 INSERT INTO public.user_roles(user_id,role_id) SELECT other_id,id FROM public.roles WHERE code='reviewer';
 result:=public.staff_operations_overview(owner_id);
 IF jsonb_typeof(result->'shipmentStages') IS DISTINCT FROM 'object' OR result->>'amendmentAware' IS DISTINCT FROM 'false' THEN RAISE EXCEPTION 'incorrect operations report'; END IF;
 result:=public.staff_compliance_overview(owner_id);
 IF jsonb_typeof(result->'kycStatuses') IS DISTINCT FROM 'object' OR result->>'activeRestrictions' IS NULL THEN RAISE EXCEPTION 'incorrect compliance report'; END IF;
 denied:=false; BEGIN PERFORM public.staff_compliance_overview(other_id); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'unauthorized global compliance aggregate'; END IF;
 denied:=false; BEGIN PERFORM public.staff_operations_overview(other_id); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'unauthorized operations aggregate'; END IF;
 UPDATE public.users SET status='suspended' WHERE id=owner_id;
 denied:=false; BEGIN PERFORM public.staff_operations_overview(owner_id); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'suspended owner accessed report'; END IF;
 IF has_function_privilege('shehnat_api_onboarding','public.staff_operations_overview(uuid)','EXECUTE') OR NOT has_function_privilege('shehnat_api_trade','public.staff_compliance_overview(uuid)','EXECUTE') THEN RAISE EXCEPTION 'incorrect report grants'; END IF;
END $$;
ROLLBACK;
