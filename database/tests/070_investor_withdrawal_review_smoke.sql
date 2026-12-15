BEGIN;
SET LOCAL search_path=public,pg_catalog;
DO $$
DECLARE own uuid; u uuid; other uuid; p uuid; q uuid; country uuid; b uuid; foreign_bank uuid; w uuid; ext uuid; x jsonb; denied boolean;
BEGIN
 SELECT id INTO country FROM countries WHERE iso2='IN';
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','test','staff','active') RETURNING id INTO own;
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','test','customer','active') RETURNING id INTO u;
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','test','customer','active') RETURNING id INTO other;
 INSERT INTO parties(user_id,party_number,first_name,display_name,date_of_birth,nationality_id,residence_country_id,status,kyc_status,kyc_verified_at) VALUES(u,left(uuidv7()::text,30),'Test','Withdrawal','1990-01-01',country,country,'active','approved',now()) RETURNING id INTO p;
 INSERT INTO parties(user_id,party_number,first_name,display_name,date_of_birth,nationality_id,residence_country_id,status,kyc_status,kyc_verified_at) VALUES(other,left(uuidv7()::text,30),'Test','Other','1990-01-01',country,country,'active','approved',now()) RETURNING id INTO q;
 INSERT INTO party_roles(party_id,role_code,status,approved_by,approved_at) VALUES(p,'investor','active',own,now());
 INSERT INTO party_bank_accounts(party_id,bank_name,bank_country_id,account_holder_name,account_number_encrypted,account_fingerprint,encryption_key_id,verification_status,verified_by,verified_at) VALUES(p,'Synthetic Bank',country,'Synthetic',decode('abcd','hex'),'synthetic','test','verified',own,now()) RETURNING id INTO b;
 INSERT INTO party_bank_accounts(party_id,bank_name,bank_country_id,account_holder_name,account_number_encrypted,account_fingerprint,encryption_key_id,verification_status,verified_by,verified_at) VALUES(q,'Other Bank',country,'Other',decode('abcd','hex'),'synthetic','test','verified',own,now()) RETURNING id INTO foreign_bank;
 x:=public.investor_withdrawal_options(u);
 IF x->>'requestEnabled'<>'false' OR jsonb_array_length(x->'banks')<>1 OR x->'banks'->0->>'id'<>b::text OR x->'banks'->0?'account_number_encrypted' THEN RAISE EXCEPTION 'option isolation failed'; END IF;
 SELECT id INTO w FROM ledger_accounts WHERE party_id=p AND kind='wallet';
 SELECT id INTO ext FROM ledger_accounts WHERE code='external:clearing';
 PERFORM ledger_post('synthetic_test_credit','test:'||uuidv7(),jsonb_build_array(jsonb_build_object('account_id',ext,'amount_cents','-1000'),jsonb_build_object('account_id',w,'amount_cents','1000')));
 denied:=false; BEGIN PERFORM public.investor_withdrawal_reviewed(u,b,1,100,'review-test'); EXCEPTION WHEN object_not_in_prerequisite_state THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'closed gate accepted'; END IF;
 UPDATE system_settings SET value='true'::jsonb WHERE key='finance.withdrawal_requests_enabled';
 denied:=false; BEGIN PERFORM public.investor_withdrawal_reviewed(u,foreign_bank,1,100,'foreign'); EXCEPTION WHEN serialization_failure THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'foreign bank accepted'; END IF;
 denied:=false; BEGIN PERFORM public.investor_withdrawal_reviewed(u,b,2,100,'stale'); EXCEPTION WHEN serialization_failure THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'stale bank accepted'; END IF;
 x:=public.investor_withdrawal_outcome(u,b,1,100,'review-test');
 IF x IS DISTINCT FROM '{"state":"unresolved","receipt":null,"executionAuthorized":false}'::jsonb THEN RAISE EXCEPTION 'absent outcome not unresolved'; END IF;
 x:=public.investor_withdrawal_reviewed(u,b,1,100,'review-test');
 IF x->>'status'<>'pending' OR (SELECT balance_cents FROM ledger_balances WHERE account_id=w)<>900 THEN RAISE EXCEPTION 'hold failed'; END IF;
 UPDATE system_settings SET value='false'::jsonb WHERE key='finance.withdrawal_requests_enabled';
 IF public.investor_withdrawal_reviewed(u,b,1,100,'review-test')->>'replayed'<>'true' THEN RAISE EXCEPTION 'replay failed'; END IF;
 IF (SELECT balance_cents FROM ledger_balances WHERE account_id=w)<>900 THEN RAISE EXCEPTION 'duplicate hold'; END IF;
 x:=public.investor_withdrawal_outcome(u,b,1,100,'review-test');
 IF x->>'state' IS DISTINCT FROM 'recorded' OR x->>'executionAuthorized' IS DISTINCT FROM 'false'
 OR x->'receipt'->>'id' IS DISTINCT FROM (SELECT id::text FROM withdrawals WHERE requested_by=u AND request_key='review-test')
 OR x->'receipt'->>'status' IS DISTINCT FROM 'pending' OR x->'receipt'->>'version' IS DISTINCT FROM '1'
 THEN RAISE EXCEPTION 'recorded outcome identity mismatch'; END IF;
 IF public.investor_withdrawal_outcome(other,b,1,100,'review-test') IS DISTINCT FROM '{"state":"unresolved","receipt":null,"executionAuthorized":false}'::jsonb THEN RAISE EXCEPTION 'foreign outcome leak'; END IF;
 denied:=false; BEGIN PERFORM public.investor_withdrawal_outcome(u,b,2,100,'review-test'); EXCEPTION WHEN serialization_failure THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'changed bank version accepted'; END IF;
 denied:=false; BEGIN PERFORM public.investor_withdrawal_outcome(u,b,1,101,'review-test'); EXCEPTION WHEN serialization_failure THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'changed amount accepted'; END IF;
 denied:=false; BEGIN PERFORM public.investor_withdrawal_outcome(u,foreign_bank,1,100,'review-test'); EXCEPTION WHEN serialization_failure THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'changed bank accepted'; END IF;
 denied:=false; BEGIN PERFORM public.investor_withdrawal_outcome(own,b,1,100,'review-test'); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'staff outcome accepted'; END IF;
 IF (SELECT balance_cents FROM ledger_balances WHERE account_id=w)<>900 THEN RAISE EXCEPTION 'outcome changed hold'; END IF;
END $$;
SET CONSTRAINTS ALL IMMEDIATE;
ROLLBACK;
