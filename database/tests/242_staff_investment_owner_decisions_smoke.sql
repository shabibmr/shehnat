BEGIN;
SET LOCAL search_path=public,pg_catalog;
CREATE FUNCTION pg_temp.consent(p_actor uuid,p_party uuid) RETURNS uuid LANGUAGE sql AS $$
 SELECT (public.staff_investment_upload_consent(p_actor,p_party,'c.pdf','application/pdf',100,encode(sha256(uuidv7()::text::bytea),'hex'),'smoke/'||uuidv7(),'test')->>'documentVersionId')::uuid $$;
DO $$
DECLARE
 staff_id uuid; fin uuid; fin2 uuid; rev uuid; manager_user uuid; investor_user uuid; other_user uuid; manager_party uuid; investor_party uuid; other_party uuid;
 origin uuid; destination uuid; category uuid; rule_id uuid; listing_id_v uuid; version_id_v uuid; shipment_id_v uuid; workflow_id_v uuid; step_id_v uuid; subject_id_v uuid; request_id_v uuid;
 manager_wallet uuid; investor_wallet uuid; other_wallet uuid; external_id uuid; escrow_id uuid; n int; stage_id_v uuid; x jsonb; y jsonb; j uuid; c uuid; s uuid; sv uuid; d uuid; d2 uuid;
