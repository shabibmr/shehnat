BEGIN;
DO $$
DECLARE owner_id uuid; reviewer_id uuid; x jsonb; denied boolean;
BEGIN
 INSERT INTO public.users(email,password_hash,account_type,status) VALUES(uuidv7()::text||'@example.invalid','!test','staff','active') RETURNING id INTO owner_id;
 INSERT INTO public.user_roles(user_id,role_id) SELECT owner_id,id FROM public.roles WHERE code='owner';
 INSERT INTO public.users(email,password_hash,account_type,status) VALUES(uuidv7()::text||'@example.invalid','!test','staff','active') RETURNING id INTO reviewer_id;
 INSERT INTO public.user_roles(user_id,role_id) SELECT reviewer_id,id FROM public.roles WHERE code='reviewer';
 IF (SELECT limit_cents FROM public.manager_exposure_default()) IS NOT NULL THEN RAISE EXCEPTION 'unsafe default'; END IF;
 x:=public.owner_set_manager_exposure(owner_id,1,50000000,'synthetic CI');
 IF x->>'version'<>'2' OR x->>'defaultExposureLimitCents'<>'50000000' THEN RAISE EXCEPTION 'setting mismatch'; END IF;
 denied:=false;
 BEGIN PERFORM public.owner_set_manager_exposure(reviewer_id,2,60000000,'invalid'); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'reviewer changed default'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.audit_logs WHERE actor_id=owner_id AND action='manager.default_exposure.update') THEN RAISE EXCEPTION 'missing audit'; END IF;
 IF has_function_privilege('shehnat_api_onboarding','public.owner_set_manager_exposure(uuid,integer,bigint,text)','EXECUTE') THEN RAISE EXCEPTION 'customer grant'; END IF;
END $$;
ROLLBACK;
