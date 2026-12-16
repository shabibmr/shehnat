\set ON_ERROR_STOP on
BEGIN;
SET LOCAL search_path=public,pg_catalog;
DO $$
DECLARE u_party uuid; party uuid; maker uuid; checker uuid; owner uuid; country uuid;
 proof uuid; topup uuid; rev uuid; id uuid; n int; balance numeric;
 r jsonb; hist jsonb; item jsonb; ref text;
BEGIN
 SELECT c.id INTO country FROM countries c WHERE c.iso2='IN';
 INSERT INTO users(email,password_hash,account_type,status) VALUES('if220-party@example.invalid','synthetic','customer','active') RETURNING users.id INTO u_party;
 INSERT INTO users(email,password_hash,account_type,status) VALUES('if220-maker@example.invalid','synthetic','staff','active') RETURNING users.id INTO maker;
 INSERT INTO users(email,password_hash,account_type,status) VALUES('if220-checker@example.invalid','synthetic','staff','active') RETURNING users.id INTO checker;
 INSERT INTO users(email,password_hash,account_type,status) VALUES('if220-owner@example.invalid','synthetic','staff','active') RETURNING users.id INTO owner;
 INSERT INTO user_roles(user_id,role_id) SELECT maker,ro.id FROM roles ro WHERE ro.code='finance';
 INSERT INTO user_roles(user_id,role_id) SELECT checker,ro.id FROM roles ro WHERE ro.code='finance';
 INSERT INTO user_roles(user_id,role_id) SELECT owner,ro.id FROM roles ro WHERE ro.code='owner';
 INSERT INTO parties(user_id,party_number,display_name,first_name,last_name,status,kyc_status,date_of_birth,nationality_id,residence_country_id,kyc_verified_at)
 VALUES(u_party,'IF220-1','Funding Party','Funding','Party','active','approved','1990-01-01',country,country,now()) RETURNING parties.id INTO party;
 INSERT INTO party_roles(party_id,role_code,status,approved_by,approved_at) VALUES(party,'investor','active',owner,now());
 INSERT INTO sale_receiving_accounts(account_ref) VALUES('IF220-ACCOUNT');
 UPDATE system_settings SET value='false' WHERE key='finance.manual_bank_enabled';

 BEGIN PERFORM investor_funding_request_create(u_party,2500,'key-1','req');
  RAISE EXCEPTION 'accepted while off'; EXCEPTION WHEN object_not_in_prerequisite_state THEN NULL; END;
 UPDATE system_settings SET value='true' WHERE key='finance.manual_bank_enabled';
 IF investor_funding_instructions() IS NOT NULL OR investor_funding_account() IS NOT NULL THEN RAISE EXCEPTION 'instructions before publish'; END IF;
 BEGIN PERFORM investor_funding_request_create(u_party,2500,'key-1','req');
  RAISE EXCEPTION 'accepted without instructions'; EXCEPTION WHEN check_violation THEN IF sqlerrm<>'instructions_unavailable' THEN RAISE; END IF; END;
 BEGIN PERFORM operator_publish_customer_funding(maker,'IF220-ACCOUNT','Synthetic Beneficiary','Example Bank','000123456789',NULL,'synthetic publish');
  RAISE EXCEPTION 'maker published'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 PERFORM operator_publish_customer_funding(owner,'IF220-ACCOUNT','Synthetic Beneficiary','Example Bank','000123456789',NULL,'synthetic publish');
 IF investor_funding_account()<>'IF220-ACCOUNT' THEN RAISE EXCEPTION 'published account'; END IF;
 IF investor_funding_instructions()->>'beneficiaryName'<>'Synthetic Beneficiary'
  OR investor_funding_instructions()->>'accountNumber'<>'000123456789'
  OR investor_funding_instructions() ? 'accountRef'
  OR investor_funding_instructions() ? 'account_ref' THEN RAISE EXCEPTION 'instructions %',investor_funding_instructions(); END IF;
 BEGIN PERFORM investor_funding_request_create(maker,2500,'key-staff','req');
  RAISE EXCEPTION 'staff created a customer request'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;

 r:=investor_funding_request_create(u_party,2500,'key-1','req');
 id:=(r->>'id')::uuid; ref:=r->>'paymentReference';
 IF r->>'status'<>'awaiting_proof' OR (r->>'replayed')::boolean OR ref!~'^SN[0-9A-F]{16}$' THEN RAISE EXCEPTION 'create %',r; END IF;
 IF NOT (investor_funding_request_create(u_party,2500,'key-1','req')->>'replayed')::boolean THEN RAISE EXCEPTION 'replay'; END IF;
 UPDATE system_settings SET value='false' WHERE key='finance.manual_bank_enabled';
 IF NOT (investor_funding_request_create(u_party,2500,'key-1','req')->>'replayed')::boolean THEN RAISE EXCEPTION 'replay while off'; END IF;
 UPDATE system_settings SET value='true' WHERE key='finance.manual_bank_enabled';
 BEGIN PERFORM investor_funding_request_create(u_party,2600,'key-1','req');
  RAISE EXCEPTION 'amount changed'; EXCEPTION WHEN serialization_failure THEN NULL; END;

 r:=investor_funding_upload_proof(u_party,id,'advice.pdf','application/pdf',10,repeat('a',64),'store','key','req');
 IF r->>'status'<>'awaiting_review' OR (r->>'replayed')::boolean THEN RAISE EXCEPTION 'proof %',r; END IF;
 BEGIN PERFORM investor_funding_upload_proof(u_party,id,'advice.pdf','application/pdf',10,repeat('b',64),'store','key','req');
  RAISE EXCEPTION 'second proof'; EXCEPTION WHEN check_violation THEN IF sqlerrm<>'proof_already_uploaded' THEN RAISE; END IF; END;
 SELECT count(*) INTO n FROM manual_topups WHERE party_id=party;
 IF n<>0 THEN RAISE EXCEPTION 'topup before staff'; END IF;
 SELECT count(*) INTO n FROM payment_requests WHERE party_id=party;
 IF n<>0 THEN RAISE EXCEPTION 'payment before approval'; END IF;
 SELECT coalesce((SELECT b.balance_cents FROM ledger_balances b JOIN ledger_accounts a ON a.id=b.account_id WHERE a.party_id=party AND a.kind='wallet'),0) INTO balance;
 IF balance<>0 THEN RAISE EXCEPTION 'wallet % before approval',balance; END IF;

 r:=manual_topup_funding_queue(maker);
 IF jsonb_array_length(r->'items')<>1 OR r->'items'->0->>'paymentReference'<>ref OR r->'items'->0->>'proofMimeType'<>'application/pdf' THEN RAISE EXCEPTION 'queue %',r; END IF;
 proof:=(r->'items'->0->>'proofDocumentVersionId')::uuid;
 BEGIN PERFORM manual_topup_record(maker,party,2499,'IF220-ACCOUNT',ref,'Funding Party',current_date,proof,'staff-short','req');
  RAISE EXCEPTION 'shortfall recorded'; EXCEPTION WHEN check_violation THEN IF sqlerrm<>'invalid_topup_proof' THEN RAISE; END IF; END;
 topup:=(manual_topup_record(maker,party,2500,'IF220-ACCOUNT',ref,'Funding Party',current_date,proof,'staff-1','req')->>'id')::uuid;
 SELECT count(*) INTO n FROM payment_requests WHERE party_id=party;
 IF n<>0 THEN RAISE EXCEPTION 'payment on record'; END IF;
 hist:=investor_top_up_history_page(u_party,NULL);
 item:=hist->'items'->0;
 IF jsonb_array_length(hist->'items')<>1 OR item->>'status'<>'review' OR item->>'payment_reference'<>ref OR item->>'credit_journal_id' IS NOT NULL
  THEN RAISE EXCEPTION 'pending history %',hist; END IF;
 IF (hist->>'initiationEnabled')::boolean IS NOT TRUE THEN RAISE EXCEPTION 'initiation %',hist; END IF;

 BEGIN PERFORM manual_topup_decide(maker,topup,1,'approve',NULL,'req',true);
  RAISE EXCEPTION 'recorder approved'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 IF manual_topup_decide(checker,topup,1,'approve',NULL,'req',true)->>'status'<>'approved' THEN RAISE EXCEPTION 'not approved'; END IF;
 IF NOT (manual_topup_decide(checker,topup,1,'approve',NULL,'req',true)->>'replayed')::boolean THEN RAISE EXCEPTION 'approve replay'; END IF;
 SELECT b.balance_cents INTO balance FROM ledger_balances b JOIN ledger_accounts a ON a.id=b.account_id WHERE a.party_id=party AND a.kind='wallet';
 IF balance<>2500 THEN RAISE EXCEPTION 'wallet % after approval',balance; END IF;
 SELECT b.balance_cents INTO balance FROM ledger_balances b JOIN ledger_accounts a ON a.id=b.account_id WHERE a.code='bank:IF220-ACCOUNT' AND a.kind='bank';
 IF balance<>0 THEN RAISE EXCEPTION 'bank % after approval',balance; END IF;
 SELECT sum(e.amount_cents) INTO balance FROM ledger_entries e JOIN ledger_accounts a ON a.id=e.account_id JOIN manual_topups m ON m.id=topup
  WHERE e.transaction_id=m.bank_ledger_transaction_id AND a.code='external:clearing';
 IF balance<>-2500 THEN RAISE EXCEPTION 'external %',balance; END IF;
 SELECT sum(e.amount_cents) INTO balance FROM ledger_entries e JOIN manual_topups m ON m.id=topup
  WHERE e.transaction_id IN (m.ledger_transaction_id,m.bank_ledger_transaction_id);
 IF balance<>0 THEN RAISE EXCEPTION 'journals %',balance; END IF;
 SELECT count(*) INTO n FROM manual_topups m JOIN ledger_transactions t ON t.id=m.ledger_transaction_id JOIN ledger_transactions b ON b.id=m.bank_ledger_transaction_id
  WHERE m.id=topup AND t.kind='wallet_topup' AND b.kind='bank_receipt' AND m.ledger_transaction_id<>m.bank_ledger_transaction_id;
 IF n<>1 THEN RAISE EXCEPTION 'journal kinds'; END IF;
 hist:=investor_top_up_history_page(u_party,NULL);
 item:=hist->'items'->0;
 IF jsonb_array_length(hist->'items')<>1 OR item->>'status'<>'credited' OR item ? 'payment_reference'
  OR item->>'credit_journal_id' IS NULL THEN RAISE EXCEPTION 'credited history %',hist; END IF;

 rev:=(manual_topup_reversal_request(maker,topup,'synthetic return','rev')->>'id')::uuid;
 IF manual_topup_reversal_decide(checker,rev,1,'approve',NULL,'rev')->>'status'<>'approved' THEN RAISE EXCEPTION 'reversal'; END IF;
 SELECT b.balance_cents INTO balance FROM ledger_balances b JOIN ledger_accounts a ON a.id=b.account_id WHERE a.party_id=party AND a.kind='wallet';
 IF balance<>0 THEN RAISE EXCEPTION 'wallet % after reversal',balance; END IF;
 SELECT b.balance_cents INTO balance FROM ledger_balances b JOIN ledger_accounts a ON a.id=b.account_id WHERE a.code='bank:IF220-ACCOUNT' AND a.kind='bank';
 IF balance<>0 THEN RAISE EXCEPTION 'bank % after reversal',balance; END IF;
 SELECT sum(e.amount_cents) INTO balance FROM ledger_entries e;
 IF balance<>0 THEN RAISE EXCEPTION 'ledger does not sum to zero'; END IF;
END $$;
ROLLBACK;
