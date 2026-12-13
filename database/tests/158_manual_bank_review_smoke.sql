\set ON_ERROR_STOP on
-- Issue #136 regressions for the manual bank route (ADR 0025).
BEGIN;
SET LOCAL search_path=public,pg_catalog;
DO $$
DECLARE u_party uuid; party uuid; maker uuid; checker uuid; owner uuid; country uuid; bank uuid; wallet uuid; external uuid;
 top uuid; again uuid; rev uuid; proof uuid; w uuid; payout_proof uuid; n integer; e record; j jsonb;
BEGIN
 SELECT c.id INTO country FROM countries c WHERE c.iso2='IN';
 INSERT INTO users(email,password_hash,account_type,status) VALUES('rg-party@example.invalid','synthetic','customer','active') RETURNING users.id INTO u_party;
 INSERT INTO users(email,password_hash,account_type,status) VALUES('rg-maker@example.invalid','synthetic','staff','active') RETURNING users.id INTO maker;
 INSERT INTO users(email,password_hash,account_type,status) VALUES('rg-checker@example.invalid','synthetic','staff','active') RETURNING users.id INTO checker;
 INSERT INTO users(email,password_hash,account_type,status) VALUES('rg-owner@example.invalid','synthetic','staff','active') RETURNING users.id INTO owner;
 INSERT INTO user_roles(user_id,role_id) SELECT maker,ro.id FROM roles ro WHERE ro.code='finance';
 INSERT INTO user_roles(user_id,role_id) SELECT checker,ro.id FROM roles ro WHERE ro.code='finance';
 INSERT INTO user_roles(user_id,role_id) SELECT owner,ro.id FROM roles ro WHERE ro.code='owner';
 INSERT INTO parties(user_id,party_number,display_name,first_name,last_name,status,kyc_status,date_of_birth,nationality_id,residence_country_id,kyc_verified_at)
 VALUES(u_party,'RG-1','Review Party','Review','Party','active','approved','1990-01-01',country,country,now()) RETURNING parties.id INTO party;
 INSERT INTO party_roles(party_id,role_code,status,approved_by,approved_at) VALUES(party,'investor','active',owner,now());
 INSERT INTO party_bank_accounts(party_id,bank_country_id,bank_name,account_holder_name,account_number_encrypted,account_fingerprint,account_last_four,encryption_key_id,verification_status,verified_by,verified_at)
 VALUES(party,country,'Synthetic Bank','Review Party','\x01',repeat('9',64),'3456','synthetic','verified',owner,now()) RETURNING party_bank_accounts.id INTO bank;
 PERFORM operator_receiving_account(owner,'RG-ACCOUNT',true,'synthetic');
 IF EXISTS(SELECT 1 FROM audit_logs WHERE action='receiving_account.register' AND (details ? 'accountRef' OR entity_id IS NULL)) THEN RAISE EXCEPTION 'account reference in audit'; END IF;
 UPDATE system_settings SET value='true' WHERE key IN ('finance.manual_bank_enabled','finance.withdrawal_requests_enabled');
 wallet:=ensure_party_wallet(party);
 SELECT a.id INTO external FROM ledger_accounts a WHERE a.code='external:clearing';

 -- Gap 4: approval needs the recorded payer confirmation, and no older form remains.
 IF to_regprocedure('public.manual_topup_decide(uuid,uuid,integer,text,text,text)') IS NOT NULL THEN RAISE EXCEPTION 'unconfirmed approval still callable'; END IF;
 proof:=(manual_topup_upload_proof(maker,party,'a.pdf','application/pdf',10,repeat('a',64),'rg-p1','k')->>'documentVersionId')::uuid;
 top:=(manual_topup_record(maker,party,500,'RG-ACCOUNT','RG-REF','Review Party',current_date,proof,'rg-1',NULL)->>'id')::uuid;
 BEGIN PERFORM manual_topup_decide(checker,top,1,'approve',NULL,NULL,false);
  RAISE EXCEPTION 'approved without confirmation'; EXCEPTION WHEN check_violation THEN IF sqlerrm<>'payer_confirmation_required' THEN RAISE; END IF; END;
 BEGIN UPDATE manual_topups SET status='approved',version=2,decided_by=checker,decided_at=now(),ledger_transaction_id=(SELECT t.id FROM ledger_transactions t LIMIT 1) WHERE manual_topups.id=top;
  RAISE EXCEPTION 'approved by direct write without confirmation'; EXCEPTION WHEN check_violation THEN NULL; END;
 PERFORM manual_topup_decide(checker,top,1,'approve',NULL,NULL,true);
 IF NOT (SELECT payer_name_confirmed FROM manual_topups WHERE manual_topups.id=top) THEN RAISE EXCEPTION 'confirmation not stored'; END IF;
 IF (SELECT updated_at<recorded_at FROM manual_topups WHERE manual_topups.id=top) THEN RAISE EXCEPTION 'updated_at'; END IF;

 -- Gap 5: a short Wallet is visible on the shared reversal list.
 rev:=(manual_topup_reversal_request(maker,top,'wrong',NULL)->>'id')::uuid;
 PERFORM ledger_post('synthetic_spend','rg-spend',jsonb_build_array(jsonb_build_object('account_id',wallet,'amount_cents','-1'),jsonb_build_object('account_id',external,'amount_cents','1')));
 IF NOT (SELECT (x->>'insufficientFunds')::boolean FROM jsonb_array_elements(manual_topup_reversal_list(owner)->'items') x WHERE x->>'id'=rev::text) THEN RAISE EXCEPTION 'shortfall not listed'; END IF;
 PERFORM ledger_post('synthetic_return','rg-return',jsonb_build_array(jsonb_build_object('account_id',external,'amount_cents','-1'),jsonb_build_object('account_id',wallet,'amount_cents','1')));
 PERFORM manual_topup_reversal_decide(checker,rev,1,'approve',NULL,NULL);

 -- Gap 2: the live re-credit is named in the registry.
 proof:=(manual_topup_upload_proof(maker,party,'b.pdf','application/pdf',10,repeat('b',64),'rg-p2','k')->>'documentVersionId')::uuid;
 again:=(manual_topup_record(maker,party,500,'RG-ACCOUNT','RG-REF','Review Party',current_date,proof,'rg-2',NULL)->>'id')::uuid;
 PERFORM manual_topup_decide(checker,again,1,'approve',NULL,NULL,true);
 SELECT count(*) INTO n FROM external_incoming_payment_recredits r JOIN payment_transactions p ON p.id=r.source_id
  WHERE p.provider_transaction_ref=again::text AND r.journal_id=p.ledger_transaction_id AND r.account_namespace='RG-ACCOUNT' AND r.normalized_reference='rg-ref';
 IF n<>1 THEN RAISE EXCEPTION 're-credit not registered'; END IF;

 -- Gap 3: releasing a claim does not announce a second approval.
 w:=(withdrawal_request(u_party,bank,300,'rg-w')->>'id')::uuid;
 PERFORM withdrawal_decide(maker,w,1,'finance_approve','ok');
 PERFORM withdrawal_payout_command(maker,w,2,'claim',NULL,NULL,NULL,NULL,NULL);
 PERFORM withdrawal_payout_command(maker,w,3,'release',NULL,NULL,NULL,'not sent',NULL);
 SELECT count(*) INTO n FROM outbox_events WHERE aggregate_id=w AND event_type='withdrawal.approved';
 IF n<>1 THEN RAISE EXCEPTION '% approved events',n; END IF;

 -- Gap 9: both versions of the sent details survive without being in the audit.
 PERFORM withdrawal_payout_command(maker,w,4,'claim',NULL,NULL,NULL,NULL,NULL);
 payout_proof:=(withdrawal_payout_upload_proof(maker,w,'s.pdf','application/pdf',10,repeat('c',64),'rg-s','k')->>'documentVersionId')::uuid;
 PERFORM withdrawal_payout_command(maker,w,5,'sent','RG-OUT-1',current_date,payout_proof,NULL,NULL);
 PERFORM withdrawal_payout_command(maker,w,6,'sent','RG-OUT-2',current_date,payout_proof,NULL,NULL);
 IF (SELECT string_agg(bank_reference,',' ORDER BY bank_reference) FROM withdrawal_payout_history WHERE withdrawal_id=w) IS DISTINCT FROM 'RG-OUT-1,RG-OUT-2' THEN RAISE EXCEPTION 'payout history'; END IF;
 IF EXISTS(SELECT 1 FROM audit_logs WHERE entity_id=w AND details ? 'bankReference') THEN RAISE EXCEPTION 'bank reference in audit'; END IF;
 -- Gap 10
 IF (SELECT version FROM withdrawal_payouts WHERE withdrawal_id=w)<>3 THEN RAISE EXCEPTION 'payout version'; END IF;

 -- Gap 8
 PERFORM withdrawal_payout_proof(checker,w,'rg-trace');
 PERFORM manual_topup_proof(checker,again,'rg-trace');
 SELECT count(*) INTO n FROM document_access_logs WHERE request_id='rg-trace' AND action='download';
 IF n<>2 THEN RAISE EXCEPTION 'access log %',n; END IF;

 -- Gap 6: only the owner dismisses, including the owner's own report; the sender still cannot confirm.
 PERFORM withdrawal_payout_command(owner,w,7,'failed',NULL,NULL,NULL,'bank returned it',NULL);
 IF (withdrawal_payout_detail(checker,w)->>'canDismissFailure')::boolean THEN RAISE EXCEPTION 'finance offered dismissal'; END IF;
 BEGIN PERFORM withdrawal_payout_command(checker,w,8,'dismiss_failure',NULL,NULL,NULL,'x',NULL);
  RAISE EXCEPTION 'finance dismissed'; EXCEPTION WHEN insufficient_privilege THEN IF sqlerrm<>'owner_required' THEN RAISE; END IF; END;
 IF NOT (withdrawal_payout_detail(owner,w)->>'canDismissFailure')::boolean THEN RAISE EXCEPTION 'owner not offered dismissal'; END IF;
 PERFORM withdrawal_payout_command(owner,w,8,'dismiss_failure',NULL,NULL,NULL,'reported in error',NULL);
 BEGIN PERFORM withdrawal_payout_command(maker,w,9,'confirm',NULL,NULL,NULL,NULL,NULL);
  RAISE EXCEPTION 'sender confirmed'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 PERFORM withdrawal_payout_command(checker,w,9,'confirm',NULL,NULL,NULL,NULL,NULL);

 -- Gap 3: money events go through the outbox, and the worker delivers each once.
 IF EXISTS(SELECT 1 FROM notifications WHERE recipient_user_id=u_party) THEN RAISE EXCEPTION 'notified outside the outbox'; END IF;
 FOR i IN 1..50 LOOP
  SELECT * INTO e FROM outbox_claim_domain_notice(60);
  EXIT WHEN e.id IS NULL;
  IF NOT outbox_dispatch_domain_notice(e.id,e.lease_token) THEN RAISE EXCEPTION 'dispatch failed'; END IF;
 END LOOP;
 SELECT jsonb_object_agg(q.template_code,q.c) INTO j FROM (SELECT template_code,count(*) c FROM notifications WHERE recipient_user_id=u_party GROUP BY 1) q;
 IF j IS DISTINCT FROM '{"wallet.topup_credited":2,"wallet.topup_reversed":1,"withdrawal.pending":1,"withdrawal.approved":1,"withdrawal.paid":1}'::jsonb
 THEN RAISE EXCEPTION 'notices %',j; END IF;
 IF EXISTS(SELECT 1 FROM jsonb_array_elements(outbox_queue_health()->'families') f WHERE f->>'family'='unhandled' AND f->>'backlog'<>'0') THEN RAISE EXCEPTION 'unhandled events'; END IF;
END $$;
ROLLBACK;
