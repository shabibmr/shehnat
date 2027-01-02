BEGIN;
SET LOCAL search_path=public,pg_catalog;
DO $$
DECLARE own uuid; reviewer uuid; customer_id uuid; p uuid; country uuid; x jsonb; denied boolean; f text;
BEGIN
 SELECT id INTO country FROM countries WHERE iso2='IN';
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','test','staff','active') RETURNING id INTO own;
 INSERT INTO user_roles(user_id,role_id) SELECT own,id FROM roles WHERE code='owner';
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','test','staff','active') RETURNING id INTO reviewer;
 INSERT INTO user_roles(user_id,role_id) SELECT reviewer,id FROM roles WHERE code='reviewer';
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','test','customer','active') RETURNING id INTO customer_id;
 INSERT INTO parties(user_id,party_number,first_name,display_name,date_of_birth,nationality_id,residence_country_id,status,kyc_status,kyc_verified_at)
 VALUES(customer_id,left(uuidv7()::text,30),'Test','Synthetic profile broker','1990-01-01',country,country,'active','approved',now()) RETURNING id INTO p;
 INSERT INTO manager_profiles(party_id,trading_name,registration_country_id,exposure_limit,approved_at) VALUES(p,'Synthetic profile broker',country,999999999999999999,now());
 INSERT INTO party_roles(party_id,role_code,status,approved_by,approved_at) VALUES(p,'manager','active',own,now());

 x:=public.owner_deal_broker_list(own,NULL,100,'synthetic profile','active','approved',country);
 IF NOT EXISTS(SELECT 1 FROM jsonb_array_elements(x->'items') e WHERE e->>'party_id'=p::text AND e->>'exposure_used_cents'='0' AND e->>'live_listing_count'='0') THEN RAISE EXCEPTION 'list projection mismatch'; END IF;
 x:=public.owner_deal_broker_profile(own,p,'smoke');
 IF x->'exposure'->>'availableCents'<>'999999999999999999' OR (x->'actions'->>'canSuspend')::boolean IS NOT TRUE OR x->'actions'->'reactivateBlockers'<>'[]'::jsonb THEN RAISE EXCEPTION 'profile projection mismatch: %',x; END IF;

 FOREACH f IN ARRAY ARRAY[
  'public.owner_deal_broker_list(uuid,uuid,integer,text,text,text,uuid)',
  'public.owner_deal_broker_profile(uuid,uuid,text)',
  'public.owner_deal_broker_documents(uuid,uuid,uuid,integer)',
  'public.owner_deal_broker_document(uuid,uuid,uuid,text)',
  'public.owner_deal_broker_bank_accounts(uuid,uuid,uuid,integer)',
  'public.owner_deal_broker_applications(uuid,uuid,uuid,integer)',
  'public.owner_deal_broker_status_history(uuid,uuid,uuid,integer)'] LOOP
  IF has_function_privilege('shehnat_api_onboarding',f,'EXECUTE') OR NOT has_function_privilege('shehnat_api_staff_review',f,'EXECUTE') THEN RAISE EXCEPTION 'wrong grant on %',f; END IF;
 END LOOP;
 IF has_function_privilege('shehnat_api_staff_review','public.deal_broker_exposure_used(uuid)','EXECUTE') THEN RAISE EXCEPTION 'internal helper granted'; END IF;

 denied:=false; BEGIN PERFORM public.owner_deal_broker_list(reviewer,NULL,50,NULL,NULL,NULL,NULL); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'reviewer broker list access'; END IF;
 denied:=false; BEGIN PERFORM public.owner_deal_broker_profile(customer_id,p,'smoke'); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'customer broker profile access'; END IF;
 denied:=false; BEGIN PERFORM public.owner_deal_broker_list(own,NULL,101,NULL,NULL,NULL,NULL); EXCEPTION WHEN invalid_parameter_value THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'unbounded broker page'; END IF;
 denied:=false; BEGIN PERFORM public.owner_deal_broker_profile(own,uuidv7(),'smoke'); EXCEPTION WHEN no_data_found THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'unknown broker profile'; END IF;
END $$;
ROLLBACK;
