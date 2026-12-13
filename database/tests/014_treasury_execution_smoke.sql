BEGIN;
SET LOCAL search_path=public,pg_catalog;
DO $$
DECLARE
 checker_id uuid; treasury_id uuid; fr_id uuid; ar_id uuid; before_balance numeric; staff_id uuid; manager_user uuid; investor_user uuid; other_user uuid;
 manager_party uuid; investor_party uuid; other_party uuid;
 origin uuid; destination uuid; category uuid; rule_id uuid;
 listing_id_v uuid; version_id_v uuid; shipment_id_v uuid; workflow_id_v uuid; step_id_v uuid; subject_id_v uuid; request_id_v uuid;
 manager_wallet uuid; investor_wallet uuid; other_wallet uuid; external_id uuid; escrow_id uuid;
 result jsonb; replay jsonb; exposure_before jsonb; exposure_after jsonb; draft_id uuid; draft_version uuid; draft_contribution uuid; denied boolean; n int; stage_id_v uuid;
BEGIN
 INSERT INTO users(email,password_hash,account_type,status) VALUES('treasury-checker-'||uuidv7()||'@example.invalid','test','staff','active') RETURNING id INTO checker_id;
 INSERT INTO user_roles(user_id,role_id) SELECT checker_id,id FROM roles WHERE code='owner';
 SELECT id INTO origin FROM countries WHERE iso2='IN';
 SELECT id INTO destination FROM countries WHERE iso2='AE';
 SELECT id INTO category FROM product_categories WHERE code='food';
 INSERT INTO users(email,password_hash,account_type,status) VALUES('funding-owner-'||uuidv7()||'@example.invalid','test','staff','active') RETURNING id INTO staff_id;
 INSERT INTO user_roles(user_id,role_id) SELECT staff_id,id FROM roles WHERE code='owner';
 INSERT INTO users(email,password_hash,account_type,status) VALUES('funding-manager-'||uuidv7()||'@example.invalid','test','customer','active') RETURNING id INTO manager_user;
 INSERT INTO users(email,password_hash,account_type,status) VALUES('funding-investor-'||uuidv7()||'@example.invalid','test','customer','active') RETURNING id INTO investor_user;
 INSERT INTO users(email,password_hash,account_type,status) VALUES('funding-other-'||uuidv7()||'@example.invalid','test','customer','active') RETURNING id INTO other_user;
 INSERT INTO parties(user_id,party_number,first_name,display_name,date_of_birth,nationality_id,residence_country_id,status,kyc_status,kyc_verified_at) VALUES(manager_user,left(uuidv7()::text,30),'Test','Manager','1990-01-01',origin,origin,'active','approved',now()) RETURNING id INTO manager_party;
 INSERT INTO parties(user_id,party_number,first_name,display_name,date_of_birth,nationality_id,residence_country_id,status,kyc_status,kyc_verified_at) VALUES(investor_user,left(uuidv7()::text,30),'Test','Investor','1990-01-01',origin,origin,'active','approved',now()) RETURNING id INTO investor_party;
 INSERT INTO parties(user_id,party_number,first_name,display_name,date_of_birth,nationality_id,residence_country_id,status,kyc_status,kyc_verified_at) VALUES(other_user,left(uuidv7()::text,30),'Test','Other','1990-01-01',origin,origin,'active','approved',now()) RETURNING id INTO other_party;
 INSERT INTO party_roles(party_id,role_code,status,approved_by,approved_at) VALUES(manager_party,'manager','active',staff_id,now()),(investor_party,'investor','active',staff_id,now()),(other_party,'investor','active',staff_id,now());
 INSERT INTO manager_profiles(party_id,exposure_limit,approved_at) VALUES(manager_party,1000000,now());
 INSERT INTO financial_rule_versions(code,revision,name,parameters,calculation_version,status,effective_from,approved_by,approved_at,created_by) VALUES('synthetic_funding_test',1,'Synthetic only','{}','test','approved',now()-interval '1 day',staff_id,now(),staff_id) RETURNING id INTO rule_id;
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
 INSERT INTO approval_actions(request_id,workflow_id,step_id,actor_id,action) VALUES(request_id_v,workflow_id_v,step_id_v,staff_id,'approve');
 IF (SELECT status FROM listings WHERE id=listing_id_v)<>'approved' THEN RAISE EXCEPTION 'listing approval failed'; END IF;
 SELECT id INTO escrow_id FROM ledger_accounts WHERE listing_id=listing_id_v AND kind='escrow';
 SELECT id INTO manager_wallet FROM ledger_accounts WHERE party_id=manager_party AND kind='wallet';
 SELECT id INTO investor_wallet FROM ledger_accounts WHERE party_id=investor_party AND kind='wallet';
 SELECT id INTO other_wallet FROM ledger_accounts WHERE party_id=other_party AND kind='wallet';
 SELECT id INTO external_id FROM ledger_accounts WHERE code='external:clearing';
 -- TEST ONLY, rolled back: synthetic external clearing offsets each wallet.
 PERFORM ledger_post('synthetic_test_credit','test:'||uuidv7(),jsonb_build_array(jsonb_build_object('account_id',external_id,'amount_cents','-220001'),jsonb_build_object('account_id',manager_wallet,'amount_cents','30001'),jsonb_build_object('account_id',investor_wallet,'amount_cents','100000'),jsonb_build_object('account_id',other_wallet,'amount_cents','90000')));
 UPDATE system_settings SET value='true'::jsonb WHERE key='finance.internal_funding_enabled';
 denied:=false;
 BEGIN PERFORM fund_listing(listing_id_v,manager_user,'manager',20000,'incorrect-deposit'); EXCEPTION WHEN raise_exception THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'incorrect deposit accepted'; END IF;
 result:=fund_listing(listing_id_v,manager_user,'manager',20001,'manager-deposit');
 IF (SELECT status FROM listings WHERE id=listing_id_v)<>'live' THEN RAISE EXCEPTION 'activation failed'; END IF;
 replay:=fund_listing(listing_id_v,manager_user,'manager',20001,'manager-deposit');
 IF replay->>'contributionId' IS DISTINCT FROM result->>'contributionId' OR replay->>'replayed' IS DISTINCT FROM 'true' THEN RAISE EXCEPTION 'deposit replay failed'; END IF;
 denied:=false;
 BEGIN PERFORM fund_listing(listing_id_v,manager_user,'manager',20001,'second-deposit'); EXCEPTION WHEN raise_exception THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'duplicate manager deposit accepted'; END IF;
 PERFORM fund_listing(listing_id_v,investor_user,'investor',75000,'investment-1');
 -- Treasury must not fill before the configured deadline.
 denied:=false;
 BEGIN PERFORM treasury_validate_overdue(listing_id_v,version_id_v,5000); EXCEPTION WHEN raise_exception THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'early treasury funding accepted'; END IF;
 -- Disposable test fixture: simulate elapsed time without changing production guards.
 ALTER TABLE listings DISABLE TRIGGER guard_listing;
 UPDATE listings SET live_at=now()-interval '5 days' WHERE id=listing_id_v;
 ALTER TABLE listings ENABLE TRIGGER guard_listing;
 UPDATE system_settings SET value='5'::jsonb WHERE key='funding.overdue_days';
 PERFORM treasury_validate_overdue(listing_id_v,version_id_v,5000);
 UPDATE approval_workflows SET status='published',published_at=now() WHERE code='treasury_funding' AND status='draft';
 SELECT id INTO workflow_id_v FROM approval_workflows WHERE code='treasury_funding' AND status='published';
 SELECT id INTO step_id_v FROM approval_workflow_steps WHERE workflow_id=workflow_id_v ORDER BY sequence_no LIMIT 1;
 INSERT INTO funding_requests(listing_id,listing_version_id,request_type,amount_cents,reason,requested_by) VALUES(listing_id_v,version_id_v,'overdue_fill',5000,'Synthetic overdue funding regression',staff_id) RETURNING id INTO fr_id;
 INSERT INTO approval_subjects(subject_type,funding_request_id) VALUES('treasury_funding',fr_id) RETURNING id INTO subject_id_v;
 INSERT INTO approval_requests(subject_id,subject_type,workflow_id,requested_by,current_step_id) VALUES(subject_id_v,'treasury_funding',workflow_id_v,staff_id,step_id_v) RETURNING id INTO ar_id;
 UPDATE funding_requests SET approval_request_id=ar_id WHERE id=fr_id;
 denied:=false;
 BEGIN INSERT INTO approval_actions(request_id,workflow_id,step_id,actor_id,action) VALUES(ar_id,workflow_id_v,step_id_v,staff_id,'approve'); EXCEPTION WHEN raise_exception THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'treasury self approval accepted'; END IF;
 INSERT INTO approval_actions(request_id,workflow_id,step_id,actor_id,action) VALUES(ar_id,workflow_id_v,step_id_v,checker_id,'approve');
 UPDATE system_settings SET value='true'::jsonb WHERE key='finance.treasury_funding_enabled';
 SELECT id INTO treasury_id FROM ledger_accounts WHERE kind='treasury';
 SELECT coalesce((SELECT balance_cents FROM ledger_balances WHERE account_id=treasury_id),0) INTO before_balance;
 IF before_balance<5000 THEN
 denied:=false;
 BEGIN PERFORM execute_overdue_treasury(fr_id,checker_id); EXCEPTION WHEN raise_exception OR check_violation THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'unfunded treasury execution accepted'; END IF;
 IF EXISTS(SELECT 1 FROM contributions WHERE funding_request_id=fr_id) THEN RAISE EXCEPTION 'failed execution left contribution'; END IF;
 END IF;
 PERFORM ledger_post('synthetic_test_credit','test:'||uuidv7(),jsonb_build_array(jsonb_build_object('account_id',external_id,'amount_cents','-5000'),jsonb_build_object('account_id',treasury_id,'amount_cents','5000')));
 exposure_before:=staff_treasury_exposure(checker_id);
 IF exposure_before->>'unmatchedCount'<>'0' OR exposure_before->>'outstandingPrincipalCents' IS NULL THEN RAISE EXCEPTION 'unexpected initial exposure evidence'; END IF;
 denied:=false; BEGIN PERFORM staff_treasury_exposure(investor_user); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'customer treasury exposure access'; END IF;
 result:=execute_overdue_treasury(fr_id,checker_id);
 replay:=execute_overdue_treasury(fr_id,checker_id);
 IF replay->>'contributionId' IS DISTINCT FROM result->>'contributionId' OR replay->>'journalId' IS DISTINCT FROM result->>'journalId' OR replay->>'replayed' IS DISTINCT FROM 'true' THEN RAISE EXCEPTION 'treasury replay mismatch'; END IF;
 IF (SELECT status FROM funding_requests WHERE id=fr_id) IS DISTINCT FROM 'executed' THEN RAISE EXCEPTION 'request not executed'; END IF;
 IF (SELECT count(*) FROM contributions WHERE funding_request_id=fr_id)<>1 THEN RAISE EXCEPTION 'treasury contribution duplicated'; END IF;
 IF (SELECT balance_cents FROM ledger_balances WHERE account_id=escrow_id) IS DISTINCT FROM 100001::numeric THEN RAISE EXCEPTION 'escrow mismatch'; END IF;
 IF (SELECT balance_cents FROM ledger_balances WHERE account_id=treasury_id) IS DISTINCT FROM before_balance THEN RAISE EXCEPTION 'treasury balance mismatch'; END IF;
 exposure_after:=staff_treasury_exposure(checker_id);
 IF (exposure_after->>'grossContributionCents')::numeric IS DISTINCT FROM (exposure_before->>'grossContributionCents')::numeric+5000 OR
 (exposure_after->>'outstandingPrincipalCents')::numeric IS DISTINCT FROM (exposure_before->>'outstandingPrincipalCents')::numeric+5000 OR
 (exposure_after->>'treasuryBalanceCents')::numeric IS DISTINCT FROM before_balance OR
 exposure_after->>'refundCents' IS DISTINCT FROM exposure_before->>'refundCents' OR
 exposure_after->>'postedSettlementPrincipalCents' IS DISTINCT FROM exposure_before->>'postedSettlementPrincipalCents' OR
 exposure_after->>'reserveBalanceCents' IS DISTINCT FROM exposure_before->>'reserveBalanceCents' OR
 exposure_after->>'unmatchedCount' IS DISTINCT FROM '0' THEN RAISE EXCEPTION 'treasury exposure after funding/replay mismatch'; END IF;
 -- An exact draft allocation is not a posted settlement. Roll back this
 -- nested fixture before testing cancellation, without disabling any guard.
 BEGIN
  SELECT id INTO draft_contribution FROM contributions WHERE funding_request_id=fr_id;
  INSERT INTO settlements(listing_id,listing_version_id,created_by) VALUES(listing_id_v,version_id_v,staff_id) RETURNING id INTO draft_id;
  INSERT INTO settlement_versions(settlement_id,listing_id,revision,financial_rule_version_id,calculation_version,capital_cents,paid_cost_cents,received_sale_cents,gross_cents,fee_cents,net_cents,manager_share_cents,pool_cents,escrow_balance_cents,input_snapshot,input_hash,proposed_by)
  VALUES(draft_id,listing_id_v,1,rule_id,'synthetic',100001,0,0,0,0,0,0,0,100001,'{}',repeat('a',64),staff_id) RETURNING id INTO draft_version;
  INSERT INTO settlement_allocations(settlement_version_id,listing_id,contribution_id,capital_cents,profit_loss_cents,payout_cents)
  VALUES(draft_version,listing_id_v,draft_contribution,5000,0,5000);
  IF staff_treasury_exposure(checker_id)->>'outstandingPrincipalCents' IS DISTINCT FROM exposure_after->>'outstandingPrincipalCents' OR staff_treasury_exposure(checker_id)->>'postedSettlementPrincipalCents' IS DISTINCT FROM exposure_after->>'postedSettlementPrincipalCents' THEN RAISE EXCEPTION 'draft allocation changed recorded principal'; END IF;
  RAISE EXCEPTION USING ERRCODE='ZX001',MESSAGE='rollback synthetic draft';
 EXCEPTION WHEN SQLSTATE 'ZX001' THEN NULL;
 END;
 -- Synthetic original-source cancellation in this rollback-only fixture.
 result:=cancellation_command(staff_id,listing_id_v,NULL,(SELECT version FROM listings WHERE id=listing_id_v),'propose','Synthetic treasury reversal');
 result:=cancellation_command(checker_id,listing_id_v,(result->>'id')::uuid,1,'approve','Independent synthetic review');
 UPDATE system_settings SET value='true'::jsonb WHERE key='finance.cancellation_refunds_enabled';
 result:=cancellation_command(checker_id,listing_id_v,(result->>'id')::uuid,2,'execute','Synthetic treasury reversal');
 replay:=cancellation_command(checker_id,listing_id_v,(result->>'id')::uuid,2,'execute','Synthetic replay');
 IF replay->>'replayed' IS DISTINCT FROM 'true' THEN RAISE EXCEPTION 'treasury cancellation replay mismatch'; END IF;
 exposure_after:=staff_treasury_exposure(checker_id);
 IF (exposure_after->>'grossContributionCents')::numeric IS DISTINCT FROM (exposure_before->>'grossContributionCents')::numeric+5000 OR
 (exposure_after->>'refundCents')::numeric IS DISTINCT FROM (exposure_before->>'refundCents')::numeric+5000 OR
 exposure_after->>'outstandingPrincipalCents' IS DISTINCT FROM exposure_before->>'outstandingPrincipalCents' OR
 exposure_after->>'postedSettlementPrincipalCents' IS DISTINCT FROM exposure_before->>'postedSettlementPrincipalCents' OR
 (exposure_after->>'treasuryBalanceCents')::numeric IS DISTINCT FROM before_balance+5000 OR
 exposure_after->>'reserveBalanceCents' IS DISTINCT FROM exposure_before->>'reserveBalanceCents' OR
 exposure_after->>'unmatchedCount' IS DISTINCT FROM '0' OR
 (SELECT balance_cents FROM ledger_balances WHERE account_id=escrow_id) IS DISTINCT FROM 0::numeric THEN RAISE EXCEPTION 'treasury exposure after original-source reversal mismatch'; END IF;
END $$;
ROLLBACK;
