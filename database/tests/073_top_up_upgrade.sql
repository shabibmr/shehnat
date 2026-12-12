-- Dedicated disposable upgrade database only; invoked by 073_top_up_upgrade.sh.
-- The baseline already contains every other migration, including 074–086.
SET search_path=public,pg_catalog;
DO $$
BEGIN
 IF to_regprocedure('public.investor_top_up_history(uuid)') IS NOT NULL THEN
   RAISE EXCEPTION '073 already present in upgrade baseline';
 END IF;
END $$;
CREATE TEMP TABLE upgrade_actors(actor uuid PRIMARY KEY, party uuid, label text UNIQUE NOT NULL);
DO $$
DECLARE a uuid; p uuid; other_party uuid; own_party uuid; r uuid; i integer;
BEGIN
 INSERT INTO users(email,password_hash,account_type,status)
 VALUES('topup-upgrade-owner@example.invalid','synthetic','customer','active') RETURNING id INTO a;
 INSERT INTO parties(user_id,party_number,first_name,display_name,status,kyc_status)
 VALUES(a,left(uuidv7()::text,30),'Synthetic','Owner','active','pending') RETURNING id INTO own_party;
 INSERT INTO upgrade_actors VALUES(a,own_party,'owner');
 INSERT INTO users(email,password_hash,account_type,status)
 VALUES('topup-upgrade-other@example.invalid','synthetic','customer','active') RETURNING id INTO a;
 INSERT INTO parties(user_id,party_number,first_name,display_name,status,kyc_status)
 VALUES(a,left(uuidv7()::text,30),'Synthetic','Other','active','pending') RETURNING id INTO other_party;
 INSERT INTO upgrade_actors VALUES(a,other_party,'other');
 INSERT INTO users(email,password_hash,account_type,status)
 VALUES('topup-upgrade-staff@example.invalid','synthetic','staff','active') RETURNING id INTO a;
 INSERT INTO upgrade_actors VALUES(a,NULL,'staff');
 INSERT INTO users(email,password_hash,account_type,status)
 VALUES('topup-upgrade-suspended@example.invalid','synthetic','customer','active') RETURNING id INTO a;
 INSERT INTO parties(user_id,party_number,first_name,display_name,status,kyc_status)
 VALUES(a,left(uuidv7()::text,30),'Synthetic','Suspended','active','pending') RETURNING id INTO p;
 UPDATE users SET status='suspended' WHERE id=a;
 INSERT INTO upgrade_actors VALUES(a,p,'suspended');
 FOR i IN 1..51 LOOP
   INSERT INTO payment_requests(party_id,provider_code,merchant_reference,amount_cents,status,created_at)
   VALUES(own_party,'synthetic-upgrade','synthetic-own-'||i,9007199254740993::bigint+i,'review',now()-i*interval '1 minute');
 END LOOP;
 INSERT INTO payment_requests(party_id,provider_code,merchant_reference,amount_cents,status)
 VALUES(other_party,'synthetic-upgrade','synthetic-other',12345,'pending') RETURNING id INTO r;
 INSERT INTO payment_transactions(payment_request_id,provider_code,provider_transaction_ref,amount_cents,status)
 VALUES(r,'synthetic-upgrade','synthetic-review',12345,'review');
