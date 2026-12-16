-- Dedicated disposable PostgreSQL 18 CI database only. Never use on deployed data.
SET search_path=public,pg_catalog;
DO $$ BEGIN
 IF current_database()<>'equity_upgrade_ci' OR to_regprocedure('public.investor_equity_statement(uuid,uuid)') IS NOT NULL THEN
  RAISE EXCEPTION 'incorrect disposable upgrade baseline';
 END IF;
END $$;
CREATE TEMP TABLE equity_fixture(label text PRIMARY KEY,actor uuid,party uuid,wallet uuid);
CREATE TEMP TABLE equity_expected(id uuid PRIMARY KEY,actor uuid,amount text,journal uuid);
BEGIN;
DO $$
DECLARE staffid uuid; a uuid; p uuid; w uuid; country uuid; dest uuid; fr uuid; cat uuid; external_id uuid;
 l uuid; lv uuid; sid uuid; sv uuid; j uuid; own_actor uuid; other_actor uuid; own_party uuid; other_party uuid;
 own_wallet uuid; other_wallet uuid; n integer; i integer; d uuid; amount bigint; own_total bigint;
 denied boolean;
BEGIN
 INSERT INTO users(email,password_hash,account_type,status) VALUES('equity-fixture-staff@example.invalid','synthetic','staff','active') RETURNING id INTO staffid;
 SELECT id INTO country FROM countries WHERE iso2='IN';
 SELECT id INTO dest FROM countries WHERE iso2='AE';
 SELECT id INTO fr FROM financial_rule_versions WHERE code='listing_settlement' AND revision=1;
 SELECT id INTO cat FROM product_categories WHERE code='food';
 SELECT id INTO external_id FROM ledger_accounts WHERE code='external:clearing';
 FOR n IN 1..2 LOOP
  INSERT INTO users(email,password_hash,account_type,status) VALUES('equity-fixture-'||n||'@example.invalid','synthetic','customer','active') RETURNING id INTO a;
  INSERT INTO parties(user_id,party_number,first_name,display_name,date_of_birth,nationality_id,residence_country_id,status,kyc_status,kyc_verified_at)
   VALUES(a,left(uuidv7()::text,30),'Synthetic','Equity','1990-01-01',country,country,'active','approved',now()) RETURNING id INTO p;
  INSERT INTO party_roles(party_id,role_code,status,approved_by,approved_at) VALUES(p,'investor','active',staffid,now()),(p,'shareholder','active',staffid,now());
  w:=public.ensure_party_wallet(p);
  INSERT INTO equity_fixture VALUES(CASE WHEN n=1 THEN 'owner' ELSE 'other' END,a,p,w);
 END LOOP;
 SELECT actor,party,wallet INTO own_actor,own_party,own_wallet FROM equity_fixture WHERE label='owner';
 SELECT actor,party,wallet INTO other_actor,other_party,other_wallet FROM equity_fixture WHERE label='other';
 own_total:=9007199254740993::bigint+50;
 FOR n IN 1..3 LOOP
  INSERT INTO listings(manager_party_id,listing_number,created_by) VALUES(own_party,uuidv7()::text,own_actor) RETURNING id INTO l;
  INSERT INTO listing_versions(listing_id,revision,name,category_id,origin_country_id,destination_country_id,manager_capital_pct,investor_profit_pct,minimum_investment_cents,funding_target_cents,expected_sale_cents,cycle_days,financial_rule_version_id,terms_snapshot,created_by)
  VALUES(l,1,'Synthetic read fixture',cat,country,dest,20,60,100,200000,240000,5,fr,'{}',own_actor) RETURNING id INTO lv;
  INSERT INTO settlements(listing_id,listing_version_id,created_by) VALUES(l,lv,own_actor) RETURNING id INTO sid;
  INSERT INTO settlement_versions(settlement_id,listing_id,revision,financial_rule_version_id,calculation_version,capital_cents,paid_cost_cents,received_sale_cents,gross_cents,fee_cents,net_cents,manager_share_cents,pool_cents,escrow_balance_cents,treasury_profit_cents,shareholder_share_cents,input_snapshot,input_hash,proposed_by)
  VALUES(sid,l,1,fr,'synthetic-read-fixture',200000,0,own_total+12345,own_total+12345,0,own_total+12345,0,own_total+12345,200000+own_total+12345,own_total+12345,own_total+12345,'{}',repeat('a',64),own_actor) RETURNING id INTO sv;
  IF n=1 THEN
   FOR i IN 1..51 LOOP
    amount:=CASE WHEN i=1 THEN 9007199254740993::bigint ELSE 1 END;
    INSERT INTO settlement_distributions(settlement_version_id,distribution_kind,beneficiary_party_id,destination_account_id,amount_cents) VALUES(sv,'shareholder_share',own_party,own_wallet,amount) RETURNING id INTO d;
    INSERT INTO equity_expected VALUES(d,own_actor,amount::text,NULL);
   END LOOP;
   INSERT INTO settlement_distributions(settlement_version_id,distribution_kind,beneficiary_party_id,destination_account_id,amount_cents) VALUES(sv,'shareholder_share',other_party,other_wallet,12345) RETURNING id INTO d;
   INSERT INTO equity_expected VALUES(d,other_actor,'12345',NULL);
   j:=public.ledger_post('synthetic_equity_read_fixture',uuidv7()::text,jsonb_build_array(jsonb_build_object('account_id',external_id,'amount_cents',(-(own_total+12345))::text),jsonb_build_object('account_id',own_wallet,'amount_cents',own_total::text),jsonb_build_object('account_id',other_wallet,'amount_cents','12345')));
   UPDATE equity_expected SET journal=j;
  ELSE
   INSERT INTO settlement_distributions(settlement_version_id,distribution_kind,beneficiary_party_id,destination_account_id,amount_cents) VALUES(sv,'shareholder_share',own_party,own_wallet,777);
   IF n=2 THEN CONTINUE; END IF; -- Draft must remain excluded.
   j:=public.ledger_post('synthetic_equity_mismatch',uuidv7()::text,jsonb_build_array(jsonb_build_object('account_id',external_id,'amount_cents','-778'),jsonb_build_object('account_id',own_wallet,'amount_cents','778')));
  END IF;
  denied:=false;
  BEGIN
   UPDATE settlements SET status='posted',approved_version_id=sv,ledger_transaction_id=j,posted_at=now() WHERE id=sid;
  EXCEPTION WHEN raise_exception THEN
   IF SQLERRM<>'settlement approval and execution disabled' THEN RAISE; END IF;
   denied:=true;
  END;
  IF NOT denied THEN RAISE EXCEPTION 'production settlement guard unexpectedly open'; END IF;
  -- Model pre-existing historical data only in this explicitly disposable CI fixture.
  -- No migration or app command changes the guard. Re-enable immediately in the same transaction.
  ALTER TABLE settlements DISABLE TRIGGER guard_settlement;
  UPDATE settlements SET status='posted',approved_version_id=sv,ledger_transaction_id=j,posted_at=now() WHERE id=sid;
  ALTER TABLE settlements ENABLE TRIGGER guard_settlement;
 END LOOP;
