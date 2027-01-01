BEGIN;
SET LOCAL search_path=public,pg_catalog;
-- Approval history is fixed by workflow triggers; only the expiry rule is under test.
SET LOCAL session_replication_role=replica;
DO $$
DECLARE customer_id uuid; p uuid; country uuid; a uuid; v uuid; f text; role_name text;
BEGIN
 SELECT id INTO country FROM countries WHERE iso2='IN';
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','test','customer','active') RETURNING id INTO customer_id;
 INSERT INTO parties(user_id,party_number,first_name,display_name,date_of_birth,nationality_id,residence_country_id,status,kyc_status,kyc_verified_at)
 VALUES(customer_id,left(uuidv7()::text,30),'Test','Synthetic renewal','1990-01-01',country,country,'active','approved',now()) RETURNING id INTO p;
 IF public.party_identity_expiry(p) IS NOT NULL THEN RAISE EXCEPTION 'expiry without an approval'; END IF;

 -- The first approval recorded an expiry that has passed.
 INSERT INTO applications(application_number,party_id,application_type,status,current_revision,submitted_at,approved_at)
 VALUES(left(uuidv7()::text,30),p,'identity_kyc','approved',1,now()-interval '2 years',now()-interval '2 years') RETURNING id INTO a;
 INSERT INTO application_versions(application_id,revision,submitted_data_encrypted,encryption_key_id,submitted_by,content_hash) VALUES(a,1,'\x00','smoke',customer_id,repeat('0',64)) RETURNING id INTO v;
 INSERT INTO identity_document_expiries(application_version_id,expiry_date) VALUES(v,current_date-1);
 IF public.party_identity_expiry(p) IS DISTINCT FROM current_date-1 THEN RAISE EXCEPTION 'approved expiry'; END IF;

 -- An unapproved renewal changes nothing; once approved it decides, even with no date.
 INSERT INTO applications(application_number,party_id,application_type,status,current_revision,submitted_at)
 VALUES(left(uuidv7()::text,30),p,'kyc_renewal','submitted',1,now()) RETURNING id INTO a;
 INSERT INTO application_versions(application_id,revision,submitted_data_encrypted,encryption_key_id,submitted_by,content_hash) VALUES(a,1,'\x00','smoke',customer_id,repeat('0',64)) RETURNING id INTO v;
 INSERT INTO identity_document_expiries(application_version_id,expiry_date) VALUES(v,current_date+365);
 IF public.party_identity_expiry(p) IS DISTINCT FROM current_date-1 THEN RAISE EXCEPTION 'pending renewal counted'; END IF;
 UPDATE applications SET status='approved',approved_at=now() WHERE id=a;
 IF public.party_identity_expiry(p) IS DISTINCT FROM current_date+365 THEN RAISE EXCEPTION 'approved renewal'; END IF;
 INSERT INTO applications(application_number,party_id,application_type,status,current_revision,submitted_at,approved_at)
 VALUES(left(uuidv7()::text,30),p,'kyc_renewal','approved',1,now(),now()+interval '1 second');
 IF public.party_identity_expiry(p) IS NOT NULL THEN RAISE EXCEPTION 'older expiry reused'; END IF;

 IF (SELECT count(*) FROM pg_trigger WHERE tgname IN ('broker_identity_guard_request','broker_identity_guard_approval') AND NOT tgisinternal AND tgenabled='O')<>2 THEN RAISE EXCEPTION 'listing guard missing'; END IF;

 -- Only the renewal decision and the wrapped profile are runtime commands.
 FOREACH f IN ARRAY ARRAY[
  'public.kyc_decide_renewal(uuid,uuid,integer,text,text,date,uuid,uuid,jsonb)',
  'public.owner_deal_broker_profile(uuid,uuid,text)'] LOOP
  IF has_function_privilege('shehnat_api_onboarding',f,'EXECUTE') OR NOT has_function_privilege('shehnat_api_staff_review',f,'EXECUTE') THEN RAISE EXCEPTION 'wrong grant on %',f; END IF;
 END LOOP;
 FOREACH f IN ARRAY ARRAY[
  'public.kyc_submit_renewal(uuid,uuid,integer,date,uuid,uuid,text,text,uuid[],boolean,bytea,text,text,text,text,text,jsonb,uuid[],text)',
  'public.owner_deal_broker_profile_base(uuid,uuid,text)',
  'public.party_identity_expiry(uuid)',
  'public.broker_identity_guard()'] LOOP
  FOREACH role_name IN ARRAY ARRAY['shehnat_api_onboarding','shehnat_api_staff_review','shehnat_api_trade','shehnat_outbox_worker'] LOOP
   IF has_function_privilege(role_name,f,'EXECUTE') THEN RAISE EXCEPTION '% granted to %',f,role_name; END IF;
  END LOOP;
 END LOOP;
END $$;
ROLLBACK;
