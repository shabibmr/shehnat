\set ON_ERROR_STOP on
BEGIN;
SET LOCAL search_path=public,pg_catalog;
DO $$
DECLARE u_party uuid; party uuid; other uuid; u_other uuid; maker uuid; checker uuid; owner uuid; country uuid; wallet uuid; external uuid;
 top uuid; again uuid; rev uuid; proof uuid; balance numeric;
BEGIN
 SELECT c.id INTO country FROM countries c WHERE c.iso2='IN';
 INSERT INTO users(email,password_hash,account_type,status) VALUES('rv-party@example.invalid','synthetic','customer','active') RETURNING users.id INTO u_party;
 INSERT INTO users(email,password_hash,account_type,status) VALUES('rv-other@example.invalid','synthetic','customer','active') RETURNING users.id INTO u_other;
 INSERT INTO users(email,password_hash,account_type,status) VALUES('rv-maker@example.invalid','synthetic','staff','active') RETURNING users.id INTO maker;
 INSERT INTO users(email,password_hash,account_type,status) VALUES('rv-checker@example.invalid','synthetic','staff','active') RETURNING users.id INTO checker;
 INSERT INTO users(email,password_hash,account_type,status) VALUES('rv-owner@example.invalid','synthetic','staff','active') RETURNING users.id INTO owner;
 INSERT INTO user_roles(user_id,role_id) SELECT maker,ro.id FROM roles ro WHERE ro.code='finance';
 INSERT INTO user_roles(user_id,role_id) SELECT checker,ro.id FROM roles ro WHERE ro.code='finance';
 INSERT INTO user_roles(user_id,role_id) SELECT owner,ro.id FROM roles ro WHERE ro.code='owner';
 INSERT INTO parties(user_id,party_number,display_name,first_name,last_name,status,kyc_status,date_of_birth,nationality_id,residence_country_id,kyc_verified_at)
 VALUES(u_party,'RV-1','Reversal Party','Reversal','Party','active','approved','1990-01-01',country,country,now()) RETURNING parties.id INTO party;
 INSERT INTO parties(user_id,party_number,display_name,first_name,last_name,status,kyc_status,date_of_birth,nationality_id,residence_country_id,kyc_verified_at)
 VALUES(u_other,'RV-2','Right Party','Right','Party','active','approved','1990-01-01',country,country,now()) RETURNING parties.id INTO other;
 INSERT INTO party_roles(party_id,role_code,status,approved_by,approved_at) VALUES(party,'investor','active',owner,now()),(other,'investor','active',owner,now());
 INSERT INTO sale_receiving_accounts(account_ref) VALUES('RV-ACCOUNT');
 UPDATE system_settings SET value='true' WHERE key='finance.manual_bank_enabled';
 wallet:=ensure_party_wallet(party);
 SELECT a.id INTO external FROM ledger_accounts a WHERE a.code='external:clearing';

 proof:=(manual_topup_upload_proof(maker,party,'a.pdf','application/pdf',10,repeat('a',64),'rv-p1','k')->>'documentVersionId')::uuid;
 top:=(manual_topup_record(maker,party,500,'RV-ACCOUNT','RV-REF','Reversal Party',current_date,proof,'rv-1',NULL)->>'id')::uuid;
 BEGIN PERFORM manual_topup_reversal_request(maker,top,'not yet approved',NULL);
  RAISE EXCEPTION 'reversed a pending entry'; EXCEPTION WHEN check_violation THEN NULL; END;
 PERFORM manual_topup_decide(checker,top,1,'approve',NULL,NULL,true);

 rev:=(manual_topup_reversal_request(maker,top,'wrong party',NULL)->>'id')::uuid;
 IF NOT (manual_topup_reversal_request(maker,top,'wrong party',NULL)->>'replayed')::boolean THEN RAISE EXCEPTION 'request replay'; END IF;
 BEGIN PERFORM manual_topup_reversal_decide(maker,rev,1,'approve',NULL,NULL);
  RAISE EXCEPTION 'requester approved'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 BEGIN UPDATE manual_topups SET reversed_at=now(),version=version+1 WHERE id=top;
  RAISE EXCEPTION 'reversed without approval'; EXCEPTION WHEN check_violation THEN NULL; END;

 -- Spent money is not taken: the Wallet never goes negative.
 PERFORM ledger_post('synthetic_spend','rv-spend',jsonb_build_array(jsonb_build_object('account_id',wallet,'amount_cents','-100'),jsonb_build_object('account_id',external,'amount_cents','100')));
 IF NOT (manual_topup_reversal_detail(checker,top)->>'insufficientFunds')::boolean THEN RAISE EXCEPTION 'insufficient not reported'; END IF;
 BEGIN PERFORM manual_topup_reversal_decide(checker,rev,1,'approve',NULL,NULL);
  RAISE EXCEPTION 'overdrew wallet'; EXCEPTION WHEN check_violation THEN NULL; END;
 PERFORM ledger_post('synthetic_return','rv-return',jsonb_build_array(jsonb_build_object('account_id',external,'amount_cents','-100'),jsonb_build_object('account_id',wallet,'amount_cents','100')));
 PERFORM manual_topup_reversal_decide(checker,rev,1,'approve',NULL,NULL);
 IF NOT (manual_topup_reversal_decide(checker,rev,1,'approve',NULL,NULL)->>'replayed')::boolean THEN RAISE EXCEPTION 'decide replay'; END IF;
 BEGIN PERFORM manual_topup_reversal_request(maker,top,'twice',NULL);
  RAISE EXCEPTION 'reversed twice'; EXCEPTION WHEN check_violation THEN NULL; END;
 SELECT balance_cents INTO balance FROM ledger_balances WHERE account_id=wallet;
 IF balance<>0 THEN RAISE EXCEPTION 'wallet %',balance; END IF;

 IF investor_top_up_history_page(u_party,NULL)->'items'->0->>'status'<>'reversed' THEN RAISE EXCEPTION 'history still says credited'; END IF;
 -- The same bank transfer can now be credited to the right party, once.
 proof:=(manual_topup_upload_proof(maker,other,'b.pdf','application/pdf',10,repeat('b',64),'rv-p2','k')->>'documentVersionId')::uuid;
 again:=(manual_topup_record(maker,other,500,'RV-ACCOUNT','RV-REF','Right Party',current_date,proof,'rv-2',NULL)->>'id')::uuid;
 PERFORM manual_topup_decide(checker,again,1,'approve',NULL,NULL,true);
 SELECT b.balance_cents INTO balance FROM ledger_balances b WHERE b.account_id=ensure_party_wallet(other);
 IF balance<>500 THEN RAISE EXCEPTION 'right wallet %',balance; END IF;
 proof:=(manual_topup_upload_proof(maker,party,'c.pdf','application/pdf',10,repeat('c',64),'rv-p3','k')->>'documentVersionId')::uuid;
 BEGIN PERFORM manual_topup_record(maker,party,500,'RV-ACCOUNT','rv-ref','Reversal Party',current_date,proof,'rv-3',NULL);
  RAISE EXCEPTION 'credited twice'; EXCEPTION WHEN unique_violation THEN NULL; END;
 SELECT sum(e.amount_cents) INTO balance FROM ledger_entries e;
 IF balance<>0 THEN RAISE EXCEPTION 'ledger does not sum to zero'; END IF;
END $$;
ROLLBACK;
