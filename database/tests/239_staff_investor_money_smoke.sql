BEGIN;
SET LOCAL search_path=public,pg_catalog;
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
 INSERT INTO manager_profiles(party_id,exposure_limit,approved_at) VALUES(manager_party,1000000,now());
 INSERT INTO financial_rule_versions(code,revision,name,parameters,calculation_version,status,effective_from,approved_by,approved_at,created_by) VALUES('synthetic_money_test',1,'Synthetic only','{}','test','approved',now()-interval '1 day',staff_id,now(),staff_id) RETURNING id INTO rule_id;
 INSERT INTO listings(manager_party_id,listing_number,created_by) VALUES(manager_party,uuidv7()::text,manager_user) RETURNING id INTO listing_id_v;
 INSERT INTO listing_versions(listing_id,revision,name,category_id,origin_country_id,destination_country_id,manager_capital_pct,investor_profit_pct,minimum_investment_cents,funding_target_cents,expected_sale_cents,cycle_days,financial_rule_version_id,terms_snapshot,created_by) VALUES(listing_id_v,1,'Synthetic funding',category,origin,destination,20,60,10000,100001,130000,5,rule_id,'{}',manager_user) RETURNING id INTO version_id_v;
 UPDATE listings SET current_revision=1,version=2 WHERE id=listing_id_v;
 INSERT INTO listing_parties(listing_version_id,role_code,party_id) VALUES(version_id_v,'manager',manager_party);
 INSERT INTO listing_parties(listing_version_id,role_code,counterparty_name,country_id) VALUES(version_id_v,'buyer','Synthetic buyer',destination);
 INSERT INTO shipments(listing_version_id,shipment_number,name,planned_start_days,expected_goods_cost_cents,expected_sale_cents) VALUES(version_id_v,1,'Synthetic shipment',0,100001,130000) RETURNING id INTO shipment_id_v;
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
 INSERT INTO listing_market_assessments(listing_version_id,assessed_by,market_price_cents,assessment,outcome) VALUES(version_id_v,staff_id,130000,'Synthetic test only','acceptable');
  PERFORM listing_decide_review(staff_id,request_id_v,1,'approve',NULL);
 IF (SELECT status FROM listings WHERE id=listing_id_v)<>'approved' THEN RAISE EXCEPTION 'listing approval failed'; END IF;
 SELECT id INTO escrow_id FROM ledger_accounts WHERE listing_id=listing_id_v AND kind='escrow';
 SELECT id INTO manager_wallet FROM ledger_accounts WHERE party_id=manager_party AND kind='wallet';
 SELECT id INTO investor_wallet FROM ledger_accounts WHERE party_id=investor_party AND kind='wallet';
 SELECT id INTO other_wallet FROM ledger_accounts WHERE party_id=other_party AND kind='wallet';
 SELECT id INTO external_id FROM ledger_accounts WHERE code='external:clearing';
 UPDATE system_settings SET value='true'::jsonb WHERE key='finance.internal_funding_enabled';
 -- TEST ONLY, rolled back: synthetic credits.
 PERFORM ledger_post('synthetic_test_credit','test:'||uuidv7(),jsonb_build_array(jsonb_build_object('account_id',external_id,'amount_cents','-30001'),jsonb_build_object('account_id',manager_wallet,'amount_cents','30001')));
 PERFORM ledger_post('wallet_topup','test:'||uuidv7(),jsonb_build_array(jsonb_build_object('account_id',external_id,'amount_cents','-100000'),jsonb_build_object('account_id',investor_wallet,'amount_cents','100000')));
 PERFORM fund_listing(listing_id_v,manager_user,'manager',20001,'manager-deposit-'||listing_id_v);

 -- Only staff who manage money may read, and only for a party that exists.
 BEGIN PERFORM staff_investor_investments(rev,investor_party); RAISE EXCEPTION 'reviewer read'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 BEGIN PERFORM staff_investor_wallet(investor_user,investor_party); RAISE EXCEPTION 'customer read'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 BEGIN PERFORM staff_investor_statement(fin,uuidv7(),current_date,current_date); RAISE EXCEPTION 'unknown party'; EXCEPTION WHEN no_data_found THEN NULL; END;

 PERFORM fund_listing(listing_id_v,investor_user,'investor',50000,'money-1');
 PERFORM fund_listing(listing_id_v,investor_user,'investor',25000,'money-2');
 x:=staff_investor_investments(fin,investor_party);
 IF jsonb_array_length(x->'items')<>1 OR x#>>'{items,0,investedCents}'<>'75000' OR x#>>'{items,0,openCents}'<>'75000' OR x#>>'{items,0,contributionCount}'<>'2' OR x#>'{items,0,resultCents}'<>'null'::jsonb THEN RAISE EXCEPTION 'open holding %',x; END IF;
 -- 130000-100001=29999 gross, less 1300 fee = 28699, less broker 11479 = 17220, x 75000/100001.
 IF x#>>'{items,0,estimatedProfitCents}'<>'12914' THEN RAISE EXCEPTION 'estimate %',x; END IF;

 x:=staff_investor_transactions(fin,investor_party,NULL,NULL,NULL,NULL,NULL,2);
 IF jsonb_array_length(x->'items')<>2 OR x#>>'{items,0,balanceAfterCents}'<>'25000' OR x#>>'{items,1,balanceAfterCents}'<>'50000' OR x#>>'{items,0,deal,id}'<>listing_id_v::text OR x#>>'{totals,outCents}'<>'75000' OR x#>>'{totals,count}'<>'3' THEN RAISE EXCEPTION 'page 1 %',x; END IF;
 y:=staff_investor_transactions(fin,investor_party,NULL,NULL,NULL,NULL,(x->>'nextCursor')::uuid,2);
 IF jsonb_array_length(y->'items')<>1 OR y#>>'{items,0,group}'<>'deposit' OR y->'nextCursor'<>'null'::jsonb THEN RAISE EXCEPTION 'page 2 %',y; END IF;
 IF staff_investor_transactions(fin,investor_party,NULL,NULL,'investment',listing_id_v,NULL,50)#>>'{totals,count}'<>'2' THEN RAISE EXCEPTION 'filter'; END IF;
 IF staff_investor_transactions(fin,investor_party,current_date+2,NULL,NULL,NULL,NULL,50)#>>'{totals,count}'<>'0' THEN RAISE EXCEPTION 'date filter'; END IF;
 BEGIN PERFORM staff_investor_transactions(fin,investor_party,NULL,NULL,'nonsense',NULL,NULL,50); RAISE EXCEPTION 'bad group'; EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 BEGIN PERFORM staff_investor_transactions(fin,other_party,NULL,NULL,NULL,NULL,(x->>'nextCursor')::uuid,2); RAISE EXCEPTION 'foreign cursor'; EXCEPTION WHEN invalid_parameter_value THEN NULL; END;

 -- A receipt shows only this investor's own lines and is not readable through another investor.
 j:=(x#>>'{items,0,transactionId}')::uuid; y:=staff_investor_transaction(fin,investor_party,j);
 IF jsonb_array_length(y->'lines')<>1 OR y#>>'{lines,0,amountCents}'<>'-25000' OR NOT (y->>'postedByInvestor')::boolean THEN RAISE EXCEPTION 'receipt %',y; END IF;
 BEGIN PERFORM staff_investor_transaction(fin,other_party,j); RAISE EXCEPTION 'foreign receipt'; EXCEPTION WHEN no_data_found THEN NULL; END;

 -- The top-up was posted with no record behind it, so that check must fail and the others pass.
 x:=staff_investor_wallet(fin,investor_party);
 IF x->>'walletBalanceCents'<>'25000' OR EXISTS(SELECT 1 FROM jsonb_array_elements(x->'checks') k WHERE (k->>'matches')::boolean=(k->>'group'='deposit')) THEN RAISE EXCEPTION 'checks %',x; END IF;

 -- A posted settlement: record rows are written directly, the payout goes through the ledger.
 s:=uuidv7(); sv:=uuidv7();
 j:=ledger_post('settlement_v11_distribution','test:'||s,jsonb_build_array(jsonb_build_object('account_id',external_id,'amount_cents','-85000'),jsonb_build_object('account_id',investor_wallet,'amount_cents','85000')));
 SET LOCAL session_replication_role=replica;
 INSERT INTO settlements(id,listing_id,listing_version_id,status,approved_version_id,ledger_transaction_id,created_by,posted_at) VALUES(s,listing_id_v,version_id_v,'posted',sv,j,staff_id,now());
 INSERT INTO settlement_allocations(settlement_version_id,listing_id,contribution_id,capital_cents,profit_loss_cents,payout_cents) SELECT sv,listing_id_v,id,amount_cents,CASE amount_cents WHEN 50000 THEN 6667 ELSE 3333 END,amount_cents+CASE amount_cents WHEN 50000 THEN 6667 ELSE 3333 END FROM contributions WHERE party_id=investor_party;
 INSERT INTO settlement_distributions(settlement_version_id,allocation_id,distribution_kind,beneficiary_party_id,destination_account_id,amount_cents) SELECT sv,id,'capital_and_result',investor_party,investor_wallet,payout_cents FROM settlement_allocations WHERE settlement_version_id=sv;
 SET LOCAL session_replication_role=origin;
 x:=staff_investor_investments(fin,investor_party);
 IF x#>>'{items,0,openCents}'<>'0' OR x#>>'{items,0,paidOutCents}'<>'85000' OR x#>>'{items,0,resultCents}'<>'10000' OR x#>'{items,0,estimatedProfitCents}'<>'null'::jsonb OR x#>>'{totals,resultCents}'<>'10000' THEN RAISE EXCEPTION 'settled %',x; END IF;
 y:=staff_investor_transaction(fin,investor_party,j); IF y#>>'{result,profitLossCents}'<>'10000' OR y#>>'{deal,id}'<>listing_id_v::text THEN RAISE EXCEPTION 'payout receipt %',y; END IF;
 IF NOT (SELECT (k->>'matches')::boolean FROM jsonb_array_elements(staff_investor_wallet(fin,investor_party)->'checks') k WHERE k->>'group'='payout') THEN RAISE EXCEPTION 'payout check'; END IF;

 x:=staff_investor_statement(fin,investor_party,(now() AT TIME ZONE 'UTC')::date,(now() AT TIME ZONE 'UTC')::date);
 IF x->>'openingCents'<>'0' OR x->>'closingCents'<>'110000' OR x#>>'{dealTotals,investedCents}'<>'75000' OR x#>>'{dealTotals,paidOutCents}'<>'85000' OR x#>>'{deals,0,resultCents}'<>'10000'
  OR (SELECT sum((g->>'inCents')::bigint-(g->>'outCents')::bigint) FROM jsonb_array_elements(x->'groups') g)<>110000 THEN RAISE EXCEPTION 'statement %',x; END IF;
 x:=staff_investor_statement(fin,investor_party,(now() AT TIME ZONE 'UTC')::date+1,(now() AT TIME ZONE 'UTC')::date+5);
 IF x->>'openingCents'<>'110000' OR x->>'closingCents'<>'110000' OR jsonb_array_length(x->'groups')<>0 THEN RAISE EXCEPTION 'later statement %',x; END IF;
 BEGIN PERFORM staff_investor_statement(fin,investor_party,current_date,current_date-1); RAISE EXCEPTION 'reversed dates'; EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
END $$;
ROLLBACK;
