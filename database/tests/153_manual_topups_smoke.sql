\set ON_ERROR_STOP on
BEGIN;
SET LOCAL search_path=public,pg_catalog;
DO $$
DECLARE u_party uuid; party uuid; maker uuid; checker uuid; owner uuid; outsider uuid; country uuid; proof uuid; proof2 uuid;
 r jsonb; id uuid; big uuid; wallet uuid; balance numeric; n int;
BEGIN
 SELECT c.id INTO country FROM countries c WHERE c.iso2='IN';
 INSERT INTO users(email,password_hash,account_type,status) VALUES('mt-party@example.invalid','synthetic','customer','active') RETURNING users.id INTO u_party;
 INSERT INTO users(email,password_hash,account_type,status) VALUES('mt-maker@example.invalid','synthetic','staff','active') RETURNING users.id INTO maker;
 INSERT INTO users(email,password_hash,account_type,status) VALUES('mt-checker@example.invalid','synthetic','staff','active') RETURNING users.id INTO checker;
 INSERT INTO users(email,password_hash,account_type,status) VALUES('mt-owner@example.invalid','synthetic','staff','active') RETURNING users.id INTO owner;
 INSERT INTO users(email,password_hash,account_type,status) VALUES('mt-reviewer@example.invalid','synthetic','staff','active') RETURNING users.id INTO outsider;
 INSERT INTO user_roles(user_id,role_id) SELECT maker,ro.id FROM roles ro WHERE ro.code='finance';
 INSERT INTO user_roles(user_id,role_id) SELECT checker,ro.id FROM roles ro WHERE ro.code='finance';
 INSERT INTO user_roles(user_id,role_id) SELECT owner,ro.id FROM roles ro WHERE ro.code='owner';
 INSERT INTO user_roles(user_id,role_id) SELECT outsider,ro.id FROM roles ro WHERE ro.code='reviewer';
 INSERT INTO parties(user_id,party_number,display_name,first_name,last_name,status,kyc_status,date_of_birth,nationality_id,residence_country_id,kyc_verified_at)
 VALUES(u_party,'MT-1','Manual Top Party','Manual','Party','active','approved','1990-01-01',country,country,now()) RETURNING parties.id INTO party;
 INSERT INTO party_roles(party_id,role_code,status,approved_by,approved_at) VALUES(party,'investor','active',owner,now());
 INSERT INTO sale_receiving_accounts(account_ref) VALUES('MT-ACCOUNT');

 BEGIN PERFORM manual_topup_upload_proof(maker,party,'a.pdf','application/pdf',10,repeat('a',64),'mt-off','k');
  RAISE EXCEPTION 'accepted while off'; EXCEPTION WHEN object_not_in_prerequisite_state THEN NULL; END;
 UPDATE system_settings SET value='true' WHERE key='finance.manual_bank_enabled';
 proof:=(manual_topup_upload_proof(maker,party,'a.pdf','application/pdf',10,repeat('a',64),'mt-1','k')->>'documentVersionId')::uuid;
 proof2:=(manual_topup_upload_proof(maker,party,'b.pdf','application/pdf',10,repeat('b',64),'mt-2','k')->>'documentVersionId')::uuid;
 BEGIN PERFORM manual_topup_record(outsider,party,500,'MT-ACCOUNT','REF-1','Manual Party',current_date,proof,'key-0',NULL);
  RAISE EXCEPTION 'reviewer recorded'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 r:=manual_topup_record(maker,party,500,'MT-ACCOUNT','REF-1','Manual Party',current_date,proof,'key-1',NULL); id:=(r->>'id')::uuid;
 IF NOT (manual_topup_record(maker,party,500,'MT-ACCOUNT','REF-1','Manual Party',current_date,proof,'key-1',NULL)->>'replayed')::boolean THEN RAISE EXCEPTION 'replay'; END IF;
 BEGIN PERFORM manual_topup_record(maker,party,500,'MT-ACCOUNT',' ref-1 ','Manual Party',current_date,proof2,'key-2',NULL);
  RAISE EXCEPTION 'duplicate reference recorded'; EXCEPTION WHEN unique_violation THEN NULL; END;

 BEGIN PERFORM manual_topup_decide(maker,id,1,'approve',NULL,NULL,true);
  RAISE EXCEPTION 'recorder approved'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 -- Even a direct write cannot name the recorder as approver.
 BEGIN UPDATE manual_topups SET status='rejected',version=2,decided_by=maker,decided_at=now() WHERE manual_topups.id=(r->>'id')::uuid;
  RAISE EXCEPTION 'recorder stored as decider'; EXCEPTION WHEN check_violation THEN NULL; END;
 -- Nor can a credited payment be written without an approved entry.
 BEGIN INSERT INTO payment_requests(party_id,provider_code,merchant_reference,amount_cents,status) VALUES(party,'manual_bank','manual_bank:'||id,500,'credited');
  RAISE EXCEPTION 'credit without approval'; EXCEPTION WHEN raise_exception THEN IF sqlerrm<>'payment credit adapter not enabled' THEN RAISE; END IF; END;

 IF manual_topup_decide(checker,id,1,'approve',NULL,NULL,true)->>'status'<>'approved' THEN RAISE EXCEPTION 'not approved'; END IF;
 IF NOT (manual_topup_decide(checker,id,1,'approve',NULL,NULL,true)->>'replayed')::boolean THEN RAISE EXCEPTION 'approve replay'; END IF;
 SELECT a.id INTO wallet FROM ledger_accounts a WHERE a.party_id=party AND a.kind='wallet';
 SELECT balance_cents INTO balance FROM ledger_balances WHERE account_id=wallet;
 IF balance<>500 THEN RAISE EXCEPTION 'wallet % after approval',balance; END IF;
 SELECT count(*) INTO n FROM external_incoming_payment_claims WHERE account_namespace='MT-ACCOUNT' AND normalized_reference='ref-1' AND source_kind='wallet_topup';
 IF n<>1 THEN RAISE EXCEPTION 'reference not claimed'; END IF;
 BEGIN PERFORM manual_topup_record(maker,party,500,'MT-ACCOUNT','Ref-1','Manual Party',current_date,proof2,'key-3',NULL);
  RAISE EXCEPTION 'claimed reference recorded'; EXCEPTION WHEN unique_violation THEN NULL; END;

 -- USD 10,000 and above needs the owner.
 big:=(manual_topup_record(maker,party,1000000,'MT-ACCOUNT','REF-BIG','Manual Party',current_date,proof2,'key-4',NULL)->>'id')::uuid;
 BEGIN PERFORM manual_topup_decide(checker,big,1,'approve',NULL,NULL,true);
  RAISE EXCEPTION 'finance approved large'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 INSERT INTO party_restrictions(party_id,restriction_type,reason,effective_from,imposed_by) VALUES(party,'deposit_block','synthetic',now(),owner);
 BEGIN PERFORM manual_topup_decide(owner,big,1,'approve',NULL,NULL,true);
  RAISE EXCEPTION 'restricted party credited'; EXCEPTION WHEN check_violation THEN NULL; END;
 UPDATE party_restrictions SET released_at=now(),released_by=owner,release_reason='synthetic' WHERE party_id=party;
 PERFORM manual_topup_decide(owner,big,1,'approve','checked statement',NULL,true);
 SELECT balance_cents INTO balance FROM ledger_balances WHERE account_id=wallet;
 IF balance<>1000500 THEN RAISE EXCEPTION 'wallet % after owner approval',balance; END IF;
 SELECT sum(e.amount_cents) INTO balance FROM ledger_entries e;
 IF balance<>0 THEN RAISE EXCEPTION 'ledger does not sum to zero'; END IF;
 BEGIN UPDATE manual_topups SET amount_cents=1 WHERE manual_topups.id=big;
  RAISE EXCEPTION 'posted entry edited'; EXCEPTION WHEN check_violation THEN NULL; END;
END $$;
ROLLBACK;
