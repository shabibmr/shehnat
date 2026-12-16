BEGIN;
DO $$
DECLARE owner_id uuid; other_id uuid; result jsonb; denied boolean;
BEGIN
 INSERT INTO public.users(email,password_hash,account_type,status) VALUES(uuidv7()::text||'@example.invalid','!test','staff','active') RETURNING id INTO owner_id;
 INSERT INTO public.user_roles(user_id,role_id) SELECT owner_id,id FROM public.roles WHERE code='owner';
 INSERT INTO public.users(email,password_hash,account_type,status) VALUES(uuidv7()::text||'@example.invalid','!test','staff','active') RETURNING id INTO other_id;
 INSERT INTO public.user_roles(user_id,role_id) SELECT other_id,id FROM public.roles WHERE code='reviewer';
 result:=public.management_overview(owner_id);
 IF jsonb_typeof(result->'listingStatuses') IS DISTINCT FROM 'object' OR jsonb_typeof(result->'applicationStatuses') IS DISTINCT FROM 'object' OR jsonb_typeof(result->'liveShipmentSteps') IS DISTINCT FROM 'object' OR result->>'asOf' IS NULL THEN RAISE EXCEPTION 'invalid overview'; END IF;
 IF EXISTS(SELECT 1 FROM jsonb_each(result->'listingStatuses') x WHERE jsonb_typeof(x.value)<>'string' OR x.value#>>'{}' !~ '^[0-9]+$') THEN RAISE EXCEPTION 'invalid count'; END IF;
 denied:=false; BEGIN PERFORM public.management_overview(other_id); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'reviewer accessed owner overview'; END IF;
 UPDATE public.users SET status='suspended' WHERE id=owner_id;
 denied:=false; BEGIN PERFORM public.management_overview(owner_id); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'suspended owner accessed overview'; END IF;
 IF NOT has_function_privilege('shehnat_api_trade','public.management_overview(uuid)','EXECUTE') OR has_function_privilege('shehnat_api_onboarding','public.management_overview(uuid)','EXECUTE') THEN RAISE EXCEPTION 'incorrect overview ACL'; END IF;
END $$;
ROLLBACK;
