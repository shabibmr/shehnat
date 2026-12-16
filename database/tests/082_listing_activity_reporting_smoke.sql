BEGIN;
DO $$
DECLARE uid uuid; denied boolean; r jsonb;
BEGIN
 INSERT INTO public.users(email,password_hash,account_type,status) VALUES(uuidv7()::text||'@example.invalid','!test','staff','active') RETURNING id INTO uid;
 INSERT INTO public.user_roles(user_id,role_id) SELECT uid,id FROM public.roles WHERE code='owner';
 r:=public.listing_activity_report(uid,false,current_date-1,current_date+1,NULL,NULL,1);
 IF jsonb_typeof(r->'items') IS DISTINCT FROM 'array' OR jsonb_array_length(r->'items')>1 OR r->>'statusBasis' IS DISTINCT FROM 'current' THEN RAISE EXCEPTION 'invalid page'; END IF;
 denied:=false; BEGIN PERFORM public.listing_activity_report(uid,true,current_date-1,current_date+1,NULL,NULL,1); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'staff accessed own broker report'; END IF;
 denied:=false; BEGIN PERFORM public.listing_activity_report(uid,false,current_date-400,current_date,NULL,NULL,1); EXCEPTION WHEN invalid_parameter_value THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'unbounded window accepted'; END IF;
 IF has_function_privilege('shehnat_api_onboarding','public.listing_activity_report(uuid,boolean,date,date,text,uuid,integer)','EXECUTE') OR NOT has_function_privilege('shehnat_api_trade','public.listing_activity_report(uuid,boolean,date,date,text,uuid,integer)','EXECUTE') THEN RAISE EXCEPTION 'incorrect ACL'; END IF;
END $$;
ROLLBACK;