BEGIN
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','t','staff','active') RETURNING id INTO fin;
 INSERT INTO user_roles(user_id,role_id) SELECT fin,id FROM roles WHERE code='finance';
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','t','staff','active') RETURNING id INTO fin2;
 INSERT INTO user_roles(user_id,role_id) SELECT fin2,id FROM roles WHERE code='finance';
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','t','staff','active') RETURNING id INTO rev;
 INSERT INTO user_roles(user_id,role_id) SELECT rev,id FROM roles WHERE code='reviewer';
 SELECT id INTO origin FROM countries WHERE iso2='IN';
 SELECT id INTO destination FROM countries WHERE iso2='AE';
 SELECT id INTO category FROM product_categories WHERE code='food';
 INSERT INTO users(email,password_hash,account_type,status) VALUES('money-owner-'||uuidv7()||'@example.invalid','test','staff','active') RETURNING id INTO staff_id;
 INSERT INTO user_roles(user_id,role_id) SELECT staff_id,id FROM roles WHERE code='owner';
 INSERT INTO users(email,password_hash,account_type,status) VALUES('money-manager-'||uuidv7()||'@example.invalid','test','customer','active') RETURNING id INTO manager_user;
 INSERT INTO users(email,password_hash,account_type,status) VALUES('money-investor-'||uuidv7()||'@example.invalid','test','customer','active') RETURNING id INTO investor_user;
 INSERT INTO users(email,password_hash,account_type,status) VALUES('money-other-'||uuidv7()||'@example.invalid','test','customer','active') RETURNING id INTO other_user;
 INSERT INTO parties(user_id,party_number,first_name,display_name,date_of_birth,nationality_id,residence_country_id,status,kyc_status,kyc_verified_at) VALUES(manager_user,left(uuidv7()::text,30),'Test','Manager','1990-01-01',origin,origin,'active','approved',now()) RETURNING id INTO manager_party;
 INSERT INTO parties(user_id,party_number,first_name,display_name,date_of_birth,nationality_id,residence_country_id,status,kyc_status,kyc_verified_at) VALUES(investor_user,left(uuidv7()::text,30),'Test','Investor','1990-01-01',origin,origin,'active','approved',now()) RETURNING id INTO investor_party;
 INSERT INTO parties(user_id,party_number,first_name,display_name,date_of_birth,nationality_id,residence_country_id,status,kyc_status,kyc_verified_at) VALUES(other_user,left(uuidv7()::text,30),'Test','Other','1990-01-01',origin,origin,'active','approved',now()) RETURNING id INTO other_party;
 INSERT INTO party_roles(party_id,role_code,status,approved_by,approved_at) VALUES(manager_party,'manager','active',staff_id,now()),(investor_party,'investor','active',staff_id,now()),(other_party,'investor','active',staff_id,now());
 INSERT INTO user_roles(user_id,role_id) SELECT u,r.id FROM unnest(ARRAY[manager_user,investor_user,other_user]) u,roles r WHERE r.code='customer';
 INSERT INTO manager_profiles(party_id,exposure_limit,approved_at) VALUES(manager_party,100000000,now());
 INSERT INTO financial_rule_versions(code,revision,name,parameters,calculation_version,status,effective_from,approved_by,approved_at,created_by) VALUES('synthetic_money_test',1,'Synthetic only','{}','test','approved',now()-interval '1 day',staff_id,now(),staff_id) RETURNING id INTO rule_id;
 INSERT INTO listings(manager_party_id,listing_number,created_by) VALUES(manager_party,uuidv7()::text,manager_user) RETURNING id INTO listing_id_v;
 INSERT INTO listing_versions(listing_id,revision,name,category_id,origin_country_id,destination_country_id,manager_capital_pct,investor_profit_pct,minimum_investment_cents,funding_target_cents,expected_sale_cents,cycle_days,financial_rule_version_id,terms_snapshot,created_by) VALUES(listing_id_v,1,'Synthetic funding',category,origin,destination,20,60,10000,5000001,6500000,5,rule_id,'{}',manager_user) RETURNING id INTO version_id_v;
 UPDATE listings SET current_revision=1,version=2 WHERE id=listing_id_v;
 INSERT INTO listing_parties(listing_version_id,role_code,party_id) VALUES(version_id_v,'manager',manager_party);
 INSERT INTO listing_parties(listing_version_id,role_code,counterparty_name,country_id) VALUES(version_id_v,'buyer','Synthetic buyer',destination);
 INSERT INTO shipments(listing_version_id,shipment_number,name,planned_start_days,expected_goods_cost_cents,expected_sale_cents) VALUES(version_id_v,1,'Synthetic shipment',0,5000001,6500000) RETURNING id INTO shipment_id_v;
 FOR n IN 1..5 LOOP
   SELECT id INTO stage_id_v FROM shipment_stages WHERE stage_no=n;
   INSERT INTO shipment_steps(shipment_id,sequence_no,name,owner_kind,planned_duration_days,stage_id) VALUES(shipment_id_v,n,'Test stage '||n,'manager',1,stage_id_v);
 END LOOP;
 PERFORM trade_submit_draft(listing_id_v,manager_user,2);
 UPDATE approval_workflows SET status='published',published_at=now() WHERE code='listing_review' AND status='draft';
 SELECT id INTO workflow_id_v FROM approval_workflows WHERE code='listing_review' AND status='published';
 SELECT id INTO step_id_v FROM approval_workflow_steps WHERE workflow_id=workflow_id_v ORDER BY sequence_no LIMIT 1;
 INSERT INTO approval_subjects(subject_type,listing_version_id) VALUES('listing_review',version_id_v) RETURNING id INTO subject_id_v;
 INSERT INTO approval_requests(subject_id,subject_type,workflow_id,requested_by,current_step_id) VALUES(subject_id_v,'listing_review',workflow_id_v,manager_user,step_id_v) RETURNING id INTO request_id_v;
 INSERT INTO listing_market_assessments(listing_version_id,assessed_by,market_price_cents,assessment,outcome) VALUES(version_id_v,staff_id,6500000,'Synthetic test only','acceptable');
  PERFORM listing_decide_review(staff_id,request_id_v,1,'approve',NULL);
 IF (SELECT status FROM listings WHERE id=listing_id_v)<>'approved' THEN RAISE EXCEPTION 'listing approval failed'; END IF;
 SELECT id INTO escrow_id FROM ledger_accounts WHERE listing_id=listing_id_v AND kind='escrow';
 SELECT id INTO manager_wallet FROM ledger_accounts WHERE party_id=manager_party AND kind='wallet';
 SELECT id INTO investor_wallet FROM ledger_accounts WHERE party_id=investor_party AND kind='wallet';
 SELECT id INTO other_wallet FROM ledger_accounts WHERE party_id=other_party AND kind='wallet';
 SELECT id INTO external_id FROM ledger_accounts WHERE code='external:clearing';
 UPDATE system_settings SET value='true'::jsonb WHERE key='finance.internal_funding_enabled';
 -- TEST ONLY, rolled back: synthetic credits.
 PERFORM ledger_post('synthetic_test_credit','test:'||uuidv7(),jsonb_build_array(jsonb_build_object('account_id',external_id,'amount_cents','-1000001'),jsonb_build_object('account_id',manager_wallet,'amount_cents','1000001')));
 PERFORM ledger_post('wallet_topup','test:'||uuidv7(),jsonb_build_array(jsonb_build_object('account_id',external_id,'amount_cents','-4000000'),jsonb_build_object('account_id',investor_wallet,'amount_cents','4000000')));
 PERFORM fund_listing(listing_id_v,manager_user,'manager',1000001,'manager-deposit-'||listing_id_v);

 -- Above the former owner limit: a second finance user approves, the recorder still cannot.
 s:=(staff_investment_record(fin,investor_party,listing_id_v,version_id_v,1500000,current_date,pg_temp.consent(fin,investor_party),'k1','r')->>'id')::uuid;
 x:=staff_investment_detail(fin2,s);
 IF NOT (x->>'canApprove')::boolean OR x ? 'ownerApprovalRequired' OR (staff_investment_detail(fin,s)->>'canApprove')::boolean THEN RAISE EXCEPTION 'who can approve %',x; END IF;
 BEGIN PERFORM staff_investment_decide(fin,s,1,'approve',NULL,true,'r'); RAISE EXCEPTION 'self approval'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 PERFORM staff_investment_decide(fin2,s,1,'approve',NULL,true,'r');
 IF staff_investment_wallet_balance(investor_party)<>2500000 THEN RAISE EXCEPTION 'money moved wrongly'; END IF;
 SELECT contribution_id INTO c FROM staff_investments WHERE id=s;
 -- The investor's own investment keeps the usual notice.
 PERFORM fund_listing(listing_id_v,investor_user,'investor',20000,'own-'||listing_id_v);

 UPDATE outbox_events SET available_at='1800-01-01' WHERE aggregate_id=listing_id_v AND event_type='listing.funded';
 FOR n IN 1..3 LOOP
  SELECT id,lease_token INTO STRICT d,j FROM outbox_claim_financial_notice(60);
  IF NOT outbox_dispatch_financial_notice(d,j) THEN RAISE EXCEPTION 'dispatch'; END IF;
 END LOOP;
 IF (SELECT count(*) FROM notifications WHERE recipient_user_id=investor_user AND template_code='listing.staff_funded' AND payload->>'eventId'=(SELECT id::text FROM outbox_events WHERE dedupe_key='contribution:'||c))<>1
  OR (SELECT count(*) FROM notifications WHERE recipient_user_id=investor_user AND template_code='listing.funded')<>1
  OR (SELECT count(*) FROM notifications WHERE recipient_user_id=manager_user AND template_code='listing.funded')<>1 THEN RAISE EXCEPTION 'notices'; END IF;
 x:=investor_inbox(investor_user,NULL,false);
 IF NOT EXISTS(SELECT 1 FROM jsonb_array_elements(x->'items') k WHERE k->>'notice'='listing.staff_funded' AND k->>'record_id'=listing_id_v::text) THEN RAISE EXCEPTION 'inbox %',x; END IF;
END $$;
ROLLBACK;
