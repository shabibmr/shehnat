BEGIN;
SET LOCAL search_path=public,pg_catalog;
DO $$
DECLARE own uuid; rev uuid; fin uuid; cust uuid; other uuid; p uuid; p2 uuid; country uuid; app uuid; ver uuid; x jsonb; n integer; denied boolean;
BEGIN
 SELECT id INTO country FROM countries WHERE iso2='IN';
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','test','staff','active') RETURNING id INTO own;
 INSERT INTO user_roles(user_id,role_id) SELECT own,id FROM roles WHERE code='owner';
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','test','staff','active') RETURNING id INTO rev;
 INSERT INTO user_roles(user_id,role_id) SELECT rev,id FROM roles WHERE code='reviewer';
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','test','staff','active') RETURNING id INTO fin;
 INSERT INTO user_roles(user_id,role_id) SELECT fin,id FROM roles WHERE code='finance';
 INSERT INTO users(email,password_hash,account_type,status) VALUES('findme_236@example.invalid','test','customer','active') RETURNING id INTO cust;
 INSERT INTO parties(user_id,party_number,first_name,display_name,date_of_birth,nationality_id,residence_country_id,status,kyc_status,kyc_verified_at)
 VALUES(cust,'SMOKE-236-A','Legal','Shown 100%_name','1990-01-01',country,country,'active','approved',now()) RETURNING id INTO p;
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','test','customer','active') RETURNING id INTO other;
 INSERT INTO parties(user_id,party_number,first_name,display_name,status,kyc_status) VALUES(other,'SMOKE-236-B','Sparse','Sparse','active','not_submitted') RETURNING id INTO p2;
 INSERT INTO applications(application_number,party_id,application_type,status,current_revision,submitted_at,approved_at) VALUES('SMOKE-236',p,'identity_kyc','approved',1,now(),now()) RETURNING id INTO app;
 INSERT INTO application_versions(application_id,revision,submitted_data_encrypted,encryption_key_id,content_hash,submitted_by) VALUES(app,1,'\x00','test',repeat('a',64),cust) RETURNING id INTO ver;
 INSERT INTO identity_document_expiries(application_version_id,expiry_date) VALUES(ver,current_date+30);

 -- Search by number, literal wildcard characters, and email.
 FOREACH x IN ARRAY ARRAY['"smoke-236-a"','"100%_"','"FINDME_236"']::jsonb[] LOOP
  IF public.staff_investor_directory(rev,x#>>'{}',NULL,NULL,NULL,NULL,100)->'items'->0->>'partyId' IS DISTINCT FROM p::text THEN RAISE EXCEPTION 'search % failed',x; END IF;
 END LOOP;
 IF jsonb_array_length(public.staff_investor_directory(rev,'smoke-236',NULL,'approved',NULL,NULL,100)->'items')<>1 THEN RAISE EXCEPTION 'kyc filter'; END IF;
 IF jsonb_array_length(public.staff_investor_directory(rev,'smoke-236','suspended',NULL,NULL,NULL,100)->'items')<>0 THEN RAISE EXCEPTION 'status filter'; END IF;
 -- Day 30 is expiring; a missing date is neither expiring nor expired.
 IF jsonb_array_length(public.staff_investor_directory(rev,'smoke-236',NULL,NULL,'expiring',NULL,100)->'items')<>1 THEN RAISE EXCEPTION 'expiring filter'; END IF;
 IF jsonb_array_length(public.staff_investor_directory(rev,'smoke-236',NULL,NULL,'expired',NULL,100)->'items')<>0 THEN RAISE EXCEPTION 'expired filter'; END IF;
 -- Paging covers both rows once.
 x:=public.staff_investor_directory(rev,'smoke-236',NULL,NULL,NULL,NULL,1);
 IF NOT (x->>'hasMore')::boolean OR x->>'nextCursor'<>x->'items'->0->>'partyId' THEN RAISE EXCEPTION 'first page'; END IF;
 x:=public.staff_investor_directory(rev,'smoke-236',NULL,NULL,NULL,(x->>'nextCursor')::uuid,1);
 IF (x->>'hasMore')::boolean OR jsonb_array_length(x->'items')<>1 THEN RAISE EXCEPTION 'last page'; END IF;

 -- Each role sees only its own groups.
 x:=public.staff_investor_profile(rev,p);
 IF x->'identity'->>'firstName'<>'Legal' OR jsonb_array_length(x->'applications')<>1 OR jsonb_typeof(x->'money')<>'null' OR jsonb_typeof(x->'bankAccounts')<>'null' THEN RAISE EXCEPTION 'reviewer scope %',x; END IF;
 IF x->'account'->>'idExpiryDate'<>(current_date+30)::text THEN RAISE EXCEPTION 'expiry %',x; END IF;
 x:=public.staff_investor_profile(fin,p);
 IF jsonb_typeof(x->'identity')<>'null' OR jsonb_typeof(x->'applications')<>'null' OR jsonb_typeof(x->'documents')<>'null' OR x->'money'->>'walletBalanceCents'<>'0' THEN RAISE EXCEPTION 'finance scope %',x; END IF;
 x:=public.staff_investor_profile(own,p2);
 IF jsonb_typeof(x->'identity'->'address')<>'null' OR jsonb_typeof(x->'account'->'idExpiryDate')<>'null' THEN RAISE EXCEPTION 'sparse profile %',x; END IF;
 IF x::text ~* 'password|encrypted|fingerprint' THEN RAISE EXCEPTION 'secret field'; END IF;
 SELECT count(*) INTO n FROM audit_logs WHERE action='investor.profile_view' AND entity_id IN (p,p2);
 IF n<>3 THEN RAISE EXCEPTION 'profile view audit %',n; END IF;

 IF jsonb_typeof(public.staff_investor_hub(rev)->'money')<>'null' OR (public.staff_investor_hub(fin)->'money'->>'withdrawalCount') IS NULL OR (public.staff_investor_hub(rev)->>'idExpiring')::int<1 THEN RAISE EXCEPTION 'hub scope'; END IF;

 denied:=false; BEGIN PERFORM public.staff_investor_directory(cust,NULL,NULL,NULL,NULL,NULL,10); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'customer directory access'; END IF;
 denied:=false; BEGIN PERFORM public.staff_investor_profile(cust,p); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'customer profile access'; END IF;
 denied:=false; BEGIN PERFORM public.staff_investor_profile(own,uuidv7()); EXCEPTION WHEN no_data_found THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'missing investor'; END IF;
 denied:=false; BEGIN PERFORM public.staff_investor_directory(own,NULL,NULL,NULL,NULL,NULL,101); EXCEPTION WHEN invalid_parameter_value THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'unbounded page'; END IF;
 IF has_function_privilege('shehnat_api_onboarding','public.staff_investor_profile(uuid,uuid)','EXECUTE') THEN RAISE EXCEPTION 'customer adapter grant'; END IF;
 UPDATE users SET status='suspended' WHERE id=own;
 denied:=false; BEGIN PERFORM public.staff_investor_hub(own); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'suspended staff access'; END IF;
END $$;
ROLLBACK;
