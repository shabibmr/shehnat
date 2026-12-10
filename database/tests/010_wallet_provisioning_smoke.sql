BEGIN;
DO $$
DECLARE u uuid;p uuid;owner_id uuid;country uuid;wallet uuid;again uuid;denied boolean:=false;
BEGIN
 SELECT id INTO country FROM countries WHERE iso2='IN';
 INSERT INTO users(email,password_hash,account_type,status) VALUES('wallet-test-'||uuidv7()||'@example.invalid','test','customer','active') RETURNING id INTO u;
 INSERT INTO users(email,password_hash,account_type,status) VALUES('wallet-owner-'||uuidv7()||'@example.invalid','test','staff','active') RETURNING id INTO owner_id;
 INSERT INTO parties(user_id,party_number,first_name,display_name,status,kyc_status) VALUES(u,left(uuidv7()::text,30),'Test','Test','active','pending') RETURNING id INTO p;
 BEGIN PERFORM ensure_party_wallet(p); EXCEPTION WHEN raise_exception THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'pending party wallet accepted'; END IF;
 UPDATE parties SET date_of_birth='1990-01-01',nationality_id=country,residence_country_id=country,kyc_verified_at=now(),kyc_status='approved' WHERE id=p;
 INSERT INTO party_roles(party_id,role_code,status,approved_by,approved_at) VALUES(p,'investor','active',owner_id,now());
 SELECT id INTO wallet FROM ledger_accounts WHERE party_id=p AND kind='wallet';
 IF wallet IS NULL THEN RAISE EXCEPTION 'wallet not provisioned'; END IF;
 INSERT INTO party_roles(party_id,role_code,status,approved_by,approved_at) VALUES(p,'manager','active',owner_id,now());
 again:=ensure_party_wallet(p);
 IF wallet IS DISTINCT FROM again OR (SELECT count(*) FROM ledger_accounts WHERE party_id=p AND kind='wallet')<>1 THEN RAISE EXCEPTION 'duplicate wallet'; END IF;
 IF (SELECT balance_cents FROM ledger_balances WHERE account_id=wallet) IS DISTINCT FROM 0::numeric THEN RAISE EXCEPTION 'new wallet not zero'; END IF;
END $$;
ROLLBACK;