END $$;
CREATE TEMP VIEW upgrade_financial_snapshot AS SELECT jsonb_build_object(
 'payment_requests',(SELECT jsonb_agg(to_jsonb(t) ORDER BY to_jsonb(t)::text) FROM payment_requests t),
 'payment_transactions',(SELECT jsonb_agg(to_jsonb(t) ORDER BY to_jsonb(t)::text) FROM payment_transactions t),
 'payment_webhook_events',(SELECT jsonb_agg(to_jsonb(t) ORDER BY to_jsonb(t)::text) FROM payment_webhook_events t),
 'ledger_accounts',(SELECT jsonb_agg(to_jsonb(t) ORDER BY to_jsonb(t)::text) FROM ledger_accounts t),
 'ledger_transactions',(SELECT jsonb_agg(to_jsonb(t) ORDER BY to_jsonb(t)::text) FROM ledger_transactions t),
 'ledger_entries',(SELECT jsonb_agg(to_jsonb(t) ORDER BY to_jsonb(t)::text) FROM ledger_entries t),
 'ledger_balances',(SELECT jsonb_agg(to_jsonb(t) ORDER BY to_jsonb(t)::text) FROM ledger_balances t),
 'system_settings',(SELECT jsonb_agg(to_jsonb(t) ORDER BY to_jsonb(t)::text) FROM system_settings t)
) AS state;
CREATE TEMP TABLE before_073 AS SELECT state FROM upgrade_financial_snapshot;
CREATE TEMP TABLE expected_073 AS
 SELECT label, actor, (SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.created_at DESC,q.id DESC),'[]'::jsonb)
 FROM (SELECT r.id,r.amount_cents::text,r.currency_code,r.status,r.created_at,r.expires_at
 FROM payment_requests r WHERE r.party_id=a.party ORDER BY r.created_at DESC,r.id DESC LIMIT 50) q) AS items
 FROM upgrade_actors a;
-- This is the actual unmodified migration; it owns its own transaction.
\i migrations/073_investor_top_up_history.sql
GRANT SELECT ON upgrade_actors,expected_073 TO shehnat_api_trade;
SET ROLE shehnat_api_trade;
DO $$
DECLARE f record; x jsonb;
BEGIN
 FOR f IN SELECT * FROM expected_073 WHERE label IN ('owner','other') LOOP
   x:=public.investor_top_up_history(f.actor);
   IF x->'items' IS DISTINCT FROM f.items OR x->>'currency' IS DISTINCT FROM 'USD'
      OR x->'initiationEnabled' IS DISTINCT FROM 'false'::jsonb
      OR x->>'unavailableReason' IS DISTINCT FROM 'payment_provider_not_configured'
      OR x->'hasMore' IS DISTINCT FROM to_jsonb(f.label='owner') THEN
     RAISE EXCEPTION 'upgrade history mismatch for %',f.label;
   END IF;
   IF EXISTS(SELECT 1 FROM jsonb_array_elements(x->'items') e WHERE jsonb_typeof(e->'amount_cents')<>'string'
      OR e ? 'merchant_reference' OR e ? 'provider_code' OR e ? 'party_id') THEN
     RAISE EXCEPTION 'non-exact amount or private field exposed';
   END IF;
 END LOOP;
 FOR f IN SELECT * FROM upgrade_actors WHERE label IN ('staff','suspended') LOOP
   BEGIN
     PERFORM public.investor_top_up_history(f.actor);
     RAISE EXCEPTION 'upgrade unauthorized history allowed: %',f.label;
   EXCEPTION WHEN insufficient_privilege THEN NULL;
   END;
 END LOOP;
END $$;
RESET ROLE;
DO $$
BEGIN
 IF (SELECT state FROM before_073) IS DISTINCT FROM (SELECT state FROM upgrade_financial_snapshot) THEN
   RAISE EXCEPTION 'migration or history changed existing financial data or settings';
 END IF;
 IF NOT has_function_privilege('shehnat_api_trade','public.investor_top_up_history(uuid)','EXECUTE')
    OR has_function_privilege('shehnat_api_onboarding','public.investor_top_up_history(uuid)','EXECUTE')
    OR has_table_privilege('shehnat_api_trade','public.payment_requests','INSERT,UPDATE,DELETE,TRUNCATE')
    OR has_table_privilege('shehnat_api_trade','public.payment_transactions','INSERT,UPDATE,DELETE,TRUNCATE')
    OR EXISTS(SELECT 1 FROM pg_proc p CROSS JOIN LATERAL aclexplode(coalesce(p.proacl,acldefault('f',p.proowner))) a
      WHERE p.oid='public.investor_top_up_history(uuid)'::regprocedure AND a.grantee=0 AND a.privilege_type='EXECUTE') THEN
   RAISE EXCEPTION 'migration introduced incorrect financial capabilities';
 END IF;
END $$;
