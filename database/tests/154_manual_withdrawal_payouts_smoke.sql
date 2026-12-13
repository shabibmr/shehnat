\set ON_ERROR_STOP on
BEGIN;
SET LOCAL search_path=public,pg_catalog;
DO $$
DECLARE u_party uuid; party uuid; maker uuid; checker uuid; owner uuid; country uuid; bank uuid; wallet uuid; hold uuid; external uuid;
 first uuid; second uuid; proof uuid; proof2 uuid; balance numeric;
BEGIN
 SELECT c.id INTO country FROM countries c WHERE c.iso2='IN';
 INSERT INTO users(email,password_hash,account_type,status) VALUES('wp-party@example.invalid','synthetic','customer','active') RETURNING users.id INTO u_party;
 INSERT INTO users(email,password_hash,account_type,status) VALUES('wp-maker@example.invalid','synthetic','staff','active') RETURNING users.id INTO maker;
 INSERT INTO users(email,password_hash,account_type,status) VALUES('wp-checker@example.invalid','synthetic','staff','active') RETURNING users.id INTO checker;
 INSERT INTO users(email,password_hash,account_type,status) VALUES('wp-owner@example.invalid','synthetic','staff','active') RETURNING users.id INTO owner;
 INSERT INTO user_roles(user_id,role_id) SELECT maker,ro.id FROM roles ro WHERE ro.code='finance';
 INSERT INTO user_roles(user_id,role_id) SELECT checker,ro.id FROM roles ro WHERE ro.code='finance';
 INSERT INTO user_roles(user_id,role_id) SELECT owner,ro.id FROM roles ro WHERE ro.code='owner';
 INSERT INTO parties(user_id,party_number,display_name,first_name,last_name,status,kyc_status,date_of_birth,nationality_id,residence_country_id,kyc_verified_at)
 VALUES(u_party,'WP-1','Payout Party','Payout','Party','active','approved','1990-01-01',country,country,now()) RETURNING parties.id INTO party;
 INSERT INTO party_roles(party_id,role_code,status,approved_by,approved_at) VALUES(party,'investor','active',owner,now());
 INSERT INTO party_bank_accounts(party_id,bank_country_id,bank_name,account_holder_name,account_number_encrypted,account_fingerprint,account_last_four,encryption_key_id,verification_status,verified_by,verified_at)
 VALUES(party,country,'Synthetic Bank','Payout Party','\x01',repeat('a',64),'3456','synthetic','verified',owner,now()) RETURNING party_bank_accounts.id INTO bank;
 wallet:=ensure_party_wallet(party);
 SELECT a.id INTO external FROM ledger_accounts a WHERE a.code='external:clearing';
 PERFORM ledger_post('synthetic_seed','wp-seed',jsonb_build_array(jsonb_build_object('account_id',external,'amount_cents','-1000'),jsonb_build_object('account_id',wallet,'amount_cents','1000')));
 UPDATE system_settings SET value='true' WHERE key='finance.withdrawal_requests_enabled';
 first:=(withdrawal_request(u_party,bank,400,'wp-1')->>'id')::uuid;
 second:=(withdrawal_request(u_party,bank,300,'wp-2')->>'id')::uuid;
 PERFORM withdrawal_decide(maker,first,1,'finance_approve','ok');
 PERFORM withdrawal_decide(maker,second,1,'finance_approve','ok');

 -- Money out needs both switches.
 BEGIN PERFORM withdrawal_payout_upload_proof(maker,first,'a.pdf','application/pdf',10,repeat('a',64),'wp-off','k');
  RAISE EXCEPTION 'accepted while off'; EXCEPTION WHEN object_not_in_prerequisite_state THEN NULL; END;
 UPDATE system_settings SET value='true' WHERE key='finance.manual_bank_enabled';

 -- Claim first: it blocks rejection, and only the claimant records the transfer.
 BEGIN PERFORM withdrawal_payout_command(maker,first,2,'sent','OUT-1',current_date,proof,NULL,NULL);
  RAISE EXCEPTION 'sent without claim'; EXCEPTION WHEN serialization_failure THEN NULL; END;
 PERFORM withdrawal_payout_command(maker,first,2,'claim',NULL,NULL,NULL,NULL,NULL);
 proof:=(withdrawal_payout_upload_proof(maker,first,'a.pdf','application/pdf',10,repeat('a',64),'wp-p1','k')->>'documentVersionId')::uuid;
 IF NOT (withdrawal_payout_command(maker,first,2,'claim',NULL,NULL,NULL,NULL,NULL)->>'replayed')::boolean THEN RAISE EXCEPTION 'claim replay'; END IF;
 BEGIN PERFORM withdrawal_decide(owner,first,3,'reject','too late');
  RAISE EXCEPTION 'rejected while claimed'; EXCEPTION WHEN serialization_failure THEN NULL; END;
 BEGIN PERFORM withdrawal_payout_command(checker,first,3,'release',NULL,NULL,NULL,'not mine',NULL);
  RAISE EXCEPTION 'released by another'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 PERFORM withdrawal_payout_command(owner,first,3,'release',NULL,NULL,NULL,'claimant away',NULL);
 IF (SELECT status FROM withdrawals WHERE id=first)<>'approved' THEN RAISE EXCEPTION 'not released'; END IF;
 PERFORM withdrawal_payout_command(maker,first,4,'claim',NULL,NULL,NULL,NULL,NULL);
 BEGIN PERFORM withdrawal_payout_command(checker,first,5,'sent','OUT-1',current_date,proof,NULL,NULL);
  RAISE EXCEPTION 'sent by another'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;

 -- Paid: sent by the claimant, confirmed by another.
 IF withdrawal_payout_command(maker,first,5,'sent','OUT-1',current_date,proof,NULL,NULL)->>'status'<>'processing' THEN RAISE EXCEPTION 'not processing'; END IF;
 IF NOT (withdrawal_payout_command(maker,first,5,'sent','OUT-1',current_date,proof,NULL,NULL)->>'replayed')::boolean THEN RAISE EXCEPTION 'sent replay'; END IF;
 BEGIN PERFORM withdrawal_payout_command(maker,first,6,'release',NULL,NULL,NULL,'x',NULL);
  RAISE EXCEPTION 'released after sent'; EXCEPTION WHEN serialization_failure THEN NULL; END;
 BEGIN DELETE FROM withdrawal_payouts WHERE withdrawal_id=first;
  RAISE EXCEPTION 'sent record deleted'; EXCEPTION WHEN check_violation THEN NULL; END;
 BEGIN PERFORM withdrawal_payout_command(maker,first,6,'confirm',NULL,NULL,NULL,NULL,NULL);
  RAISE EXCEPTION 'sender confirmed'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 BEGIN UPDATE withdrawal_payouts SET confirmed_by=maker,confirmed_at=now() WHERE withdrawal_id=first;
  RAISE EXCEPTION 'sender stored as confirmer'; EXCEPTION WHEN check_violation THEN NULL; END;
 BEGIN UPDATE withdrawals SET status='paid',version=version+1 WHERE id=first;
  RAISE EXCEPTION 'paid without confirmation'; EXCEPTION WHEN raise_exception THEN IF sqlerrm NOT IN ('withdrawal hold mismatch','payout record mismatch') THEN RAISE; END IF; END;
 PERFORM withdrawal_payout_command(checker,first,6,'confirm',NULL,NULL,NULL,NULL,NULL);
 IF NOT (withdrawal_payout_command(checker,first,6,'confirm',NULL,NULL,NULL,NULL,NULL)->>'replayed')::boolean THEN RAISE EXCEPTION 'confirm replay'; END IF;
 IF (SELECT status FROM withdrawals WHERE id=first)<>'paid' THEN RAISE EXCEPTION 'not paid'; END IF;
 IF (SELECT h.status FROM fund_holds h JOIN withdrawals w ON w.fund_hold_id=h.id WHERE w.id=first)<>'consumed' THEN RAISE EXCEPTION 'hold not consumed'; END IF;

 -- Failed: a mistaken report can be dismissed; a confirmed one returns the money.
 PERFORM withdrawal_payout_command(maker,second,2,'claim',NULL,NULL,NULL,NULL,NULL);
 proof2:=(withdrawal_payout_upload_proof(maker,second,'b.pdf','application/pdf',10,repeat('b',64),'wp-p2','k')->>'documentVersionId')::uuid;
 BEGIN PERFORM withdrawal_payout_command(maker,second,3,'sent','out-1',current_date,proof2,NULL,NULL);
  RAISE EXCEPTION 'reused bank reference'; EXCEPTION WHEN unique_violation THEN NULL; END;
 -- A restriction imposed after the claim does not stop the transfer being recorded, but stops 'paid'.
 INSERT INTO party_restrictions(party_id,restriction_type,reason,effective_from,imposed_by) VALUES(party,'withdrawal_block','synthetic',now(),owner);
 PERFORM withdrawal_payout_command(maker,second,3,'sent','OUT-2',current_date,proof2,NULL,NULL);
 BEGIN PERFORM withdrawal_payout_command(checker,second,4,'confirm',NULL,NULL,NULL,NULL,NULL);
  RAISE EXCEPTION 'paid while restricted'; EXCEPTION WHEN check_violation THEN NULL; END;
 PERFORM withdrawal_payout_command(maker,second,4,'failed',NULL,NULL,NULL,'bank returned it',NULL);
 BEGIN PERFORM withdrawal_payout_command(maker,second,5,'confirm',NULL,NULL,NULL,NULL,NULL);
  RAISE EXCEPTION 'reporter confirmed failure'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 PERFORM withdrawal_payout_command(checker,second,5,'dismiss_failure',NULL,NULL,NULL,'bank says it arrived',NULL);
 PERFORM withdrawal_payout_command(checker,second,6,'failed',NULL,NULL,NULL,'returned after all',NULL);
 PERFORM withdrawal_payout_command(maker,second,7,'confirm',NULL,NULL,NULL,NULL,NULL);
 IF (SELECT status FROM withdrawals WHERE id=second)<>'failed' THEN RAISE EXCEPTION 'not failed'; END IF;

 SELECT balance_cents INTO balance FROM ledger_balances WHERE account_id=wallet;
 IF balance<>600 THEN RAISE EXCEPTION 'wallet % (expected 600: 1000 less the 400 paid)',balance; END IF;
 SELECT coalesce(sum(b.balance_cents),0) INTO balance FROM ledger_balances b JOIN ledger_accounts a ON a.id=b.account_id WHERE a.party_id=party AND a.kind='withdrawal_hold';
 IF balance<>0 THEN RAISE EXCEPTION 'hold left %',balance; END IF;
 SELECT sum(e.amount_cents) INTO balance FROM ledger_entries e;
 IF balance<>0 THEN RAISE EXCEPTION 'ledger does not sum to zero'; END IF;
 BEGIN UPDATE withdrawal_payouts SET bank_reference='changed' WHERE withdrawal_id=first;
  RAISE EXCEPTION 'confirmed payout edited'; EXCEPTION WHEN check_violation THEN NULL; END;
END $$;
ROLLBACK;
