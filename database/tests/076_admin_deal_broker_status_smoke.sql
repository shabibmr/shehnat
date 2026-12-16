BEGIN;
SET LOCAL search_path=public,pg_catalog;
DO $$
DECLARE own uuid; reviewer uuid; u uuid; p uuid; country uuid; x jsonb; before_state jsonb;
BEGIN
 SELECT id INTO STRICT country FROM countries WHERE iso2='IN';
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','test','staff','active') RETURNING id INTO own;
 INSERT INTO user_roles(user_id,role_id) SELECT own,id FROM roles WHERE code='owner';
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','test','staff','active') RETURNING id INTO reviewer;
 INSERT INTO user_roles(user_id,role_id) SELECT reviewer,id FROM roles WHERE code='reviewer';
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','test','customer','active') RETURNING id INTO u;
 INSERT INTO parties(user_id,party_number,first_name,display_name,date_of_birth,nationality_id,residence_country_id,status,kyc_status,kyc_verified_at) VALUES(u,left(uuidv7()::text,30),'Test','Synthetic broker','1990-01-01',country,country,'active','approved',now()) RETURNING id INTO p;
 INSERT INTO manager_profiles(party_id,registration_country_id,exposure_limit,approved_at) VALUES(p,country,999999999999999999,now());
 INSERT INTO party_roles(party_id,role_code,status,approved_by,approved_at) VALUES(p,'manager','active',own,now());
 before_state:=jsonb_build_object('accounts',(SELECT coalesce(jsonb_agg(to_jsonb(a) ORDER BY a.id),'[]'::jsonb) FROM ledger_accounts a),'balances',(SELECT coalesce(jsonb_agg(to_jsonb(b) ORDER BY b.account_id),'[]'::jsonb) FROM ledger_balances b),'transactions',(SELECT coalesce(jsonb_agg(to_jsonb(t) ORDER BY t.id),'[]'::jsonb) FROM ledger_transactions t),'entries',(SELECT coalesce(jsonb_agg(to_jsonb(e) ORDER BY e.transaction_id,e.account_id),'[]'::jsonb) FROM ledger_entries e));
 BEGIN PERFORM owner_deal_broker_status(reviewer,p,1,1,'suspended','Denied'); RAISE EXCEPTION 'reviewer changed role'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 x:=owner_deal_broker_status(own,p,1,1,'suspended','Synthetic suspension');
 IF x->>'status'<>'suspended' OR x->>'roleVersion'<>'2' OR x->>'profileVersion'<>'1' THEN RAISE EXCEPTION 'suspend mismatch'; END IF;
 BEGIN PERFORM owner_deal_broker_status(own,p,1,1,'active','Stale'); RAISE EXCEPTION 'stale role accepted'; EXCEPTION WHEN serialization_failure THEN NULL; END;
 BEGIN
  INSERT INTO party_restrictions(party_id,restriction_type,reason,effective_from,imposed_by) VALUES(p,'listing_block','Synthetic',now(),own);
  PERFORM owner_deal_broker_status(own,p,1,2,'active','Blocked');
  RAISE EXCEPTION 'restricted role reactivated';
 EXCEPTION WHEN check_violation THEN NULL; END;
 x:=owner_deal_broker_status(own,p,1,2,'active','Synthetic reactivation');
 IF x->>'roleVersion'<>'3' OR x->>'status'<>'active' OR EXISTS(SELECT 1 FROM party_roles WHERE party_id=p AND role_code='manager' AND suspended_at IS NOT NULL) THEN RAISE EXCEPTION 'reactivation mismatch'; END IF;
 IF (SELECT count(*) FROM audit_logs WHERE actor_id=own AND action IN ('manager.role.active','manager.role.suspended') AND details->>'partyId'=p::text)<>2 THEN RAISE EXCEPTION 'lifecycle audit mismatch'; END IF;
 IF jsonb_build_object('accounts',(SELECT coalesce(jsonb_agg(to_jsonb(a) ORDER BY a.id),'[]'::jsonb) FROM ledger_accounts a),'balances',(SELECT coalesce(jsonb_agg(to_jsonb(b) ORDER BY b.account_id),'[]'::jsonb) FROM ledger_balances b),'transactions',(SELECT coalesce(jsonb_agg(to_jsonb(t) ORDER BY t.id),'[]'::jsonb) FROM ledger_transactions t),'entries',(SELECT coalesce(jsonb_agg(to_jsonb(e) ORDER BY e.transaction_id,e.account_id),'[]'::jsonb) FROM ledger_entries e)) IS DISTINCT FROM before_state THEN RAISE EXCEPTION 'ledger changed'; END IF;
 IF has_function_privilege('shehnat_api_onboarding','public.owner_deal_broker_status(uuid,uuid,integer,integer,text,text)','EXECUTE') OR has_function_privilege('shehnat_api_trade','public.owner_deal_broker_status(uuid,uuid,integer,integer,text,text)','EXECUTE') THEN RAISE EXCEPTION 'customer adapter grant'; END IF;
END $$;
ROLLBACK;