END $$;
SET CONSTRAINTS ALL IMMEDIATE;
COMMIT;
CREATE TEMP VIEW equity_snapshot AS SELECT jsonb_build_object(
 'settlements',(SELECT jsonb_agg(to_jsonb(s) ORDER BY s.id) FROM settlements s),
 'versions',(SELECT jsonb_agg(to_jsonb(s) ORDER BY s.id) FROM settlement_versions s),
 'distributions',(SELECT jsonb_agg(to_jsonb(s) ORDER BY s.id) FROM settlement_distributions s),
 'journals',(SELECT jsonb_agg(to_jsonb(s) ORDER BY s.id) FROM ledger_transactions s),
 'entries',(SELECT jsonb_agg(to_jsonb(s) ORDER BY s.id) FROM ledger_entries s),
 'accounts',(SELECT jsonb_agg(to_jsonb(s) ORDER BY s.id) FROM ledger_accounts s),
 'settings',(SELECT jsonb_agg(to_jsonb(s) ORDER BY s.key) FROM system_settings s)
 ) state;
CREATE TEMP TABLE equity_before AS SELECT state FROM equity_snapshot;
\i migrations/072_investor_equity_read.sql
GRANT SELECT ON equity_fixture,equity_expected TO shehnat_api_trade;
BEGIN;
SET LOCAL ROLE shehnat_api_trade;
DO $$
DECLARE f record; x jsonb; y jsonb; expected jsonb; cursor_id uuid;
BEGIN
 FOR f IN SELECT * FROM equity_fixture LOOP
  IF NOT public.investor_equity_eligible(f.actor) THEN RAISE EXCEPTION 'eligible actor denied'; END IF;
  x:=public.investor_equity_statement(f.actor,NULL);
  IF x->'financialExecutionEnabled' IS DISTINCT FROM 'false'::jsonb OR x->'capitalStatementAvailable' IS DISTINCT FROM 'false'::jsonb OR x->>'currency' IS DISTINCT FROM 'USD' THEN RAISE EXCEPTION 'incorrect gates'; END IF;
  SELECT coalesce(jsonb_agg(jsonb_build_object('id',e.id,'amount_cents',e.amount,'ledger_transaction_id',e.journal) ORDER BY e.id DESC),'[]'::jsonb) INTO expected FROM (SELECT * FROM equity_expected WHERE actor=f.actor ORDER BY id DESC LIMIT 50)e;
  IF (SELECT jsonb_agg(value-'posted_at' ORDER BY ord) FROM jsonb_array_elements(x->'items') WITH ORDINALITY a(value,ord)) IS DISTINCT FROM expected THEN RAISE EXCEPTION 'first page mismatch: %',f.label; END IF;
  IF f.label='owner' THEN
   cursor_id:=(x->>'nextCursor')::uuid;
   IF cursor_id IS NULL OR cursor_id IS DISTINCT FROM (x->'items'->49->>'id')::uuid THEN RAISE EXCEPTION 'wrong cursor'; END IF;
   y:=public.investor_equity_statement(f.actor,cursor_id);
   SELECT jsonb_agg(jsonb_build_object('id',e.id,'amount_cents',e.amount,'ledger_transaction_id',e.journal) ORDER BY e.id DESC) INTO expected FROM equity_expected e WHERE actor=f.actor AND id<cursor_id;
   IF (SELECT jsonb_agg(value-'posted_at' ORDER BY ord) FROM jsonb_array_elements(y->'items') WITH ORDINALITY a(value,ord)) IS DISTINCT FROM expected OR y->'nextCursor' IS DISTINCT FROM 'null'::jsonb THEN RAISE EXCEPTION 'second page mismatch'; END IF;
  ELSIF x->'nextCursor' IS DISTINCT FROM 'null'::jsonb THEN RAISE EXCEPTION 'foreign page cursor'; END IF;
 END LOOP;
END $$;
RESET ROLE;
DO $$
BEGIN
 IF (SELECT state FROM equity_before) IS DISTINCT FROM (SELECT state FROM equity_snapshot) THEN RAISE EXCEPTION 'read or migration changed financial data'; END IF;
 IF NOT EXISTS(SELECT 1 FROM pg_trigger WHERE tgrelid='settlements'::regclass AND tgname='guard_settlement' AND tgenabled='O') THEN RAISE EXCEPTION 'settlement guard not enabled'; END IF;
 IF has_function_privilege('shehnat_api_onboarding','public.investor_equity_statement(uuid,uuid)','EXECUTE') OR has_table_privilege('shehnat_api_trade','public.settlement_distributions','INSERT,UPDATE,DELETE,TRUNCATE') THEN RAISE EXCEPTION 'unexpected privilege'; END IF;
END $$;
ROLLBACK;
