BEGIN;
SET LOCAL search_path=public,pg_catalog;
DO $$
DECLARE own uuid; fin uuid; u uuid; p uuid; country uuid; b uuid; w uuid; ext uuid; x jsonb; rid uuid; denied boolean; claimed record; event_count integer;
BEGIN
 SELECT id INTO country FROM countries WHERE iso2='IN';
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','test','staff','active') RETURNING id INTO own;
 INSERT INTO user_roles(user_id,role_id) SELECT own,id FROM roles WHERE code='owner';
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','test','staff','active') RETURNING id INTO fin;
 INSERT INTO user_roles(user_id,role_id) SELECT fin,id FROM roles WHERE code='finance';
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','test','customer','active') RETURNING id INTO u;
 INSERT INTO parties(user_id,party_number,first_name,display_name,date_of_birth,nationality_id,residence_country_id,status,kyc_status,kyc_verified_at) VALUES(u,left(uuidv7()::text,30),'Test','Withdrawal','1990-01-01',country,country,'active','approved',now()) RETURNING id INTO p;
 INSERT INTO party_roles(party_id,role_code,status,approved_by,approved_at) VALUES(p,'investor','active',own,now());
 INSERT INTO party_bank_accounts(party_id,bank_name,bank_country_id,account_holder_name,account_number_encrypted,account_fingerprint,encryption_key_id,verification_status,verified_by,verified_at) VALUES(p,'Synthetic Bank',country,'Synthetic',decode('abcd','hex'),'synthetic','test','verified',own,now()) RETURNING id INTO b;
 SELECT id INTO w FROM ledger_accounts WHERE party_id=p AND kind='wallet';
 SELECT id INTO ext FROM ledger_accounts WHERE code='external:clearing';
 PERFORM ledger_post('synthetic_test_credit','test:'||uuidv7(),jsonb_build_array(jsonb_build_object('account_id',ext,'amount_cents','-1000000'),jsonb_build_object('account_id',w,'amount_cents','1000000')));
 denied:=false; BEGIN PERFORM withdrawal_request(u,b,1000000,'test'); EXCEPTION WHEN object_not_in_prerequisite_state THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'closed gate accepted'; END IF;
 UPDATE system_settings SET value='true'::jsonb WHERE key='finance.withdrawal_requests_enabled';
 x:=withdrawal_request(u,b,1000000,'test'); rid:=(x->>'id')::uuid;
 IF x->>'ownerApprovalRequired'<>'true' OR (SELECT balance_cents FROM ledger_balances WHERE account_id=w)<>0 THEN RAISE EXCEPTION 'hold failed'; END IF;
 IF withdrawal_request(u,b,1000000,'test')->>'replayed'<>'true' THEN RAISE EXCEPTION 'replay failed'; END IF;
 denied:=false; BEGIN PERFORM withdrawal_request(u,b,1,'overspend'); EXCEPTION WHEN raise_exception THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'overspend accepted'; END IF;
 x:=withdrawal_decide(fin,rid,1,'finance_approve','Synthetic finance');
 IF x->>'status'<>'review' THEN RAISE EXCEPTION 'threshold failed'; END IF;
 denied:=false; BEGIN PERFORM withdrawal_decide(fin,rid,2,'owner_approve','Denied'); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'finance self owner approval accepted'; END IF;
 x:=withdrawal_decide(own,rid,2,'owner_approve','Synthetic owner');
 IF x->>'status'<>'approved' THEN RAISE EXCEPTION 'owner approval failed'; END IF;
 x:=withdrawal_decide(own,rid,3,'reject','Synthetic release');
 IF x->>'status'<>'rejected' OR (SELECT balance_cents FROM ledger_balances WHERE account_id=w)<>1000000 THEN RAISE EXCEPTION 'release failed'; END IF;
 -- The actual withdrawal commands emitted one in-app domain notice per transition.
 SELECT count(*) INTO event_count FROM public.outbox_events e WHERE e.aggregate_id=rid AND e.aggregate_type='withdrawal' AND e.event_type IN ('withdrawal.pending','withdrawal.review','withdrawal.approved','withdrawal.rejected');
 IF event_count<>4 OR (SELECT count(DISTINCT e.event_type) FROM public.outbox_events e WHERE e.aggregate_id=rid AND e.aggregate_type='withdrawal')<>4 THEN RAISE EXCEPTION 'withdrawal notices missing or duplicated'; END IF;
 FOR i IN 1..4 LOOP
  SELECT * INTO claimed FROM public.outbox_claim_domain_notice(60);
  IF claimed.id IS NULL OR NOT EXISTS(SELECT 1 FROM public.outbox_events e WHERE e.id=claimed.id AND e.aggregate_id=rid) THEN RAISE EXCEPTION 'wrong domain notice claim'; END IF;
  IF NOT public.outbox_dispatch_domain_notice(claimed.id,claimed.lease_token) THEN RAISE EXCEPTION 'domain notice dispatch failed'; END IF;
  IF public.outbox_dispatch_domain_notice(claimed.id,claimed.lease_token) THEN RAISE EXCEPTION 'completed lease dispatched again'; END IF;
  IF NOT EXISTS(SELECT 1 FROM public.notifications n JOIN public.outbox_events e ON n.dedupe_key='outbox-domain:'||e.id::text WHERE e.id=claimed.id AND e.status='published' AND n.recipient_user_id=u AND n.channel='in_app' AND n.status='delivered' AND n.template_code=e.event_type AND n.payload=jsonb_build_object('entityId',rid,'eventId',e.id,'version',(e.payload->>'version')::integer)) THEN RAISE EXCEPTION 'notification recipient, payload or status mismatch'; END IF;
 END LOOP;
 IF (SELECT count(*) FROM public.notifications n JOIN public.outbox_events e ON n.dedupe_key='outbox-domain:'||e.id::text WHERE e.aggregate_id=rid AND e.aggregate_type='withdrawal')<>4 THEN RAISE EXCEPTION 'duplicate or missing notifications'; END IF;
END $$;
SET CONSTRAINTS ALL IMMEDIATE;
ROLLBACK;
