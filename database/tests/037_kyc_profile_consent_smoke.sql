BEGIN;
DO $$
DECLARE x jsonb; uid uuid; pid uuid; denied boolean;
BEGIN
 x:=public.iam_register_customer('https://kyc-smoke.invalid/',uuidv7()::text,uuidv7()::text||'@example.invalid','Test','Test');
 uid:=(x->>'userId')::uuid;pid:=(x->>'partyId')::uuid;
 x:=public.kyc_legal_requirements(uid);
 IF x->>'ready'<>'false' THEN RAISE EXCEPTION 'unpublished policy ready'; END IF;
 x:=public.kyc_read_own_profile(uid);
 IF x->>'firstName'<>'Test' THEN RAISE EXCEPTION 'own profile failed'; END IF;
 denied:=false;
 BEGIN PERFORM public.kyc_read_own_application(uid,uuidv7()); EXCEPTION WHEN no_data_found THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'unknown application exposed'; END IF;
 IF has_function_privilege('shehnat_api_onboarding','public.kyc_submit_identity(uuid,uuid,integer,date,uuid,uuid,text,text,uuid[],boolean,bytea,text,text)','EXECUTE') OR has_function_privilege('shehnat_api_onboarding','public.kyc_submit_complete(uuid,uuid,integer,date,uuid,uuid,text,text,uuid[],boolean,bytea,text,text,text,text,text,jsonb,uuid[],text)','EXECUTE') OR NOT has_function_privilege('shehnat_api_onboarding','public.kyc_submit_complete(uuid,uuid,integer,date,uuid,uuid,text,text,uuid[],boolean,bytea,text,text,text,text,text,jsonb,uuid[],text,date)','EXECUTE') THEN RAISE EXCEPTION 'unexpected KYC grants'; END IF;
END $$;
ROLLBACK;
