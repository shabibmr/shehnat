BEGIN;
SET LOCAL search_path=public,pg_catalog;
DO $$
DECLARE own uuid; other_staff uuid; customer_id uuid; p uuid; country uuid; x jsonb; y jsonb; denied boolean;
BEGIN
 SELECT id INTO country FROM countries WHERE iso2='IN';
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','test','staff','active') RETURNING id INTO own;
 INSERT INTO user_roles(user_id,role_id) SELECT own,id FROM roles WHERE code='owner';
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','test','staff','active') RETURNING id INTO other_staff;
 INSERT INTO user_roles(user_id,role_id) SELECT other_staff,id FROM roles WHERE code='reviewer';
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','test','customer','active') RETURNING id INTO customer_id;
 INSERT INTO parties(user_id,party_number,first_name,display_name,date_of_birth,nationality_id,residence_country_id,status,kyc_status,kyc_verified_at)
 VALUES(customer_id,left(uuidv7()::text,30),'Test','Synthetic broker','1990-01-01',country,country,'active','approved',now()) RETURNING id INTO p;
 INSERT INTO manager_profiles(party_id,trading_name,registration_country_id,exposure_limit,approved_at) VALUES(p,'Synthetic broker',country,999999999999999999,now());
 INSERT INTO party_roles(party_id,role_code,status,approved_by,approved_at) VALUES(p,'manager','active',own,now());
 x:=public.owner_deal_broker_directory(own,NULL,100);
 IF NOT EXISTS(SELECT 1 FROM jsonb_array_elements(x->'items') e WHERE e->>'party_id'=p::text AND e->>'exposure_limit_cents'='999999999999999999' AND jsonb_typeof(e->'exposure_limit_cents')='string' AND e->>'profile_version'='1' AND e->>'role_version'='1' AND e->>'role_status'='active') THEN RAISE EXCEPTION 'broker projection mismatch'; END IF;
 y:=public.owner_deal_broker_directory(own,p,100);
 IF EXISTS(SELECT 1 FROM jsonb_array_elements(y->'items') e WHERE (e->>'party_id')::uuid<=p) THEN RAISE EXCEPTION 'cursor overlap'; END IF;
 denied:=false; BEGIN PERFORM public.owner_deal_broker_directory(other_staff,NULL,100); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'reviewer broker directory access'; END IF;
 denied:=false; BEGIN PERFORM public.owner_deal_broker_directory(customer_id,NULL,100); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'customer broker directory access'; END IF;
 denied:=false; BEGIN PERFORM public.owner_deal_broker_directory(own,NULL,101); EXCEPTION WHEN invalid_parameter_value THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'unbounded broker page'; END IF;
 IF has_function_privilege('shehnat_api_onboarding','public.owner_deal_broker_directory(uuid,uuid,integer)','EXECUTE') THEN RAISE EXCEPTION 'customer adapter grant'; END IF;
 UPDATE users SET status='suspended' WHERE id=own;
 denied:=false; BEGIN PERFORM public.owner_deal_broker_directory(own,NULL,100); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'suspended owner broker directory access'; END IF;
END $$;
ROLLBACK;
