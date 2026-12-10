-- Disposable PostgreSQL 18 after migrations 001–016 and seeds.
BEGIN;
DO $$
DECLARE n int; denied boolean; u uuid; p uuid; l uuid; lv uuid; fr uuid; cat uuid; origin uuid; dest uuid; sid uuid; sv uuid; revenue uuid;
BEGIN
 SELECT count(*) INTO n FROM information_schema.tables WHERE table_schema='public' AND table_name IN ('settlements','settlement_versions','settlement_allocations','settlement_distributions');
 IF n<>4 THEN RAISE EXCEPTION 'expected four settlement tables'; END IF;
 SELECT count(*) INTO n FROM information_schema.tables WHERE table_schema='public' AND table_type='BASE TABLE';
 IF n<>76 THEN RAISE EXCEPTION 'expected 76 tables after migration 016, got %',n; END IF;
 IF to_regclass('public.listing_terms_offers') IS NULL OR to_regclass('public.listing_terms_responses') IS NULL THEN RAISE EXCEPTION 'listing terms tables missing'; END IF;
 INSERT INTO users(email,password_hash,account_type,status) VALUES('settle-'||uuidv7()||'@example.invalid','test','customer','active') RETURNING id INTO u;
 INSERT INTO parties(user_id,party_number,first_name,display_name,status,kyc_status) VALUES(u,left(uuidv7()::text,30),'Test','Test','active','pending') RETURNING id INTO p;
 SELECT id INTO fr FROM financial_rule_versions WHERE code='listing_settlement' AND revision=1;
 SELECT id INTO cat FROM product_categories WHERE code='food';
 SELECT id INTO origin FROM countries WHERE iso2='IN';
 SELECT id INTO dest FROM countries WHERE iso2='AE';
 SELECT id INTO revenue FROM ledger_accounts WHERE code='platform:revenue';
 INSERT INTO listings(manager_party_id,listing_number,created_by) VALUES(p,uuidv7()::text,u) RETURNING id INTO l;
 INSERT INTO listing_versions(listing_id,revision,name,category_id,origin_country_id,destination_country_id,manager_capital_pct,investor_profit_pct,minimum_investment_cents,funding_target_cents,expected_sale_cents,cycle_days,financial_rule_version_id,terms_snapshot,created_by)
 VALUES(l,1,'Test',cat,origin,dest,20,60,100,200000,240000,5,fr,'{}',u) RETURNING id INTO lv;
 INSERT INTO settlements(listing_id,listing_version_id,created_by) VALUES(l,lv,u) RETURNING id INTO sid;
 INSERT INTO settlement_versions(settlement_id,listing_id,revision,financial_rule_version_id,calculation_version,capital_cents,paid_cost_cents,received_sale_cents,gross_cents,fee_cents,net_cents,manager_share_cents,pool_cents,escrow_balance_cents,input_snapshot,input_hash,proposed_by)
 VALUES(sid,l,1,fr,'test',200000,180000,240000,60000,2400,57600,23040,34560,260000,'{}',repeat('a',64),u) RETURNING id INTO sv;
 IF (SELECT distribution_total_matches FROM settlement_validation WHERE settlement_version_id=sv) THEN RAISE EXCEPTION 'incomplete distribution accepted'; END IF;
 INSERT INTO settlement_distributions(settlement_version_id,distribution_kind,destination_account_id,amount_cents) VALUES(sv,'service_fee',revenue,2400);
 denied:=false;
 BEGIN UPDATE settlement_versions SET fee_cents=0 WHERE id=sv; EXCEPTION WHEN raise_exception THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'proposal mutable'; END IF;
 denied:=false;
 BEGIN UPDATE settlements SET status='approved',approved_version_id=sv WHERE id=sid; EXCEPTION WHEN raise_exception THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'approval gate bypassed'; END IF;
END $$;
ROLLBACK;
