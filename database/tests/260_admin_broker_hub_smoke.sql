BEGIN;
SET LOCAL search_path=public,pg_catalog;
DO $$
DECLARE own uuid; reviewer uuid; customer_id uuid; p uuid; country uuid; before jsonb; x jsonb; denied boolean;
BEGIN
 SELECT id INTO country FROM countries WHERE iso2='IN';
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','test','staff','active') RETURNING id INTO own;
 INSERT INTO user_roles(user_id,role_id) SELECT own,id FROM roles WHERE code='owner';
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','test','staff','active') RETURNING id INTO reviewer;
 INSERT INTO user_roles(user_id,role_id) SELECT reviewer,id FROM roles WHERE code='reviewer';
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','test','customer','active') RETURNING id INTO customer_id;
 INSERT INTO parties(user_id,party_number,first_name,display_name,date_of_birth,nationality_id,residence_country_id,status,kyc_status,kyc_verified_at)
 VALUES(customer_id,left(uuidv7()::text,30),'Test','Synthetic hub broker','1990-01-01',country,country,'active','approved',now()) RETURNING id INTO p;

 before:=public.owner_deal_broker_overview(own);
 INSERT INTO manager_profiles(party_id,trading_name,registration_country_id,exposure_limit,approved_at) VALUES(p,'Synthetic hub broker',country,500000,now());
 INSERT INTO party_roles(party_id,role_code,status,approved_by,approved_at) VALUES(p,'manager','active',own,now());
 x:=public.owner_deal_broker_overview(own);

 IF EXISTS(SELECT 1 FROM jsonb_each(x) e WHERE e.value='null'::jsonb) THEN RAISE EXCEPTION 'unavailable tile %',x; END IF;
 IF (x->'brokers'->>'active')::int<>(before->'brokers'->>'active')::int+1 THEN RAISE EXCEPTION 'broker count'; END IF;
 IF (x->'exposure'->>'limitCents')::numeric<>(before->'exposure'->>'limitCents')::numeric+500000 THEN RAISE EXCEPTION 'exposure limit total'; END IF;
 IF has_function_privilege('shehnat_api_onboarding','public.owner_deal_broker_overview(uuid)','EXECUTE')
  OR NOT has_function_privilege('shehnat_api_staff_review','public.owner_deal_broker_overview(uuid)','EXECUTE') THEN RAISE EXCEPTION 'wrong grant'; END IF;

 denied:=false; BEGIN PERFORM public.owner_deal_broker_overview(reviewer); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'reviewer hub access'; END IF;
 denied:=false; BEGIN PERFORM public.owner_deal_broker_overview(customer_id); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'customer hub access'; END IF;

 -- A tile that cannot be computed is null; the others still answer.
 ALTER FUNCTION public.deal_funding(uuid) RENAME TO deal_funding_gone;
 SET LOCAL client_min_messages=error;
 x:=public.owner_deal_broker_overview(own);
 IF x->'activeDeals'<>'null'::jsonb OR x->'brokerContributionsCents'<>'null'::jsonb OR x->'brokers'='null'::jsonb OR x->'lateShipments'='null'::jsonb
  THEN RAISE EXCEPTION 'unavailable tiles %',x; END IF;
END $$;
ROLLBACK;
