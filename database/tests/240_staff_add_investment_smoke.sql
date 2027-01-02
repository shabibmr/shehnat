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

 x:=staff_investment_options(fin,investor_party);
 IF NOT (x->>'enabled')::boolean OR x#>>'{investor,walletBalanceCents}'<>'100000' OR x#>'{investor,blockedReason}'<>'null'::jsonb OR NOT EXISTS(SELECT 1 FROM jsonb_array_elements(x->'deals') k WHERE k->>'listingId'=listing_id_v::text AND k->>'remainingCents'='80000') THEN RAISE EXCEPTION 'options %',x; END IF;
 BEGIN PERFORM staff_investment_options(rev,investor_party); RAISE EXCEPTION 'reviewer options'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 d:=pg_temp.consent(fin,investor_party);

 -- Limits, wrong terms, another person's consent and the money switch.
 BEGIN PERFORM staff_investment_record(fin,investor_party,listing_id_v,version_id_v,80001,current_date-1,d,'k1','r'); RAISE EXCEPTION 'no error'; EXCEPTION WHEN check_violation THEN IF SQLERRM<>'amount_outside_limits' THEN RAISE; END IF; END;
 BEGIN PERFORM staff_investment_record(fin,investor_party,listing_id_v,version_id_v,9999,current_date-1,d,'k1','r'); RAISE EXCEPTION 'no error'; EXCEPTION WHEN check_violation THEN IF SQLERRM<>'amount_outside_limits' THEN RAISE; END IF; END;
 BEGIN PERFORM staff_investment_record(fin,investor_party,listing_id_v,uuidv7(),50000,current_date-1,d,'k1','r'); RAISE EXCEPTION 'no error'; EXCEPTION WHEN check_violation THEN IF SQLERRM<>'deal_terms_changed' THEN RAISE; END IF; END;
 BEGIN PERFORM staff_investment_record(fin,other_party,listing_id_v,version_id_v,50000,current_date-1,d,'k1','r'); RAISE EXCEPTION 'no error'; EXCEPTION WHEN check_violation THEN IF SQLERRM<>'wallet_too_low' THEN RAISE; END IF; END;
 BEGIN PERFORM staff_investment_record(fin2,investor_party,listing_id_v,version_id_v,50000,current_date-1,d,'k1','r'); RAISE EXCEPTION 'no error'; EXCEPTION WHEN check_violation THEN IF SQLERRM<>'invalid_investment_consent' THEN RAISE; END IF; END;
 BEGIN PERFORM staff_investment_record(fin,investor_party,listing_id_v,version_id_v,50000,current_date+5,d,'k1','r'); RAISE EXCEPTION 'future consent'; EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 UPDATE system_settings SET value='false'::jsonb WHERE key='finance.internal_funding_enabled';
 BEGIN PERFORM staff_investment_record(fin,investor_party,listing_id_v,version_id_v,50000,current_date-1,d,'k1','r'); RAISE EXCEPTION 'switch off'; EXCEPTION WHEN object_not_in_prerequisite_state THEN NULL; END;
 UPDATE system_settings SET value='true'::jsonb WHERE key='finance.internal_funding_enabled';

 x:=staff_investment_record(fin,investor_party,listing_id_v,version_id_v,50000,current_date-1,d,'k1','r'); s:=(x->>'id')::uuid;
 IF NOT (staff_investment_record(fin,investor_party,listing_id_v,version_id_v,50000,current_date-1,d,'k1','r')->>'replayed')::boolean THEN RAISE EXCEPTION 'record replay'; END IF;
 BEGIN PERFORM staff_investment_record(fin,investor_party,listing_id_v,version_id_v,50001,current_date-1,d,'k1','r'); RAISE EXCEPTION 'conflict'; EXCEPTION WHEN serialization_failure THEN NULL; END;
 BEGIN PERFORM staff_investment_record(fin,investor_party,listing_id_v,version_id_v,20000,current_date-1,d,'k2','r'); RAISE EXCEPTION 'no error'; EXCEPTION WHEN check_violation THEN IF SQLERRM<>'invalid_investment_consent' THEN RAISE; END IF; END;
 IF staff_investment_wallet_balance(investor_party)<>100000 THEN RAISE EXCEPTION 'recording moved money'; END IF;
 IF (staff_investment_detail(fin,s)->>'canApprove')::boolean OR NOT (staff_investment_detail(fin2,s)->>'canApprove')::boolean THEN RAISE EXCEPTION 'who can approve'; END IF;

 -- Not by the recorder, a reviewer, without confirming consent, with a stale version, or while restricted.
 BEGIN PERFORM staff_investment_decide(fin,s,1,'approve',NULL,true,'r'); RAISE EXCEPTION 'self approval'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 BEGIN PERFORM staff_investment_decide(rev,s,1,'approve',NULL,true,'r'); RAISE EXCEPTION 'reviewer approval'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 BEGIN PERFORM staff_investment_decide(fin2,s,1,'approve',NULL,false,'r'); RAISE EXCEPTION 'no error'; EXCEPTION WHEN check_violation THEN IF SQLERRM<>'consent_confirmation_required' THEN RAISE; END IF; END;
 BEGIN PERFORM staff_investment_decide(fin2,s,2,'approve',NULL,true,'r'); RAISE EXCEPTION 'stale'; EXCEPTION WHEN serialization_failure THEN NULL; END;
 BEGIN UPDATE parties SET status='suspended' WHERE id=investor_party; PERFORM staff_investment_decide(fin2,s,1,'approve',NULL,true,'r'); RAISE EXCEPTION 'no error'; EXCEPTION WHEN check_violation THEN IF SQLERRM<>'party_not_eligible' THEN RAISE; END IF; END;
 -- The guard still refuses a contribution by staff that no pending entry covers.
 j:=ledger_post('listing_investor_funding','loose:'||s,jsonb_build_array(jsonb_build_object('account_id',investor_wallet,'amount_cents','-10000'),jsonb_build_object('account_id',escrow_id,'amount_cents','10000')),listing_id_v::text,NULL,fin2);
 BEGIN INSERT INTO contributions(listing_id,listing_version_id,source,party_id,source_account_id,amount_cents,ledger_transaction_id,created_by) VALUES(listing_id_v,version_id_v,'investor',investor_party,investor_wallet,10000,j,fin2); RAISE EXCEPTION 'loose accepted' USING ERRCODE='P0099'; EXCEPTION WHEN raise_exception OR check_violation THEN NULL; END;
 PERFORM ledger_post('synthetic_test_credit','undo:'||s,jsonb_build_array(jsonb_build_object('account_id',escrow_id,'amount_cents','-10000'),jsonb_build_object('account_id',investor_wallet,'amount_cents','10000')));

 x:=staff_investment_decide(fin2,s,1,'approve',NULL,true,'r');
 IF x->>'status'<>'approved' OR NOT (staff_investment_decide(fin2,s,1,'approve',NULL,true,'r')->>'replayed')::boolean THEN RAISE EXCEPTION 'approve %',x; END IF;
 SELECT contribution_id INTO c FROM staff_investments WHERE id=s;
 IF staff_investment_wallet_balance(investor_party)<>50000 OR (SELECT balance_cents FROM ledger_balances WHERE account_id=escrow_id)<>70001 OR (SELECT count(*) FROM contributions WHERE listing_id=listing_id_v AND source='investor')<>1 THEN RAISE EXCEPTION 'money moved wrongly'; END IF;
 IF NOT EXISTS(SELECT 1 FROM contributions k JOIN ledger_transactions t ON t.id=k.ledger_transaction_id WHERE k.id=c AND k.created_by=fin2 AND t.created_by=fin2 AND t.kind='listing_investor_funding' AND t.reference=listing_id_v::text) THEN RAISE EXCEPTION 'attribution'; END IF;
 IF NOT EXISTS(SELECT 1 FROM investment_review_receipts WHERE contribution_id=c AND review#>>'{staffInvestment,recordedBy}'=fin::text) OR NOT EXISTS(SELECT 1 FROM outbox_events WHERE dedupe_key='contribution:'||c)
  OR (SELECT count(*) FROM audit_logs WHERE entity_id=s AND action IN ('staff_investment.record','staff_investment.approve'))<>2 THEN RAISE EXCEPTION 'evidence missing'; END IF;
 BEGIN UPDATE staff_investments SET amount_cents=1 WHERE id=s; RAISE EXCEPTION 'mutable'; EXCEPTION WHEN check_violation THEN NULL; END;
 IF staff_investor_transaction(fin,investor_party,(SELECT ledger_transaction_id FROM contributions WHERE id=c))->>'postedBy' IS NULL THEN RAISE EXCEPTION 'posted by'; END IF;

 -- Rejection needs a reason and moves nothing.
 d2:=pg_temp.consent(fin,investor_party); s:=(staff_investment_record(fin,investor_party,listing_id_v,version_id_v,10000,current_date,d2,'k3','r')->>'id')::uuid;
 BEGIN PERFORM staff_investment_decide(fin2,s,1,'reject',' ',false,'r'); RAISE EXCEPTION 'no reason'; EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 PERFORM staff_investment_decide(fin2,s,1,'reject','Signature missing',false,'r');
 BEGIN PERFORM staff_investment_decide(fin2,s,1,'approve',NULL,true,'r'); RAISE EXCEPTION 'approved after reject'; EXCEPTION WHEN serialization_failure THEN NULL; END;
 IF staff_investment_wallet_balance(investor_party)<>50000 THEN RAISE EXCEPTION 'reject moved money'; END IF;
 IF staff_investment_authorizes(investor_party,listing_id_v,version_id_v,10000,fin2,j) THEN RAISE EXCEPTION 'authorizes loose'; END IF;
END $$;
ROLLBACK;
