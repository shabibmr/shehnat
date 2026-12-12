BEGIN;
SET LOCAL search_path=public,pg_catalog;
DO $$
DECLARE own uuid; reviewer uuid; u uuid; p uuid; country uuid; application_id uuid; x jsonb; y jsonb; before_state jsonb;
BEGIN
 SELECT id INTO country FROM countries WHERE iso2='IN';
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','test','staff','active') RETURNING id INTO own;
 INSERT INTO user_roles(user_id,role_id) SELECT own,id FROM roles WHERE code='owner';
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','test','staff','active') RETURNING id INTO reviewer;
 INSERT INTO user_roles(user_id,role_id) SELECT reviewer,id FROM roles WHERE code='reviewer';
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','test','customer','active') RETURNING id INTO u;
 INSERT INTO parties(user_id,party_number,first_name,display_name,date_of_birth,nationality_id,residence_country_id,status,kyc_status,kyc_verified_at)
 VALUES(u,left(uuidv7()::text,30),'Test','Synthetic broker','1990-01-01',country,country,'active','approved',now()) RETURNING id INTO p;
 INSERT INTO manager_profiles(party_id,exposure_limit,approved_at) VALUES(p,999999999999999999,now());
 INSERT INTO party_roles(party_id,role_code,status,approved_by,approved_at) VALUES(p,'manager','active',own,now());
 INSERT INTO applications(application_number,party_id,application_type,status,current_revision,approved_at) VALUES(left(uuidv7()::text,30),p,'manager_registration','approved',1,now()) RETURNING id INTO application_id;
 INSERT INTO audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(own,'user','manager.approved','application',application_id,jsonb_build_object('exposureLimitCents','999999999999999999','exposureSource','default'));
 before_state:=jsonb_build_object('accounts',(SELECT count(*) FROM ledger_accounts),'transactions',(SELECT count(*) FROM ledger_transactions),'entries',(SELECT count(*) FROM ledger_entries),'listings',(SELECT count(*) FROM listings));
 BEGIN PERFORM owner_deal_broker_exposure_change(reviewer,p,1,1,500,'Denied'); RAISE EXCEPTION 'reviewer changed exposure'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 x:=owner_deal_broker_exposure_change(own,p,1,1,999999999999999998,'Synthetic amendment');
 IF x->>'profileVersion'<>'2' OR x->>'roleVersion'<>'1' OR x->>'exposureLimitCents'<>'999999999999999998' OR jsonb_typeof(x->'exposureLimitCents')<>'string' THEN RAISE EXCEPTION 'exposure result mismatch'; END IF;
 BEGIN PERFORM owner_deal_broker_exposure_change(own,p,1,1,500,'Stale'); RAISE EXCEPTION 'stale profile accepted'; EXCEPTION WHEN serialization_failure THEN NULL; END;
 BEGIN PERFORM owner_deal_broker_exposure_change(own,p,2,2,500,'Stale'); RAISE EXCEPTION 'stale role accepted'; EXCEPTION WHEN serialization_failure THEN NULL; END;
 BEGIN PERFORM owner_deal_broker_exposure_change(own,p,2,1,0,'Invalid'); RAISE EXCEPTION 'zero accepted'; EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 y:=owner_deal_broker_exposure_history(own,p,NULL,100);
 IF jsonb_array_length(y->'items')<>2 OR NOT EXISTS(SELECT 1 FROM jsonb_array_elements(y->'items') e WHERE e->>'kind'='amendment' AND e->>'previous_cents'='999999999999999999' AND e->>'new_cents'='999999999999999998') OR NOT EXISTS(SELECT 1 FROM jsonb_array_elements(y->'items') e WHERE e->>'kind'='initial_approval' AND e->>'new_cents'='999999999999999999' AND e->'profile_version'='null'::jsonb AND e->'previous_cents'='null'::jsonb AND e->'reason'='null'::jsonb AND e->>'exposure_source'='default') THEN RAISE EXCEPTION 'exposure history mismatch'; END IF;
 BEGIN PERFORM owner_deal_broker_exposure_history(reviewer,p,NULL,100); RAISE EXCEPTION 'reviewer history access'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 IF jsonb_build_object('accounts',(SELECT count(*) FROM ledger_accounts),'transactions',(SELECT count(*) FROM ledger_transactions),'entries',(SELECT count(*) FROM ledger_entries),'listings',(SELECT count(*) FROM listings)) IS DISTINCT FROM before_state THEN RAISE EXCEPTION 'unexpected financial side effect'; END IF;
 IF has_function_privilege('shehnat_api_onboarding','public.owner_deal_broker_exposure_change(uuid,uuid,integer,integer,bigint,text)','EXECUTE') THEN RAISE EXCEPTION 'customer adapter grant'; END IF;
END $$;
ROLLBACK;
