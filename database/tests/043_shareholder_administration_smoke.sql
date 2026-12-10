BEGIN;
SET LOCAL search_path=public,pg_catalog;
DO $$
DECLARE own uuid; u uuid; p uuid; country uuid; x jsonb; denied boolean; financial_before jsonb;
BEGIN
 SELECT id INTO country FROM countries WHERE iso2='IN';
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','test','staff','active') RETURNING id INTO own;
 INSERT INTO user_roles(user_id,role_id) SELECT own,id FROM roles WHERE code='owner';
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','test','customer','active') RETURNING id INTO u;
 INSERT INTO parties(user_id,party_number,first_name,display_name,date_of_birth,nationality_id,residence_country_id,status,kyc_status,kyc_verified_at) VALUES(u,left(uuidv7()::text,30),'Test','Shareholder','1990-01-01',country,country,'active','approved',now()) RETURNING id INTO p;
 denied:=false; BEGIN PERFORM owner_shareholder_save(u,p,0,'active','Denied'); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'customer shareholder administration'; END IF;
 -- Approved KYC alone is insufficient under the shared 057 eligibility policy.
 denied:=false; BEGIN PERFORM owner_shareholder_save(own,p,0,'active','No approved role'); EXCEPTION WHEN check_violation THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'activation without approved investor or broker role'; END IF;
 INSERT INTO party_roles(party_id,role_code,status,approved_by,approved_at) VALUES(p,'investor','active',own,now());
 IF (SELECT count(*) FROM ledger_accounts WHERE party_id=p AND kind='wallet')<>1 THEN RAISE EXCEPTION 'expected investor wallet missing'; END IF;
 financial_before:=(SELECT jsonb_build_object('accounts',(SELECT coalesce(jsonb_agg(to_jsonb(a) ORDER BY a.id),'[]'::jsonb) FROM ledger_accounts a),'balances',(SELECT coalesce(jsonb_agg(to_jsonb(b) ORDER BY b.account_id),'[]'::jsonb) FROM ledger_balances b),'transactions',(SELECT coalesce(jsonb_agg(to_jsonb(t) ORDER BY t.id),'[]'::jsonb) FROM ledger_transactions t),'entries',(SELECT coalesce(jsonb_agg(to_jsonb(e) ORDER BY e.transaction_id,e.account_id),'[]'::jsonb) FROM ledger_entries e)));
 x:=owner_shareholder_save(own,p,0,'active','Synthetic approval');
 IF x->>'version'<>'1' OR x->>'status'<>'active' THEN RAISE EXCEPTION 'activation failed'; END IF;
 IF (SELECT jsonb_build_object('accounts',(SELECT coalesce(jsonb_agg(to_jsonb(a) ORDER BY a.id),'[]'::jsonb) FROM ledger_accounts a),'balances',(SELECT coalesce(jsonb_agg(to_jsonb(b) ORDER BY b.account_id),'[]'::jsonb) FROM ledger_balances b),'transactions',(SELECT coalesce(jsonb_agg(to_jsonb(t) ORDER BY t.id),'[]'::jsonb) FROM ledger_transactions t),'entries',(SELECT coalesce(jsonb_agg(to_jsonb(e) ORDER BY e.transaction_id,e.account_id),'[]'::jsonb) FROM ledger_entries e))) IS DISTINCT FROM financial_before THEN RAISE EXCEPTION 'shareholder designation changed accounts, balances or journal'; END IF;
 denied:=false; BEGIN PERFORM owner_shareholder_save(own,p,0,'suspended','Stale'); EXCEPTION WHEN serialization_failure THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'stale shareholder accepted'; END IF;
 x:=owner_shareholder_save(own,p,1,'suspended','Synthetic suspension');
 IF x->>'version'<>'2' OR x->>'status'<>'suspended' THEN RAISE EXCEPTION 'suspension failed'; END IF;
 IF (SELECT jsonb_build_object('accounts',(SELECT coalesce(jsonb_agg(to_jsonb(a) ORDER BY a.id),'[]'::jsonb) FROM ledger_accounts a),'balances',(SELECT coalesce(jsonb_agg(to_jsonb(b) ORDER BY b.account_id),'[]'::jsonb) FROM ledger_balances b),'transactions',(SELECT coalesce(jsonb_agg(to_jsonb(t) ORDER BY t.id),'[]'::jsonb) FROM ledger_transactions t),'entries',(SELECT coalesce(jsonb_agg(to_jsonb(e) ORDER BY e.transaction_id,e.account_id),'[]'::jsonb) FROM ledger_entries e))) IS DISTINCT FROM financial_before THEN RAISE EXCEPTION 'shareholder suspension changed accounts, balances or journal'; END IF;
 IF NOT EXISTS(SELECT 1 FROM audit_logs WHERE actor_id=own AND action='shareholder.suspended' AND details->>'partyId'=p::text) THEN RAISE EXCEPTION 'audit missing'; END IF;
 IF NOT EXISTS(SELECT 1 FROM jsonb_array_elements(owner_shareholder_read(own,0)->'items') e WHERE e->>'party_id'=p::text AND e->>'status'='suspended') THEN RAISE EXCEPTION 'read missing'; END IF;
 IF EXISTS(SELECT 1 FROM party_roles WHERE party_id=p AND role_code='shareholder' AND (revoked_at IS NOT NULL OR suspended_at IS NULL)) THEN RAISE EXCEPTION 'suspension state mismatch'; END IF;
 x:=owner_shareholder_save(own,p,2,'active','Synthetic restoration');
 IF x->>'version'<>'3' OR x->>'status'<>'active' THEN RAISE EXCEPTION 'restoration failed'; END IF;
 IF (SELECT jsonb_build_object('accounts',(SELECT coalesce(jsonb_agg(to_jsonb(a) ORDER BY a.id),'[]'::jsonb) FROM ledger_accounts a),'balances',(SELECT coalesce(jsonb_agg(to_jsonb(b) ORDER BY b.account_id),'[]'::jsonb) FROM ledger_balances b),'transactions',(SELECT coalesce(jsonb_agg(to_jsonb(t) ORDER BY t.id),'[]'::jsonb) FROM ledger_transactions t),'entries',(SELECT coalesce(jsonb_agg(to_jsonb(e) ORDER BY e.transaction_id,e.account_id),'[]'::jsonb) FROM ledger_entries e))) IS DISTINCT FROM financial_before THEN RAISE EXCEPTION 'shareholder restoration changed accounts, balances or journal'; END IF;
 IF EXISTS(SELECT 1 FROM party_roles WHERE party_id=p AND role_code='shareholder' AND suspended_at IS NOT NULL) THEN RAISE EXCEPTION 'restoration did not clear suspension'; END IF;
 denied:=false; BEGIN PERFORM staff_waiver_assessment(u,uuidv7(),p); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'customer waiver access'; END IF;
 IF internal_funding_enabled() OR treasury_funding_enabled() THEN RAISE EXCEPTION 'financial gates unexpectedly open'; END IF;
END $$;
ROLLBACK;
