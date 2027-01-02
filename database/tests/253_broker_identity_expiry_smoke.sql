BEGIN;
SET LOCAL search_path=public,pg_catalog;
DO $$
DECLARE f text; role_name text; own uuid; customer_id uuid; p uuid; country uuid; a uuid; v uuid; x jsonb;
BEGIN
 -- The profile reports expiry always, and blocking only once renewal is on.
 SELECT id INTO country FROM countries WHERE iso2='IN';
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','test','staff','active') RETURNING id INTO own;
 INSERT INTO user_roles(user_id,role_id) SELECT own,id FROM roles WHERE code='owner';
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','test','customer','active') RETURNING id INTO customer_id;
 INSERT INTO parties(user_id,party_number,first_name,display_name,date_of_birth,nationality_id,residence_country_id,status,kyc_status,kyc_verified_at)
 VALUES(customer_id,left(uuidv7()::text,30),'Test','Synthetic expiry broker','1990-01-01',country,country,'active','approved',now()) RETURNING id INTO p;
 INSERT INTO manager_profiles(party_id,exposure_limit,approved_at) VALUES(p,100,now());
 INSERT INTO party_roles(party_id,role_code,status,approved_by,approved_at) VALUES(p,'manager','active',own,now());
 SET LOCAL session_replication_role=replica;
 INSERT INTO applications(application_number,party_id,application_type,status,current_revision,submitted_at,approved_at)
 VALUES(left(uuidv7()::text,30),p,'identity_kyc','approved',1,now(),now()) RETURNING id INTO a;
 INSERT INTO application_versions(application_id,revision,submitted_data_encrypted,encryption_key_id,submitted_by,content_hash) VALUES(a,1,'\x00','smoke',customer_id,repeat('0',64)) RETURNING id INTO v;
 INSERT INTO identity_document_expiries(application_version_id,expiry_date) VALUES(v,current_date-1);
 SET LOCAL session_replication_role=origin;
 IF kyc_renewal_enabled() THEN RAISE EXCEPTION 'smoke expects renewal to be off'; END IF;
 x:=public.owner_deal_broker_profile(own,p,'smoke')->'party';
 IF x->>'idExpiryDate'<>(current_date-1)::text OR NOT (x->>'idExpired')::boolean OR (x->>'idBlocksListings')::boolean THEN RAISE EXCEPTION 'expiry while renewal is off: %',x; END IF;
 UPDATE approval_workflows SET status='published',published_at=now() WHERE code='kyc_renewal';
 x:=public.owner_deal_broker_profile(own,p,'smoke')->'party';
 IF NOT (x->>'idBlocksListings')::boolean THEN RAISE EXCEPTION 'expiry while renewal is on: %',x; END IF;

 IF (SELECT count(*) FROM pg_trigger WHERE tgname IN ('broker_identity_guard_request','broker_identity_guard_approval') AND NOT tgisinternal AND tgenabled='O')<>2 THEN RAISE EXCEPTION 'listing guard missing'; END IF;

 -- Only the wrapped profile is a runtime command.
 f:='public.owner_deal_broker_profile(uuid,uuid,text)';
 IF has_function_privilege('shehnat_api_onboarding',f,'EXECUTE') OR NOT has_function_privilege('shehnat_api_staff_review',f,'EXECUTE') THEN RAISE EXCEPTION 'wrong grant on %',f; END IF;
 FOREACH f IN ARRAY ARRAY['public.owner_deal_broker_profile_base(uuid,uuid,text)','public.broker_identity_guard()'] LOOP
  FOREACH role_name IN ARRAY ARRAY['shehnat_api_onboarding','shehnat_api_staff_review','shehnat_api_trade','shehnat_outbox_worker'] LOOP
   IF has_function_privilege(role_name,f,'EXECUTE') THEN RAISE EXCEPTION '% granted to %',f,role_name; END IF;
  END LOOP;
 END LOOP;
END $$;
ROLLBACK;
