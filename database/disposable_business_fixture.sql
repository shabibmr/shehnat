BEGIN;
-- Only called after isolated disposable database validation. No financial gate changes.
SET LOCAL search_path=public,pg_catalog;
DO $$
DECLARE own uuid; u uuid; p uuid; country uuid; w uuid; ext uuid; tx uuid;
BEGIN
 IF current_database() !~ '^shehnat_(ci|test|disposable)_[a-z0-9_]{1,40}$' THEN RAISE EXCEPTION 'not a disposable fixture database'; END IF;
 SELECT id INTO STRICT country FROM countries WHERE iso2='IN';
 INSERT INTO users(email,password_hash,account_type,status) VALUES('restore-fixture-owner@example.invalid','!synthetic','staff','active') RETURNING id INTO own;
 INSERT INTO user_roles(user_id,role_id) SELECT own,id FROM roles WHERE code='owner';
 INSERT INTO users(email,password_hash,account_type,status) VALUES('restore-fixture-customer@example.invalid','!synthetic','customer','active') RETURNING id INTO u;
 INSERT INTO parties(user_id,party_number,first_name,display_name,date_of_birth,nationality_id,residence_country_id,status,kyc_status,kyc_verified_at) VALUES(u,left(uuidv7()::text,30),'Synthetic','Restore Fixture','1990-01-01',country,country,'active','approved',now()) RETURNING id INTO p;
 INSERT INTO party_roles(party_id,role_code,status,approved_by,approved_at) VALUES(p,'investor','active',own,now());
 SELECT id INTO STRICT w FROM ledger_accounts WHERE party_id=p AND kind='wallet';
 SELECT id INTO STRICT ext FROM ledger_accounts WHERE code='external:clearing';
 tx:=ledger_post('synthetic_test_credit','restore-fixture-credit',jsonb_build_array(jsonb_build_object('account_id',ext,'amount_cents','-9007199254740993'),jsonb_build_object('account_id',w,'amount_cents','9007199254740993')));
 IF (SELECT balance_cents FROM ledger_balances WHERE account_id=w) IS DISTINCT FROM 9007199254740993::numeric THEN RAISE EXCEPTION 'fixture balance mismatch'; END IF;
 IF NOT EXISTS(SELECT 1 FROM ledger_transactions WHERE id=tx AND status='posted') THEN RAISE EXCEPTION 'fixture journal not posted'; END IF;
END $$;
SET CONSTRAINTS ALL IMMEDIATE;
COMMIT;
