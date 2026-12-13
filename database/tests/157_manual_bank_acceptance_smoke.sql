\set ON_ERROR_STOP on
-- ADR 0025 acceptance (MB-40, 41, 43, 44, 45). Concurrency (MB-42) is in
-- production/backend/tests/manual-bank-acceptance.test.mjs.
BEGIN;
SET LOCAL search_path=public,pg_catalog;

-- MB-45: balanced journals, and no Wallet or hold below zero.
CREATE FUNCTION pg_temp.assert_books(step text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
 IF EXISTS(SELECT 1 FROM public.ledger_entries GROUP BY transaction_id HAVING sum(amount_cents)<>0) THEN RAISE EXCEPTION '%: unbalanced journal',step; END IF;
 IF EXISTS(SELECT 1 FROM public.ledger_accounts a JOIN public.ledger_balances b ON b.account_id=a.id
  WHERE a.kind IN ('wallet','withdrawal_hold') AND b.balance_cents<0) THEN RAISE EXCEPTION '%: negative wallet',step; END IF;
END $$;

-- Runs a statement that must be refused with the given SQLSTATE and, if given, message.
CREATE FUNCTION pg_temp.refused(step text,statement text,state text,message text DEFAULT NULL) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
 BEGIN
  EXECUTE statement;
 EXCEPTION WHEN OTHERS THEN
  IF SQLSTATE<>state OR (message IS NOT NULL AND SQLERRM<>message) THEN RAISE EXCEPTION '%: refused with % %',step,SQLSTATE,SQLERRM; END IF;
  RETURN;
 END;
 RAISE EXCEPTION '%: was accepted',step;
END $$;

DO $$
DECLARE u_party uuid; party uuid; maker uuid; checker uuid; owner uuid; country uuid; bank uuid; wallet uuid; external uuid; journal uuid;
 top uuid; pending uuid; rev uuid; w uuid; w2 uuid; proof uuid; proof2 uuid; sent uuid; restriction uuid;
 record_sql text; block text; blocks text[]:=ARRAY['restricted','unapproved','country']; expected text;
BEGIN
 SELECT c.id INTO country FROM countries c WHERE c.iso2='IN';
 INSERT INTO users(email,password_hash,account_type,status) VALUES('ac-party@example.invalid','synthetic','customer','active') RETURNING users.id INTO u_party;
 INSERT INTO users(email,password_hash,account_type,status) VALUES('ac-maker@example.invalid','synthetic','staff','active') RETURNING users.id INTO maker;
 INSERT INTO users(email,password_hash,account_type,status) VALUES('ac-checker@example.invalid','synthetic','staff','active') RETURNING users.id INTO checker;
 INSERT INTO users(email,password_hash,account_type,status) VALUES('ac-owner@example.invalid','synthetic','staff','active') RETURNING users.id INTO owner;
 INSERT INTO user_roles(user_id,role_id) SELECT maker,ro.id FROM roles ro WHERE ro.code='finance';
 INSERT INTO user_roles(user_id,role_id) SELECT checker,ro.id FROM roles ro WHERE ro.code='finance';
 INSERT INTO user_roles(user_id,role_id) SELECT owner,ro.id FROM roles ro WHERE ro.code='owner';
 INSERT INTO parties(user_id,party_number,display_name,first_name,last_name,status,kyc_status,date_of_birth,nationality_id,residence_country_id,kyc_verified_at)
 VALUES(u_party,'AC-1','Acceptance Party','Acceptance','Party','active','approved','1990-01-01',country,country,now()) RETURNING parties.id INTO party;
 INSERT INTO party_roles(party_id,role_code,status,approved_by,approved_at) VALUES(party,'investor','active',owner,now());
 INSERT INTO party_bank_accounts(party_id,bank_country_id,bank_name,account_holder_name,account_number_encrypted,account_fingerprint,account_last_four,encryption_key_id,verification_status,verified_by,verified_at)
 VALUES(party,country,'Synthetic Bank','Acceptance Party','\x01',repeat('e',64),'3456','synthetic','verified',owner,now()) RETURNING party_bank_accounts.id INTO bank;
 INSERT INTO sale_receiving_accounts(account_ref) VALUES('AC-ACCOUNT');
 UPDATE system_settings SET value='true' WHERE key IN ('finance.manual_bank_enabled','finance.withdrawal_requests_enabled');
 wallet:=ensure_party_wallet(party);
 SELECT a.id INTO external FROM ledger_accounts a WHERE a.code='external:clearing';

 proof:=(manual_topup_upload_proof(maker,party,'a.pdf','application/pdf',10,repeat('1',64),'ac-1','k')->>'documentVersionId')::uuid;
 proof2:=(manual_topup_upload_proof(maker,party,'b.pdf','application/pdf',10,repeat('2',64),'ac-2','k')->>'documentVersionId')::uuid;
 record_sql:=format('SELECT manual_topup_record(%L,%L,900,''AC-ACCOUNT'',%%L,''Acceptance Party'',current_date,%L,%%L,NULL)',maker,party,proof2);

 -- MB-41: one bank reference, one credit, whichever side claims it first.
 journal:=ledger_post('synthetic_receipt','ac-receipt',jsonb_build_array(jsonb_build_object('account_id',external,'amount_cents','-1'),jsonb_build_object('account_id',wallet,'amount_cents','1')));
 INSERT INTO external_incoming_payment_claims VALUES('AC-ACCOUNT','ship-ref','shipment_receipt',uuidv7(),journal);
 PERFORM pg_temp.refused('reference used by a shipment receipt',format(record_sql,' SHIP-Ref ','ac-ship'),'23505');
 top:=(manual_topup_record(maker,party,5000,'AC-ACCOUNT','BANK-1','Acceptance Party',current_date,proof,'ac-top',NULL)->>'id')::uuid;
 journal:=ledger_post('synthetic_receipt','ac-receipt-2',jsonb_build_array(jsonb_build_object('account_id',external,'amount_cents','-1'),jsonb_build_object('account_id',wallet,'amount_cents','1')));
 INSERT INTO external_incoming_payment_claims VALUES('AC-ACCOUNT','bank-1','shipment_receipt',uuidv7(),journal);
 PERFORM pg_temp.refused('receipt claimed while pending',format('SELECT manual_topup_decide(%L,%L,1,''approve'',NULL,NULL,true)',checker,top),'23505');
 PERFORM pg_temp.assert_books('refused duplicate');
 PERFORM manual_topup_decide(checker,top,1,'reject','shipment money',NULL,true);
 -- A proof stays with the entry it was attached to, even a rejected one.
 proof:=(manual_topup_upload_proof(maker,party,'a2.pdf','application/pdf',10,repeat('7',64),'ac-1b','k')->>'documentVersionId')::uuid;
 top:=(manual_topup_record(maker,party,5000,'AC-ACCOUNT','BANK-2','Acceptance Party',current_date,proof,'ac-top-2',NULL)->>'id')::uuid;

 -- MB-40: the recorder is refused by the commands and by the tables themselves.
 PERFORM pg_temp.refused('recorder approves',format('SELECT manual_topup_decide(%L,%L,1,''approve'',NULL,NULL,true)',maker,top),'42501');
 PERFORM pg_temp.refused('recorder stored as approver',format('UPDATE manual_topups SET status=''rejected'',version=2,decided_by=%L,decided_at=now() WHERE id=%L',maker,top),'23514');

 -- MB-43 (Top-up): refused when recorded and again when approved.
 FOREACH block IN ARRAY blocks LOOP
  IF block='restricted' THEN INSERT INTO party_restrictions(party_id,restriction_type,reason,effective_from,imposed_by) VALUES(party,'deposit_block','synthetic',now(),owner) RETURNING party_restrictions.id INTO restriction; expected:='party_restricted';
  ELSIF block='unapproved' THEN UPDATE parties SET kyc_status='pending' WHERE parties.id=party; expected:='party_not_eligible';
  ELSE INSERT INTO country_restrictions(country_id,restriction_type,reason,effective_from,created_by) VALUES(country,'banking','synthetic',now(),owner) RETURNING country_restrictions.id INTO restriction; expected:='bank_country_restricted'; END IF;
  PERFORM pg_temp.refused(block||' at record',format(record_sql,'BLOCKED-'||block,'ac-'||block),'23514',expected);
  PERFORM pg_temp.refused(block||' at approval',format('SELECT manual_topup_decide(%L,%L,1,''approve'',NULL,NULL,true)',checker,top),'23514',expected);
  IF block='restricted' THEN UPDATE party_restrictions SET released_at=now(),released_by=owner,release_reason='synthetic' WHERE party_restrictions.id=restriction;
  ELSIF block='unapproved' THEN UPDATE parties SET kyc_status='approved' WHERE parties.id=party;
  ELSE UPDATE country_restrictions SET revoked_at=now(),revoked_by=owner WHERE country_restrictions.id=restriction; END IF;
 END LOOP;

 -- MB-44 (money in): with the switch off no entry can be written or decided.
 UPDATE system_settings SET value='false' WHERE key='finance.manual_bank_enabled';
 PERFORM pg_temp.refused('upload while off',format('SELECT manual_topup_upload_proof(%L,%L,''c.pdf'',''application/pdf'',10,%L,''ac-off'',''k'')',maker,party,repeat('3',64)),'55000');
 PERFORM pg_temp.refused('record while off',format(record_sql,'OFF-1','ac-off'),'55000');
 PERFORM pg_temp.refused('approve while off',format('SELECT manual_topup_decide(%L,%L,1,''approve'',NULL,NULL,true)',checker,top),'55000');
 PERFORM pg_temp.refused('reject while off',format('SELECT manual_topup_decide(%L,%L,1,''reject'',''x'',NULL,true)',checker,top),'55000');
 UPDATE system_settings SET value='true' WHERE key='finance.manual_bank_enabled';
 PERFORM manual_topup_decide(checker,top,1,'approve',NULL,NULL,true);
 PERFORM pg_temp.assert_books('approved');
 PERFORM pg_temp.refused('reference credited, then a receipt',format('INSERT INTO external_incoming_payment_claims VALUES(''AC-ACCOUNT'',''bank-2'',''shipment_receipt'',uuidv7(),%L)',journal),'23505');

 -- Reversal: recorder rule, switch.
 rev:=(manual_topup_reversal_request(maker,top,'synthetic',NULL)->>'id')::uuid;
 PERFORM pg_temp.refused('requester approves reversal',format('SELECT manual_topup_reversal_decide(%L,%L,1,''approve'',NULL,NULL)',maker,rev),'42501');
 PERFORM pg_temp.refused('requester stored as decider',format('UPDATE manual_topup_reversals SET status=''rejected'',version=2,decided_by=%L,decided_at=now() WHERE id=%L',maker,rev),'23514');
 UPDATE system_settings SET value='false' WHERE key='finance.manual_bank_enabled';
 PERFORM pg_temp.refused('reversal decision while off',format('SELECT manual_topup_reversal_decide(%L,%L,1,''approve'',NULL,NULL)',checker,rev),'55000');
 PERFORM pg_temp.refused('reversal rejection while off',format('SELECT manual_topup_reversal_decide(%L,%L,1,''reject'',''x'',NULL)',checker,rev),'55000');
 UPDATE system_settings SET value='true' WHERE key='finance.manual_bank_enabled';
 PERFORM manual_topup_reversal_decide(checker,rev,1,'reject','keep it',NULL);
 UPDATE system_settings SET value='false' WHERE key='finance.manual_bank_enabled';
 PERFORM pg_temp.refused('reversal request while off',format('SELECT manual_topup_reversal_request(%L,%L,''again'',NULL)',maker,top),'55000');
 UPDATE system_settings SET value='true' WHERE key='finance.manual_bank_enabled';

 -- Money out. Both switches gate every write.
 w:=(withdrawal_request(u_party,bank,1000,'ac-w1')->>'id')::uuid;
 w2:=(withdrawal_request(u_party,bank,500,'ac-w2')->>'id')::uuid;
 PERFORM withdrawal_decide(maker,w,1,'finance_approve','ok');
 PERFORM withdrawal_decide(maker,w2,1,'finance_approve','ok');

 -- MB-43 (payout): refused at the claim.
 FOREACH block IN ARRAY blocks LOOP
  IF block='restricted' THEN INSERT INTO party_restrictions(party_id,restriction_type,reason,effective_from,imposed_by) VALUES(party,'withdrawal_block','synthetic',now(),owner) RETURNING party_restrictions.id INTO restriction; expected:='party_restricted';
  ELSIF block='unapproved' THEN UPDATE parties SET kyc_status='pending' WHERE parties.id=party; expected:='party_not_eligible';
  ELSE INSERT INTO country_restrictions(country_id,restriction_type,reason,effective_from,created_by) VALUES(country,'banking','synthetic',now(),owner) RETURNING country_restrictions.id INTO restriction; expected:='bank_country_restricted'; END IF;
  PERFORM pg_temp.refused(block||' at claim',format('SELECT withdrawal_payout_command(%L,%L,2,''claim'',NULL,NULL,NULL,NULL,NULL)',maker,w),'23514',expected);
  IF block='restricted' THEN UPDATE party_restrictions SET released_at=now(),released_by=owner,release_reason='synthetic' WHERE party_restrictions.id=restriction;
  ELSIF block='unapproved' THEN UPDATE parties SET kyc_status='approved' WHERE parties.id=party;
  ELSE UPDATE country_restrictions SET revoked_at=now(),revoked_by=owner WHERE country_restrictions.id=restriction; END IF;
 END LOOP;

 FOREACH block IN ARRAY ARRAY['finance.manual_bank_enabled','finance.withdrawal_requests_enabled'] LOOP
  UPDATE system_settings SET value='false' WHERE key=block;
  PERFORM pg_temp.refused('claim without '||block,format('SELECT withdrawal_payout_command(%L,%L,2,''claim'',NULL,NULL,NULL,NULL,NULL)',maker,w),'55000');
  UPDATE system_settings SET value='true' WHERE key=block;
 END LOOP;
 PERFORM withdrawal_payout_command(maker,w,2,'claim',NULL,NULL,NULL,NULL,NULL);
 proof:=(withdrawal_payout_upload_proof(maker,w,'s.pdf','application/pdf',10,repeat('4',64),'ac-s','k')->>'documentVersionId')::uuid;
 UPDATE system_settings SET value='false' WHERE key='finance.manual_bank_enabled';
 PERFORM pg_temp.refused('payout upload while off',format('SELECT withdrawal_payout_upload_proof(%L,%L,''s.pdf'',''application/pdf'',10,%L,''ac-s2'',''k'')',maker,w,repeat('5',64)),'55000');
 PERFORM pg_temp.refused('release while off',format('SELECT withdrawal_payout_command(%L,%L,3,''release'',NULL,NULL,NULL,''x'',NULL)',maker,w),'55000');
 PERFORM pg_temp.refused('sent while off',format('SELECT withdrawal_payout_command(%L,%L,3,''sent'',''OUT-A'',current_date,%L,NULL,NULL)',maker,w,proof),'55000');
 UPDATE system_settings SET value='true' WHERE key='finance.manual_bank_enabled';
 PERFORM withdrawal_payout_command(maker,w,3,'sent','OUT-A',current_date,proof,NULL,NULL);
 PERFORM pg_temp.refused('sender confirms',format('SELECT withdrawal_payout_command(%L,%L,4,''confirm'',NULL,NULL,NULL,NULL,NULL)',maker,w),'42501');
 PERFORM pg_temp.refused('sender stored as confirmer',format('UPDATE withdrawal_payouts SET confirmed_by=%L,confirmed_at=now() WHERE withdrawal_id=%L',maker,w),'23514');
 UPDATE system_settings SET value='false' WHERE key='finance.manual_bank_enabled';
 PERFORM pg_temp.refused('confirm while off',format('SELECT withdrawal_payout_command(%L,%L,4,''confirm'',NULL,NULL,NULL,NULL,NULL)',checker,w),'55000');
 PERFORM pg_temp.refused('failure report while off',format('SELECT withdrawal_payout_command(%L,%L,4,''failed'',NULL,NULL,NULL,''x'',NULL)',maker,w),'55000');
 UPDATE system_settings SET value='true' WHERE key='finance.manual_bank_enabled';
 PERFORM withdrawal_payout_command(maker,w,4,'failed',NULL,NULL,NULL,'returned',NULL);
 UPDATE system_settings SET value='false' WHERE key='finance.manual_bank_enabled';
 PERFORM pg_temp.refused('dismissal while off',format('SELECT withdrawal_payout_command(%L,%L,5,''dismiss_failure'',NULL,NULL,NULL,''x'',NULL)',checker,w),'55000');
 UPDATE system_settings SET value='true' WHERE key='finance.manual_bank_enabled';
 PERFORM withdrawal_payout_command(checker,w,5,'confirm',NULL,NULL,NULL,NULL,NULL);
 PERFORM pg_temp.assert_books('failed payout');

 -- MB-43 (payout): refused at confirmation as paid.
 PERFORM withdrawal_payout_command(maker,w2,2,'claim',NULL,NULL,NULL,NULL,NULL);
 proof:=(withdrawal_payout_upload_proof(maker,w2,'t.pdf','application/pdf',10,repeat('6',64),'ac-t','k')->>'documentVersionId')::uuid;
 PERFORM withdrawal_payout_command(maker,w2,3,'sent','OUT-B',current_date,proof,NULL,NULL);
 FOREACH block IN ARRAY blocks LOOP
  IF block='restricted' THEN INSERT INTO party_restrictions(party_id,restriction_type,reason,effective_from,imposed_by) VALUES(party,'wallet_hold','synthetic',now(),owner) RETURNING party_restrictions.id INTO restriction; expected:='party_restricted';
  ELSIF block='unapproved' THEN UPDATE parties SET kyc_status='pending' WHERE parties.id=party; expected:='party_not_eligible';
  ELSE INSERT INTO country_restrictions(country_id,restriction_type,reason,effective_from,created_by) VALUES(country,'banking','synthetic',now(),owner) RETURNING country_restrictions.id INTO restriction; expected:='bank_country_restricted'; END IF;
  PERFORM pg_temp.refused(block||' at paid confirmation',format('SELECT withdrawal_payout_command(%L,%L,4,''confirm'',NULL,NULL,NULL,NULL,NULL)',checker,w2),'23514',expected);
  IF block='restricted' THEN UPDATE party_restrictions SET released_at=now(),released_by=owner,release_reason='synthetic' WHERE party_restrictions.id=restriction;
  ELSIF block='unapproved' THEN UPDATE parties SET kyc_status='approved' WHERE parties.id=party;
  ELSE UPDATE country_restrictions SET revoked_at=now(),revoked_by=owner WHERE country_restrictions.id=restriction; END IF;
 END LOOP;
 PERFORM withdrawal_payout_command(checker,w2,4,'confirm',NULL,NULL,NULL,NULL,NULL);
 PERFORM pg_temp.assert_books('paid');

 -- MB-45: a completed reversal. 2 synthetic receipts + 5000 Top-up - 500 paid = 4502 left, too little to reverse.
 rev:=(manual_topup_reversal_request(maker,top,'synthetic',NULL)->>'id')::uuid;
 PERFORM pg_temp.refused('reversal of spent money',format('SELECT manual_topup_reversal_decide(%L,%L,1,''approve'',NULL,NULL)',checker,rev),'23514','insufficient_wallet_funds');
 journal:=ledger_post('synthetic_receipt','ac-refill',jsonb_build_array(jsonb_build_object('account_id',external,'amount_cents','-498'),jsonb_build_object('account_id',wallet,'amount_cents','498')));
 PERFORM manual_topup_reversal_decide(checker,rev,1,'approve',NULL,NULL);
 PERFORM pg_temp.assert_books('reversed');
 IF (SELECT b.balance_cents FROM ledger_balances b WHERE b.account_id=wallet)<>0 THEN RAISE EXCEPTION 'wallet not zero'; END IF;
END $$;
ROLLBACK;
