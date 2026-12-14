-- Investor journey fixture for the disposable ADM006 database only. Never run elsewhere.
-- Adds one live Listing, approves the synthetic investor and turns on three money switches.
BEGIN;
SET LOCAL search_path=public,pg_catalog;
DO $$
DECLARE
 owner_id uuid; investor_party uuid; manager_user uuid; manager_party uuid; manager_wallet uuid; external_id uuid;
 origin uuid; destination uuid; category uuid; rule_id uuid; listing uuid; version_id uuid; shipment uuid;
 workflow uuid; first_step uuid; subject_id uuid; request_id uuid; stage_id uuid; n int;
BEGIN
 IF current_database()<>'adm006_browser' OR current_user<>'adm006_owner' THEN RAISE EXCEPTION 'not disposable ADM006'; END IF;
 SELECT id INTO owner_id FROM users WHERE oidc_subject='owner' AND oidc_issuer='https://securetoken.google.com/adm-006-local';
 SELECT id INTO origin FROM countries WHERE iso2='IN';
 SELECT id INTO destination FROM countries WHERE iso2='AE';
 SELECT id INTO category FROM product_categories WHERE code='food';

 UPDATE parties SET kyc_status='approved',kyc_verified_at=now(),status='active',date_of_birth='1990-01-01',nationality_id=origin,residence_country_id=origin
  WHERE user_id=(SELECT id FROM users WHERE oidc_subject='funded-investor' AND oidc_issuer='https://securetoken.google.com/adm-006-local') RETURNING id INTO investor_party;
 IF investor_party IS NULL THEN RAISE EXCEPTION 'missing synthetic investor'; END IF;
 INSERT INTO party_roles(party_id,role_code,status,approved_by,approved_at) VALUES(investor_party,'investor','active',owner_id,now())
  ON CONFLICT (party_id,role_code) DO UPDATE SET status='active',approved_by=owner_id,approved_at=now();
 PERFORM public.operator_receiving_account(owner_id,'LOCAL-DEMO-USD',true,'Synthetic local journey');

 INSERT INTO users(email,password_hash,account_type,status) VALUES('journey-manager@example.invalid','!synthetic-disabled','customer','active') RETURNING id INTO manager_user;
 INSERT INTO parties(user_id,party_number,first_name,display_name,date_of_birth,nationality_id,residence_country_id,status,kyc_status,kyc_verified_at)
  VALUES(manager_user,left(uuidv7()::text,30),'Synthetic','Journey Deal Broker','1990-01-01',origin,origin,'active','approved',now()) RETURNING id INTO manager_party;
 INSERT INTO party_roles(party_id,role_code,status,approved_by,approved_at) VALUES(manager_party,'manager','active',owner_id,now());
 INSERT INTO manager_profiles(party_id,exposure_limit,approved_at) VALUES(manager_party,50000000,now());
 INSERT INTO financial_rule_versions(code,revision,name,parameters,calculation_version,status,effective_from,approved_by,approved_at,created_by)
  VALUES('local_journey',1,'Synthetic only','{}','test','approved',now()-interval '1 day',owner_id,now(),owner_id) RETURNING id INTO rule_id;
 INSERT INTO listings(manager_party_id,listing_number,created_by) VALUES(manager_party,uuidv7()::text,manager_user) RETURNING id INTO listing;
 INSERT INTO listing_versions(listing_id,revision,name,category_id,origin_country_id,destination_country_id,manager_capital_pct,investor_profit_pct,minimum_investment_cents,funding_target_cents,expected_sale_cents,cycle_days,financial_rule_version_id,terms_snapshot,created_by)
  VALUES(listing,1,'Spices to Dubai (synthetic)',category,origin,destination,20,60,10000,10000000,13000000,45,rule_id,'{}',manager_user) RETURNING id INTO version_id;
 UPDATE listings SET current_revision=1,version=2 WHERE id=listing;
 INSERT INTO listing_parties(listing_version_id,role_code,party_id) VALUES(version_id,'manager',manager_party);
 INSERT INTO listing_parties(listing_version_id,role_code,counterparty_name,country_id) VALUES(version_id,'buyer','Synthetic buyer',destination);
 INSERT INTO shipments(listing_version_id,shipment_number,name,planned_start_days,expected_goods_cost_cents,expected_sale_cents)
  VALUES(version_id,1,'Spices shipment',0,10000000,13000000) RETURNING id INTO shipment;
 FOR n IN 1..5 LOOP
  SELECT id INTO stage_id FROM shipment_stages WHERE stage_no=n;
  INSERT INTO shipment_steps(shipment_id,sequence_no,name,owner_kind,planned_duration_days,stage_id) VALUES(shipment,n,'Stage '||n,'manager',9,stage_id);
 END LOOP;
 PERFORM trade_submit_draft(listing,manager_user,2);
 SELECT id INTO workflow FROM approval_workflows WHERE code='listing_review' AND status='published';
 SELECT id INTO first_step FROM approval_workflow_steps WHERE workflow_id=workflow ORDER BY sequence_no LIMIT 1;
 INSERT INTO approval_subjects(subject_type,listing_version_id) VALUES('listing_review',version_id) RETURNING id INTO subject_id;
 INSERT INTO approval_requests(subject_id,subject_type,workflow_id,requested_by,current_step_id) VALUES(subject_id,'listing_review',workflow,manager_user,first_step) RETURNING id INTO request_id;
 INSERT INTO listing_market_assessments(listing_version_id,assessed_by,market_price_cents,assessment,outcome) VALUES(version_id,owner_id,13000000,'Synthetic only','acceptable');
 PERFORM listing_decide_review(owner_id,request_id,1,'approve',NULL);

 UPDATE system_settings SET value='true'::jsonb WHERE key IN ('finance.internal_funding_enabled','finance.manual_bank_enabled','finance.withdrawal_requests_enabled');
 -- Synthetic external credit for the Deal Broker's deposit only; the investor is funded through the real Top-up route.
 SELECT id INTO manager_wallet FROM ledger_accounts WHERE party_id=manager_party AND kind='wallet';
 SELECT id INTO external_id FROM ledger_accounts WHERE code='external:clearing';
 PERFORM ledger_post('synthetic_test_credit','local-journey-manager',jsonb_build_array(
  jsonb_build_object('account_id',external_id,'amount_cents','-2000000'),jsonb_build_object('account_id',manager_wallet,'amount_cents','2000000')));
 PERFORM fund_listing(listing,manager_user,'manager',2000000,'local-journey-deposit');
 IF (SELECT status FROM listings WHERE id=listing)<>'live' THEN RAISE EXCEPTION 'listing did not go live'; END IF;
END $$;
COMMIT;
