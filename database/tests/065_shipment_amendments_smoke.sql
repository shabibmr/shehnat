BEGIN;
SET LOCAL search_path=public,pg_catalog;
DO $$
DECLARE
 staff_id uuid; manager_user uuid; investor_user uuid; other_user uuid;
 manager_party uuid; investor_party uuid; other_party uuid;
 origin uuid; destination uuid; category uuid; rule_id uuid;
 listing_id_v uuid; version_id_v uuid; shipment_id_v uuid; workflow_id_v uuid; step_id_v uuid; subject_id_v uuid; request_id_v uuid;
 manager_wallet uuid; investor_wallet uuid; other_wallet uuid; external_id uuid; escrow_id uuid;
 result jsonb; replay jsonb; denied boolean; n int; stage_id_v uuid;
 second_shipment uuid; finance_user uuid; sale_id_v uuid; receipt_request uuid; invoice_doc uuid; receipt_doc uuid; shortfall_doc uuid; shortfall_id uuid; before_balance bigint; before_journals bigint; receipt_journal uuid; expense_journal uuid; payment_request uuid; exception_request uuid;
 source_receipt uuid; second_receipt uuid; target_a uuid; target_b uuid; target_unplanned uuid; allocation_a uuid; allocation_b uuid; allocation_c uuid; allocation_d uuid; allocation_unused uuid; allocation_doc uuid; target_doc uuid; baseline bigint; paid_id uuid;
 overrun_expense uuid; overrun_id uuid; stale_id uuid; zero_id uuid; budget_expense uuid; budget_id uuid; treasury_id uuid; treasury_before bigint; overrun_baseline bigint; gap bigint; overrun_contribution uuid; reserved_id uuid; approval_journals bigint;
 proof uuid; incident_doc uuid; step2 uuid; step3 uuid; step4 uuid; step5 uuid; extra_step uuid; change_a uuid; change_b uuid; incident_v uuid; delay_v uuid; run_v integer; plan_v integer; original_plan jsonb; financial_before jsonb; financial_after jsonb; notice record; claimed_notice record; notice_count integer; inbox_id uuid; inbox_result jsonb; report_reference jsonb; report_start timestamptz; report_run integer; prior_notice_token uuid;
BEGIN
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
 INSERT INTO shipments(listing_version_id,shipment_number,name,planned_start_days,expected_goods_cost_cents,expected_sale_cents) VALUES(version_id_v,1,'Synthetic shipment',0,50001,65000) RETURNING id INTO shipment_id_v;
 FOR n IN 1..5 LOOP
   SELECT id INTO stage_id_v FROM shipment_stages WHERE stage_no=n;
   INSERT INTO shipment_steps(shipment_id,sequence_no,name,owner_kind,planned_duration_days,stage_id) VALUES(shipment_id_v,n,'Test stage '||n,'manager',1,stage_id_v);
 END LOOP;
 INSERT INTO shipments(listing_version_id,shipment_number,name,planned_start_days,expected_goods_cost_cents,expected_sale_cents) VALUES(version_id_v,2,'Second shipment',0,50000,65000) RETURNING id INTO second_shipment;
 FOR n IN 1..5 LOOP
 SELECT id INTO stage_id_v FROM shipment_stages WHERE stage_no=n;
 INSERT INTO shipment_steps(shipment_id,sequence_no,name,owner_kind,planned_duration_days,stage_id) VALUES(second_shipment,n,'Second stage '||n,'manager',1,stage_id_v);
 END LOOP;
 INSERT INTO shipment_steps(shipment_id,sequence_no,name,owner_kind,planned_duration_days,stage_id) SELECT second_shipment,6,'Extra stage 5','manager',0,id FROM shipment_stages WHERE stage_no=5 RETURNING id INTO extra_step;
 PERFORM trade_submit_draft(listing_id_v,manager_user,2);
 UPDATE approval_workflows SET status='published',published_at=now() WHERE code='listing_review' AND status='draft';
 SELECT id INTO workflow_id_v FROM approval_workflows WHERE code='listing_review' AND status='published';
 SELECT id INTO step_id_v FROM approval_workflow_steps WHERE workflow_id=workflow_id_v ORDER BY sequence_no LIMIT 1;
 INSERT INTO approval_subjects(subject_type,listing_version_id) VALUES('listing_review',version_id_v) RETURNING id INTO subject_id_v;
 INSERT INTO approval_requests(subject_id,subject_type,workflow_id,requested_by,current_step_id) VALUES(subject_id_v,'listing_review',workflow_id_v,manager_user,step_id_v) RETURNING id INTO request_id_v;
 INSERT INTO listing_market_assessments(listing_version_id,assessed_by,market_price_cents,assessment,outcome) VALUES(version_id_v,staff_id,130000,'Synthetic test only','acceptable');
 -- A limit reduced after submission must prevent final approval and escrow creation.
 UPDATE manager_profiles SET exposure_limit=100000 WHERE party_id=manager_party;
 denied:=false;
 BEGIN
  INSERT INTO approval_actions(request_id,workflow_id,step_id,actor_id,action) VALUES(request_id_v,workflow_id_v,step_id_v,staff_id,'approve');
 EXCEPTION WHEN raise_exception THEN
 IF SQLERRM<>'manager exposure limit exceeded at approval' THEN RAISE; END IF;
 denied:=true;
 END;
 IF NOT denied OR (SELECT status FROM listings WHERE id=listing_id_v)<>'in_review' OR (SELECT status FROM approval_requests WHERE id=request_id_v)<>'pending' OR EXISTS(SELECT 1 FROM ledger_accounts WHERE listing_id=listing_id_v) THEN RAISE EXCEPTION 'failed exposure validation did not roll back'; END IF;
 UPDATE manager_profiles SET exposure_limit=1000000 WHERE party_id=manager_party;
  PERFORM listing_decide_review(staff_id,request_id_v,1,'approve',NULL);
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
 denied:=false;
 BEGIN PERFORM fund_listing(listing_id_v,investor_user,'investor',100001,'insufficient'); EXCEPTION WHEN raise_exception THEN IF SQLERRM<>'insufficient funds' THEN RAISE; END IF; denied:=true; END;
 IF NOT denied OR EXISTS(SELECT 1 FROM ledger_transactions WHERE idempotency_key='fund:'||investor_user||':insufficient') THEN RAISE EXCEPTION 'insufficient funds not atomic'; END IF;
 result:=fund_listing(listing_id_v,investor_user,'investor',75000,'investment-1');
 replay:=fund_listing(listing_id_v,investor_user,'investor',75000,'investment-1');
 IF replay->>'contributionId'<>result->>'contributionId' OR replay->>'remainingCents'<>'5000' THEN RAISE EXCEPTION 'investor replay mismatch'; END IF;
 denied:=false;
 BEGIN PERFORM fund_listing(listing_id_v,investor_user,'investor',75001,'investment-1'); EXCEPTION WHEN raise_exception THEN IF SQLERRM<>'funding idempotency conflict' THEN RAISE; END IF; denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'changed replay accepted'; END IF;
 denied:=false;
 BEGIN PERFORM fund_listing(listing_id_v,other_user,'investor',5001,'oversubscription'); EXCEPTION WHEN raise_exception THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'oversubscription accepted'; END IF;
 denied:=false;
 BEGIN PERFORM fund_listing(listing_id_v,other_user,'investor',4999,'below-minimum'); EXCEPTION WHEN raise_exception THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'below minimum accepted'; END IF;
 PERFORM fund_listing(listing_id_v,other_user,'investor',5000,'exact-remainder');
 IF (SELECT balance_cents FROM ledger_balances WHERE account_id=escrow_id) IS DISTINCT FROM 100001::numeric THEN RAISE EXCEPTION 'escrow balance incorrect'; END IF;
 IF (SELECT count(*) FROM contributions WHERE listing_id=listing_id_v)<>3 THEN RAISE EXCEPTION 'contribution count incorrect'; END IF;
 IF (SELECT balance_cents FROM ledger_balances WHERE account_id=manager_wallet) IS DISTINCT FROM 10000::numeric THEN RAISE EXCEPTION 'manager wallet mismatch'; END IF;
 IF (SELECT balance_cents FROM ledger_balances WHERE account_id=investor_wallet) IS DISTINCT FROM 25000::numeric THEN RAISE EXCEPTION 'investor wallet mismatch'; END IF;
 IF (SELECT balance_cents FROM ledger_balances WHERE account_id=other_wallet) IS DISTINCT FROM 85000::numeric THEN RAISE EXCEPTION 'other wallet mismatch'; END IF;
 result:=staff_funding_reconciliation(staff_id,listing_id_v);
 IF result->>'fundingOnlyBalanceMatches'<>'true' OR result->>'unmatchedContributionCount'<>'0' THEN RAISE EXCEPTION 'reconciliation mismatch'; END IF;
 denied:=false; BEGIN PERFORM staff_funding_reconciliation(investor_user,listing_id_v); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'customer reconciliation access'; END IF;
 denied:=false; BEGIN PERFORM shipment_execute(staff_id,shipment_id_v,NULL,0,'activate','[]'); EXCEPTION WHEN object_not_in_prerequisite_state THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'closed shipment gate accepted'; END IF;
 UPDATE system_settings SET value='true'::jsonb WHERE key='trade.shipment_execution_enabled';
 result:=shipment_execute(staff_id,shipment_id_v,NULL,0,'activate','[]');
 IF result->>'version'<>'1' THEN RAISE EXCEPTION 'activation failed'; END IF;
 SELECT id INTO step_id_v FROM shipment_steps WHERE shipment_id=shipment_id_v AND sequence_no=2;
 denied:=false; BEGIN PERFORM shipment_execute(manager_user,shipment_id_v,step_id_v,1,'start','[]'); EXCEPTION WHEN raise_exception THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'out of sequence accepted'; END IF;
 SELECT id INTO step_id_v FROM shipment_steps WHERE shipment_id=shipment_id_v AND sequence_no=1;
 result:=shipment_execute(manager_user,shipment_id_v,step_id_v,1,'start','[]');
 result:=shipment_execute(manager_user,shipment_id_v,step_id_v,2,'complete','[]');
 IF result->>'derivedStage'<>'1' OR NOT EXISTS(SELECT 1 FROM shipment_stage_history h JOIN shipment_stages s ON s.id=h.stage_id WHERE h.shipment_id=shipment_id_v AND s.stage_no=1) THEN RAISE EXCEPTION 'stage advancement failed'; END IF;
 denied:=false; BEGIN UPDATE shipment_steps SET name='changed' WHERE id=step_id_v; EXCEPTION WHEN raise_exception THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'approved plan mutable'; END IF;
 denied:=false; BEGIN PERFORM shipment_execution_read(investor_user,shipment_id_v); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'investor execution detail access'; END IF;
 SELECT id INTO category FROM expense_categories WHERE is_active ORDER BY id LIMIT 1;
 INSERT INTO documents(owner_party_id,document_type,created_by) VALUES(manager_party,'expense_evidence',manager_user) RETURNING id INTO subject_id_v;
 INSERT INTO document_versions(document_id,revision,original_filename,mime_type,size_bytes,sha256,storage_key,encryption_key_id,scan_status,uploaded_by) VALUES(subject_id_v,1,'synthetic.pdf','application/pdf',10,repeat('a',64),uuidv7()::text,'test','clean',manager_user) RETURNING id INTO request_id_v;
 result:=expense_propose(manager_user,shipment_id_v,NULL,category,'goods','Synthetic purchase',1000,request_id_v,'expense-test');
 subject_id_v:=(result->>'id')::uuid;
 replay:=expense_propose(manager_user,shipment_id_v,NULL,category,'goods','Synthetic purchase',1000,request_id_v,'expense-test');
 IF replay->>'replayed'<>'true' OR replay->>'id'<>result->>'id' THEN RAISE EXCEPTION 'expense replay failed'; END IF;
 denied:=false; BEGIN PERFORM expense_decide(manager_user,subject_id_v,1,'approve','Denied',NULL); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'self approval accepted'; END IF;
 result:=expense_decide(staff_id,subject_id_v,1,'approve','Synthetic approval',NULL);
 denied:=false; BEGIN PERFORM expense_decide(staff_id,subject_id_v,2,'pay','Synthetic payment','test-ref'); EXCEPTION WHEN object_not_in_prerequisite_state THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'expense gate bypass'; END IF;
 UPDATE system_settings SET value='true'::jsonb WHERE key='finance.expense_payments_enabled';
 result:=expense_decide(staff_id,subject_id_v,2,'pay','Synthetic payment','test-ref');
 IF result->>'status'<>'closed' OR (SELECT balance_cents FROM ledger_balances WHERE account_id=escrow_id)<>99001 THEN RAISE EXCEPTION 'expense reconciliation failed'; END IF;
 replay:=expense_decide(staff_id,subject_id_v,2,'pay','Synthetic payment','test-ref');
 IF replay->>'replayed'<>'true' OR replay->>'journalId'<>result->>'journalId' THEN RAISE EXCEPTION 'payment replay failed'; END IF;

 -- Second shipment can activate after a verified expense changed listing escrow.
 result:=shipment_execute(staff_id,second_shipment,NULL,0,'activate','[]');
 IF result->>'version'<>'1' THEN RAISE EXCEPTION 'second shipment activation failed'; END IF;
 INSERT INTO users(email,password_hash,account_type,status) VALUES('sale-finance-'||uuidv7()||'@example.invalid','test','staff','active') RETURNING id INTO finance_user;
 INSERT INTO user_roles(user_id,role_id) SELECT finance_user,id FROM roles WHERE code='finance';
 INSERT INTO sale_receiving_accounts VALUES('synthetic-bank',true);
 result:=sale_evidence_upload(manager_user,shipment_id_v,'sale_invoice','invoice.pdf','application/pdf',10,repeat('a',64),repeat('1',64),'test');
 invoice_doc:=(result->>'documentVersionId')::uuid;
 result:=sale_evidence_upload(manager_user,shipment_id_v,'sale_receipt','receipt.pdf','application/pdf',10,repeat('b',64),repeat('2',64),'test');
 receipt_doc:=(result->>'documentVersionId')::uuid;
 result:=sale_evidence_upload(staff_id,shipment_id_v,'sale_shortfall','shortfall.pdf','application/pdf',10,repeat('c',64),repeat('3',64),'test');
 shortfall_doc:=(result->>'documentVersionId')::uuid;
 denied:=false; BEGIN PERFORM sale_propose(manager_user,second_shipment,'invoice-x',current_date,65000,invoice_doc); EXCEPTION WHEN check_violation THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'cross shipment evidence accepted'; END IF;
 SELECT balance_cents INTO before_balance FROM ledger_balances WHERE account_id=escrow_id;
 result:=sale_propose(manager_user,shipment_id_v,'invoice-1',current_date,65000,invoice_doc);
 sale_id_v:=(result->>'id')::uuid;
 replay:=sale_propose(manager_user,shipment_id_v,'invoice-1',current_date,65000,invoice_doc);
 IF replay->>'id'<>result->>'id' OR replay->>'replayed'<>'true' THEN RAISE EXCEPTION 'sale replay failed'; END IF;
 denied:=false; BEGIN PERFORM sale_propose(manager_user,shipment_id_v,'another-invoice',current_date,65000,invoice_doc); EXCEPTION WHEN serialization_failure THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'second sale accepted'; END IF;
 denied:=false; BEGIN PERFORM sale_confirm(manager_user,sale_id_v,1,'denied'); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'sale self approval accepted'; END IF;
 PERFORM sale_return(finance_user,sale_id_v,1,'Correct invoice evidence');
 denied:=false; BEGIN PERFORM sale_resubmit(investor_user,sale_id_v,2,'invoice-1',current_date,65000,invoice_doc); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'unauthorized invoice correction accepted'; END IF;
 PERFORM sale_resubmit(manager_user,sale_id_v,2,'invoice-corrected',current_date,65000,invoice_doc);
 PERFORM sale_confirm(finance_user,sale_id_v,3,'Verified synthetic invoice');
 denied:=false; BEGIN PERFORM sale_resubmit(manager_user,sale_id_v,4,'changed-confirmed',current_date,65000,invoice_doc); EXCEPTION WHEN serialization_failure THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'confirmed invoice mutated'; END IF;
 IF (SELECT balance_cents FROM ledger_balances WHERE account_id=escrow_id)<>before_balance THEN RAISE EXCEPTION 'invoice affected ledger'; END IF;
 result:=sale_receipt_submit(manager_user,sale_id_v,40000,now(),'synthetic-bank','bank-ref-1','Synthetic buyer',receipt_doc,'receipt-1');
 receipt_request:=(result->>'id')::uuid;
 IF (SELECT balance_cents FROM ledger_balances WHERE account_id=escrow_id)<>before_balance THEN RAISE EXCEPTION 'pending receipt affected ledger'; END IF;
 denied:=false; BEGIN PERFORM sale_receipt_decide(finance_user,receipt_request,1,'confirm','Verified credit'); EXCEPTION WHEN object_not_in_prerequisite_state THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'receipt gate bypass'; END IF;
 UPDATE system_settings SET value='true'::jsonb WHERE key='finance.sale_receipts_enabled';
 result:=sale_receipt_decide(finance_user,receipt_request,1,'confirm','Verified credit');
 IF (SELECT balance_cents FROM ledger_balances WHERE account_id=escrow_id)<>before_balance+40000 THEN RAISE EXCEPTION 'receipt not credited exactly'; END IF;
 replay:=sale_receipt_decide(finance_user,receipt_request,1,'confirm','Verified credit');
 IF replay->>'journalId'<>result->>'journalId' OR replay->>'replayed'<>'true' THEN RAISE EXCEPTION 'receipt replay failed'; END IF;
 receipt_journal:=(result->>'journalId')::uuid;
 SELECT ledger_transaction_id INTO STRICT expense_journal FROM expense_payments WHERE expense_id=subject_id_v;
 IF NOT EXISTS(SELECT 1 FROM external_incoming_payment_claims WHERE account_namespace='synthetic-bank' AND normalized_reference='bank-ref-1' AND journal_id=receipt_journal AND source_kind='shipment_receipt') THEN RAISE EXCEPTION 'shared payment claim missing'; END IF;
 denied:=false;
 BEGIN INSERT INTO external_incoming_payment_claims VALUES('synthetic-bank','bank-ref-1','wallet_topup',uuidv7(),expense_journal); EXCEPTION WHEN unique_violation THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'cross-module duplicate payment identity accepted'; END IF;
 denied:=false;
 BEGIN INSERT INTO external_incoming_payment_claims VALUES('synthetic-bank','other-reference','wallet_topup',uuidv7(),receipt_journal); EXCEPTION WHEN unique_violation THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'cross-module journal reuse accepted'; END IF;
 INSERT INTO payment_requests(party_id,provider_code,merchant_reference,amount_cents) VALUES(investor_party,'synthetic','ci-payment:'||uuidv7(),40000) RETURNING id INTO payment_request;
 denied:=false;
 BEGIN INSERT INTO payment_transactions(payment_request_id,provider_code,provider_transaction_ref,amount_cents,status,ledger_transaction_id,receiving_account_ref,verified_external_reference) VALUES(payment_request,'synthetic','wallet-payment-ref',40000,'credited',receipt_journal,'synthetic-bank','bank-ref-1'); EXCEPTION WHEN raise_exception THEN IF SQLERRM<>'payment credit adapter not enabled' THEN RAISE; END IF; denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'BE-17 opened wallet credit gate'; END IF;
 denied:=false; BEGIN PERFORM sale_receipt_submit(manager_user,sale_id_v,1,now(),'synthetic-bank','BANK-REF-1','Synthetic buyer',receipt_doc,'receipt-duplicate'); EXCEPTION WHEN unique_violation THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'duplicate external credit accepted'; END IF;
 SELECT count(*) INTO before_journals FROM ledger_transactions;
 result:=sale_receipt_submit(manager_user,sale_id_v,25001,now(),'synthetic-bank','bank-ref-over','Synthetic buyer',receipt_doc,'receipt-over');
 exception_request:=(result->>'id')::uuid;
 IF result->>'status' IS DISTINCT FROM 'reconciliation_required' OR NOT EXISTS(SELECT 1 FROM sale_payment_exceptions WHERE request_id=exception_request AND excess_cents=1) OR (SELECT count(*) FROM ledger_transactions)<>before_journals OR (SELECT balance_cents FROM ledger_balances WHERE account_id=escrow_id)<>before_balance+40000 THEN RAISE EXCEPTION 'overpayment was lost or credited'; END IF;
 replay:=sale_receipt_submit(manager_user,sale_id_v,25001,now(),'synthetic-bank','bank-ref-over','Synthetic buyer',receipt_doc,'receipt-over');
 IF replay->>'replayed' IS DISTINCT FROM 'true' OR replay->>'id' IS DISTINCT FROM exception_request::text OR replay->>'status' IS DISTINCT FROM 'reconciliation_required' THEN RAISE EXCEPTION 'exception replay failed'; END IF;
 denied:=false; BEGIN PERFORM sale_shortfall_propose(staff_id,sale_id_v,4,'Premature closure',shortfall_doc); EXCEPTION WHEN check_violation THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'unresolved exception did not block shortfall'; END IF;
 -- The report was erroneous, not a verified credit; independent rejection retains history.
 PERFORM sale_receipt_decide(finance_user,exception_request,1,'reject','Synthetic false bank observation');
 IF NOT EXISTS(SELECT 1 FROM sale_payment_exceptions WHERE request_id=exception_request) THEN RAISE EXCEPTION 'exception history removed'; END IF;
 -- Stage progression does not depend on receiving cash.
 FOR n IN 2..5 LOOP
 SELECT id INTO step_id_v FROM shipment_steps WHERE shipment_id=shipment_id_v AND sequence_no=n;
 PERFORM shipment_execute(manager_user,shipment_id_v,step_id_v,2*n-1,'start','[]');
 PERFORM shipment_execute(manager_user,shipment_id_v,step_id_v,2*n,'complete','[]');
 END LOOP;
 result:=sale_read(manager_user,shipment_id_v);
 IF result->>'operationalStage'<>'5' OR result->'sale'->>'collectionStatus'<>'partially_paid' THEN RAISE EXCEPTION 'operational collection status coupled'; END IF;
 SELECT count(*) INTO before_journals FROM ledger_transactions;
 result:=sale_shortfall_propose(staff_id,sale_id_v,4,'Synthetic agreed shortfall',shortfall_doc);
 shortfall_id:=(result->>'id')::uuid;
 IF result->>'amountCents'<>'25000' THEN RAISE EXCEPTION 'shortfall amount mismatch'; END IF;
 denied:=false; BEGIN PERFORM sale_shortfall_decide(staff_id,shortfall_id,'approve','Self approval'); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'shortfall self approval accepted'; END IF;
 PERFORM sale_shortfall_decide(finance_user,shortfall_id,'approve','Synthetic verified closure');
 result:=sale_read(manager_user,shipment_id_v);
 IF result->'sale'->>'collectionStatus'<>'closed_with_shortfall' OR result->'sale'->>'outstandingCents'<>'0' OR (SELECT count(*) FROM ledger_transactions)<>before_journals OR (SELECT balance_cents FROM ledger_balances WHERE account_id=escrow_id)<>before_balance+40000 THEN RAISE EXCEPTION 'shortfall created fictitious cash'; END IF;
 PERFORM sale_shortfall_decide(finance_user,shortfall_id,'reopen','Late credit');
 result:=sale_receipt_submit(manager_user,sale_id_v,25000,now(),'synthetic-bank','bank-ref-2','Synthetic buyer',receipt_doc,'receipt-2');
 PERFORM sale_receipt_decide(finance_user,(result->>'id')::uuid,1,'confirm','Verified second credit');
 result:=sale_read(manager_user,shipment_id_v);
 IF result->'sale'->>'collectionStatus'<>'fully_paid' OR (SELECT balance_cents FROM ledger_balances WHERE account_id=escrow_id)<>before_balance+65000 THEN RAISE EXCEPTION 'full collection reconciliation failed'; END IF;

 result:=investor_listing_progress(investor_user,listing_id_v);
 IF result->'shipments'->0->'collection'->>'collectionStatus' IS DISTINCT FROM 'fully_paid' OR result->'shipments'->0->'collection'->>'receivedCents' IS DISTINCT FROM '65000' OR result::text LIKE '%bank-ref-%' OR result::text LIKE '%evidenceVersionId%' THEN RAISE EXCEPTION 'investor collection projection failed'; END IF;
 result:=sale_listing_reconciliation(finance_user,listing_id_v);
 IF result->>'reconciliationStatus' IS DISTINCT FROM 'matched' OR result->>'expectedEscrowCents' IS DISTINCT FROM (before_balance+65000)::text OR result->>'settlementAuthorized' IS DISTINCT FROM 'false' THEN RAISE EXCEPTION 'listing reconciliation failed'; END IF;
 denied:=false; BEGIN PERFORM sale_listing_reconciliation(investor_user,listing_id_v); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'investor accessed staff reconciliation'; END IF;

 -- BE-18: reuse only verified receipt cash across different shipments.
 SELECT id INTO STRICT source_receipt FROM shipment_sale_receipts WHERE sale_id=sale_id_v AND amount_cents=40000;
 SELECT id INTO STRICT second_receipt FROM shipment_sale_receipts WHERE sale_id=sale_id_v AND amount_cents=25000;
 INSERT INTO documents(owner_party_id,document_type,created_by) VALUES(manager_party,'expense_evidence',manager_user) RETURNING id INTO request_id_v;
 INSERT INTO document_versions(document_id,revision,original_filename,mime_type,size_bytes,sha256,storage_key,encryption_key_id,scan_status,uploaded_by) VALUES(request_id_v,1,'synthetic-target.pdf','application/pdf',10,repeat('d',64),uuidv7()::text,'test','clean',manager_user) RETURNING id INTO target_doc;
 result:=sale_evidence_upload(manager_user,second_shipment,'proceeds_evidence','allocation.pdf','application/pdf',10,repeat('e',64),repeat('4',64),'test');
 allocation_doc:=(result->>'documentVersionId')::uuid;
 result:=expense_propose(manager_user,second_shipment,NULL,category,'goods','Second shipment purchase A',30000,target_doc,'target-a');
 target_a:=(result->>'id')::uuid;
 result:=expense_propose(manager_user,second_shipment,NULL,category,'goods','Second shipment purchase B',20000,target_doc,'target-b');
 target_b:=(result->>'id')::uuid;
 result:=expense_propose(manager_user,second_shipment,NULL,category,'unplanned','Synthetic unplanned',1000,target_doc,'unplanned');
 target_unplanned:=(result->>'id')::uuid;
 SELECT balance_cents INTO baseline FROM ledger_balances WHERE account_id=escrow_id;
 SELECT count(*) INTO before_journals FROM ledger_transactions;
 denied:=false; BEGIN PERFORM proceeds_propose(manager_user,source_receipt,subject_id_v,1,'Same shipment',allocation_doc,'same-shipment'); EXCEPTION WHEN check_violation THEN IF SQLERRM<>'proceeds must be for another shipment in same listing' THEN RAISE; END IF; denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'same-shipment allocation accepted'; END IF;
 denied:=false; BEGIN PERFORM proceeds_propose(investor_user,source_receipt,target_a,1000,'Denied',allocation_doc,'investor'); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'investor allocation accepted'; END IF;
 denied:=false; BEGIN PERFORM proceeds_propose(manager_user,source_receipt,target_a,1000,'Wrong evidence',invoice_doc,'wrong-doc'); EXCEPTION WHEN check_violation THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'wrong shipment evidence accepted'; END IF;
 denied:=false; BEGIN PERFORM proceeds_propose(manager_user,source_receipt,target_unplanned,1000,'Unplanned',allocation_doc,'unplanned-proceeds'); EXCEPTION WHEN check_violation THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'unplanned expense bypassed overrun policy'; END IF;
 result:=proceeds_propose(manager_user,source_receipt,target_a,25000,'Allocation A',allocation_doc,'allocation-a');
 allocation_a:=(result->>'id')::uuid;
 replay:=proceeds_propose(manager_user,source_receipt,target_a,25000,'Allocation A',allocation_doc,'allocation-a');
 IF replay->>'replayed' IS DISTINCT FROM 'true' OR replay->>'id' IS DISTINCT FROM allocation_a::text THEN RAISE EXCEPTION 'allocation replay failed'; END IF;
 denied:=false; BEGIN PERFORM proceeds_propose(manager_user,source_receipt,target_a,25001,'Allocation A',allocation_doc,'allocation-a'); EXCEPTION WHEN serialization_failure THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'changed allocation replay accepted'; END IF;
 result:=proceeds_propose(manager_user,source_receipt,target_b,20000,'Allocation B',allocation_doc,'allocation-b');
 allocation_b:=(result->>'id')::uuid;
 denied:=false; BEGIN PERFORM proceeds_decide(finance_user,allocation_a,1,'approve','Gate closed'); EXCEPTION WHEN object_not_in_prerequisite_state THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'proceeds gate bypassed'; END IF;
 UPDATE system_settings SET value='true'::jsonb WHERE key='finance.sale_proceeds_enabled';
 denied:=false; BEGIN PERFORM proceeds_decide(manager_user,allocation_a,1,'approve','Self approval'); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'self approved allocation'; END IF;
 result:=proceeds_decide(finance_user,allocation_a,1,'approve','Verified A');
 replay:=proceeds_decide(finance_user,allocation_a,1,'approve','Verified A');
 IF replay->>'replayed' IS DISTINCT FROM 'true' THEN RAISE EXCEPTION 'decision replay failed'; END IF;
 denied:=false; BEGIN PERFORM proceeds_decide(finance_user,allocation_b,1,'approve','Overallocate'); EXCEPTION WHEN check_violation THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'receipt double reservation accepted'; END IF;
 result:=proceeds_read(finance_user,listing_id_v,0);
 IF result->>'reservedCents' IS DISTINCT FROM '25000' OR result->>'availableCents' IS DISTINCT FROM '40000' THEN RAISE EXCEPTION 'receipt reservation mismatch'; END IF;
 PERFORM proceeds_decide(finance_user,allocation_a,2,'cancel','Release A');
 PERFORM proceeds_decide(finance_user,allocation_b,1,'approve','Verified B');
 result:=proceeds_propose(manager_user,source_receipt,target_a,20000,'Remaining first receipt',allocation_doc,'allocation-c');
 allocation_c:=(result->>'id')::uuid;
 PERFORM proceeds_decide(finance_user,allocation_c,1,'approve','Verified C');
 denied:=false; BEGIN PERFORM proceeds_propose(manager_user,second_receipt,target_a,10001,'Over target',allocation_doc,'over-target'); EXCEPTION WHEN check_violation THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'target expense overreserved'; END IF;
 result:=proceeds_propose(manager_user,second_receipt,target_a,10000,'Second source',allocation_doc,'allocation-d');
 allocation_d:=(result->>'id')::uuid;
 PERFORM proceeds_decide(finance_user,allocation_d,1,'approve','Verified D');
 IF (SELECT balance_cents FROM ledger_balances WHERE account_id=escrow_id)<>baseline OR (SELECT count(*) FROM ledger_transactions)<>before_journals THEN RAISE EXCEPTION 'reservation approval created ledger movement'; END IF;
 PERFORM expense_decide(finance_user,target_a,1,'approve','Approve expense A',NULL);
 PERFORM expense_decide(finance_user,target_b,1,'approve','Approve expense B',NULL);
 UPDATE system_settings SET value='false'::jsonb WHERE key='finance.sale_proceeds_enabled';
 denied:=false; BEGIN PERFORM expense_decide(finance_user,target_a,2,'pay','Gated consumption','proceeds-pay-a'); EXCEPTION WHEN object_not_in_prerequisite_state THEN denied:=true; END;
 IF NOT denied OR (SELECT balance_cents FROM ledger_balances WHERE account_id=escrow_id)<>baseline OR EXISTS(SELECT 1 FROM expense_payments WHERE expense_id=target_a) THEN RAISE EXCEPTION 'gated payment escaped rollback'; END IF;
 UPDATE system_settings SET value='true'::jsonb WHERE key='finance.sale_proceeds_enabled';
 result:=expense_decide(finance_user,target_a,2,'pay','Pay A','proceeds-pay-a');
 SELECT id INTO STRICT paid_id FROM expense_payments WHERE expense_id=target_a;
 IF (SELECT count(*) FROM sale_proceeds_utilizations WHERE target_expense_id=target_a AND status='consumed' AND expense_payment_id=paid_id)<>2 OR (SELECT sum(amount_cents) FROM sale_proceeds_utilizations WHERE expense_payment_id=paid_id)<>30000 OR (SELECT balance_cents FROM ledger_balances WHERE account_id=escrow_id)<>baseline-30000 THEN RAISE EXCEPTION 'proceeds consumption not atomic'; END IF;
 replay:=expense_decide(finance_user,target_a,2,'pay','Pay A','proceeds-pay-a');
 IF replay->>'journalId' IS DISTINCT FROM result->>'journalId' OR replay->>'replayed' IS DISTINCT FROM 'true' THEN RAISE EXCEPTION 'expense payment replay failed'; END IF;
 denied:=false; BEGIN PERFORM proceeds_decide(finance_user,allocation_c,3,'cancel','Cannot cancel consumed'); EXCEPTION WHEN serialization_failure THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'consumed reservation cancelled'; END IF;
 PERFORM expense_decide(finance_user,target_b,2,'pay','Pay B','proceeds-pay-b');
 result:=proceeds_read(finance_user,listing_id_v,0);
 IF result->>'receivedCents' IS DISTINCT FROM '65000' OR result->>'reservedCents' IS DISTINCT FROM '0' OR result->>'consumedCents' IS DISTINCT FROM '50000' OR result->>'availableCents' IS DISTINCT FROM '15000' OR (SELECT balance_cents FROM ledger_balances WHERE account_id=escrow_id)<>baseline-50000 OR (SELECT count(*) FROM ledger_transactions)<>before_journals+2 THEN RAISE EXCEPTION 'final allocation reconciliation failed'; END IF;
 denied:=false; BEGIN PERFORM proceeds_read(investor_user,listing_id_v,0); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'investor accessed proceeds details'; END IF;


 -- BE-19: independent authorization is needed even when an unplanned cost
 -- can be paid from original capital without an additional contribution.
 result:=overrun_quote(finance_user,target_unplanned);
 IF result->>'budgetExcessCents' IS DISTINCT FROM '1000' OR result->>'shortfallCents' IS DISTINCT FROM '0' THEN RAISE EXCEPTION 'zero cash shortfall quote mismatch'; END IF;
 result:=overrun_propose(staff_id,target_unplanned,1,'Unplanned cost proof',allocation_doc,'overrun-zero');
 zero_id:=(result->>'id')::uuid;
 denied:=false; BEGIN PERFORM overrun_decide(finance_user,zero_id,1,'approve','Gate disabled'); EXCEPTION WHEN object_not_in_prerequisite_state THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'overrun gate bypass'; END IF;
 UPDATE system_settings SET value='true'::jsonb WHERE key IN ('finance.treasury_overrun_enabled','finance.treasury_funding_enabled');
 denied:=false; BEGIN PERFORM overrun_decide(staff_id,zero_id,1,'approve','Self approval'); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'overrun self approval accepted'; END IF;
 SELECT count(*) INTO approval_journals FROM ledger_transactions;
 PERFORM overrun_decide(finance_user,zero_id,1,'approve','Independent authorization');
 result:=overrun_decide(finance_user,zero_id,2,'execute','Authorize without fill');
 IF result->>'status' IS DISTINCT FROM 'executed' OR result->>'contributionId' IS NOT NULL OR (SELECT count(*) FROM ledger_transactions)<>approval_journals OR (SELECT status FROM shipment_expenses WHERE id=target_unplanned)<>'approved' THEN RAISE EXCEPTION 'zero shortfall created fictitious funding'; END IF;
 PERFORM expense_decide(finance_user,target_unplanned,2,'pay','Unplanned cost paid','overrun-zero-pay');

 result:=expense_propose(manager_user,second_shipment,NULL,category,'unplanned','Unplanned exceptional cost',120000,target_doc,'large-overrun');
 overrun_expense:=(result->>'id')::uuid;
 result:=overrun_quote(finance_user,overrun_expense);
 IF result->>'budgetExcessCents' IS DISTINCT FROM '120000' OR result->>'shortfallCents' IS DISTINCT FROM '21999' THEN RAISE EXCEPTION 'initial shortfall mismatch %',result; END IF;
 denied:=false; BEGIN PERFORM overrun_propose(investor_user,overrun_expense,1,'Unauthorized',allocation_doc,'denied'); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'investor overrun request accepted'; END IF;
 denied:=false; BEGIN PERFORM overrun_propose(staff_id,overrun_expense,1,'Wrong scope',invoice_doc,'wrong-proof'); EXCEPTION WHEN check_violation THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'wrong shipment evidence accepted'; END IF;
 result:=overrun_propose(staff_id,overrun_expense,1,'Initial request',allocation_doc,'stale-overrun');
 stale_id:=(result->>'id')::uuid;
 PERFORM overrun_decide(finance_user,stale_id,1,'approve','Initial approval');
 -- Previously unallocated receipt funds may now reduce the exact gap.
 result:=proceeds_propose(manager_user,second_receipt,overrun_expense,15000,'Use remaining proceeds first',allocation_doc,'overrun-proceeds');
 reserved_id:=(result->>'id')::uuid;
 PERFORM proceeds_decide(finance_user,reserved_id,1,'approve','Reserve verified proceeds');
 denied:=false; BEGIN PERFORM overrun_decide(finance_user,stale_id,2,'execute','Stale approval'); EXCEPTION WHEN serialization_failure THEN denied:=true; END;
 IF NOT denied OR EXISTS(SELECT 1 FROM funding_requests WHERE overrun_request_id=stale_id) THEN RAISE EXCEPTION 'stale overrun executed'; END IF;
 PERFORM overrun_decide(finance_user,stale_id,2,'cancel','Recalculate after allocation');
 result:=overrun_quote(finance_user,overrun_expense);
 gap:=(result->>'shortfallCents')::bigint;
 IF gap<>6999 OR result->>'proceedsCents' IS DISTINCT FROM '15000' THEN RAISE EXCEPTION 'exact shortfall after proceeds mismatch %',result; END IF;
 result:=overrun_propose(staff_id,overrun_expense,1,'Recalculated request',allocation_doc,'overrun-main');
 overrun_id:=(result->>'id')::uuid;
 replay:=overrun_propose(staff_id,overrun_expense,1,'Recalculated request',allocation_doc,'overrun-main');
 IF replay->>'id' IS DISTINCT FROM overrun_id::text OR replay->>'replayed' IS DISTINCT FROM 'true' THEN RAISE EXCEPTION 'overrun request replay mismatch'; END IF;
 denied:=false; BEGIN PERFORM overrun_propose(staff_id,overrun_expense,1,'Changed request',allocation_doc,'overrun-main'); EXCEPTION WHEN serialization_failure THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'changed idempotent overrun accepted'; END IF;
 SELECT balance_cents INTO overrun_baseline FROM ledger_balances WHERE account_id=escrow_id;
 SELECT count(*) INTO approval_journals FROM ledger_transactions;
 PERFORM overrun_decide(finance_user,overrun_id,1,'approve','Verify exact gap');
 IF (SELECT count(*) FROM ledger_transactions)<>approval_journals OR (SELECT balance_cents FROM ledger_balances WHERE account_id=escrow_id)<>overrun_baseline THEN RAISE EXCEPTION 'approval posted treasury money'; END IF;
 SELECT id INTO treasury_id FROM ledger_accounts WHERE kind='treasury';
 SELECT balance_cents INTO treasury_before FROM ledger_balances WHERE account_id=treasury_id;
 IF treasury_before<gap THEN
 denied:=false; BEGIN PERFORM overrun_decide(finance_user,overrun_id,2,'execute','Insufficient treasury'); EXCEPTION WHEN raise_exception OR check_violation THEN denied:=true; END;
 IF NOT denied OR EXISTS(SELECT 1 FROM funding_requests WHERE overrun_request_id=overrun_id) OR (SELECT status FROM shipment_expenses WHERE id=overrun_expense)<>'proposed' OR (SELECT count(*) FROM ledger_transactions)<>approval_journals THEN RAISE EXCEPTION 'insufficient treasury did not roll back'; END IF;
 END IF;
 PERFORM ledger_post('synthetic_test_credit','test:'||uuidv7(),jsonb_build_array(jsonb_build_object('account_id',external_id,'amount_cents',(-gap)::text),jsonb_build_object('account_id',treasury_id,'amount_cents',gap::text)));
 SELECT balance_cents INTO treasury_before FROM ledger_balances WHERE account_id=treasury_id;
 result:=overrun_decide(finance_user,overrun_id,2,'execute','Execute exact treasury contribution');
 overrun_contribution:=(result->>'contributionId')::uuid;
 IF overrun_contribution IS NULL OR (SELECT amount_cents FROM contributions WHERE id=overrun_contribution)<>gap OR (SELECT source FROM contributions WHERE id=overrun_contribution)<>'treasury' OR (SELECT balance_cents FROM ledger_balances WHERE account_id=escrow_id)<>overrun_baseline+gap OR (SELECT balance_cents FROM ledger_balances WHERE account_id=treasury_id)<>treasury_before-gap THEN RAISE EXCEPTION 'exact overrun transfer mismatch'; END IF;
 replay:=overrun_decide(finance_user,overrun_id,2,'execute','Execute exact treasury contribution');
 IF replay->>'contributionId' IS DISTINCT FROM overrun_contribution::text OR replay->>'journalId' IS DISTINCT FROM result->>'journalId' OR replay->>'replayed' IS DISTINCT FROM 'true' THEN RAISE EXCEPTION 'overrun execution replay mismatch'; END IF;
 IF (SELECT funding_target_cents FROM listing_versions WHERE id=version_id_v)<>100001 OR initial_funded_capital(listing_id_v)<>100001 OR (SELECT raised_cents FROM listing_capital_summary WHERE listing_id=listing_id_v)<>107000 THEN RAISE EXCEPTION 'original target or pro-rata capital mismatch'; END IF;
 SELECT id INTO step_id_v FROM shipment_steps WHERE shipment_id=second_shipment AND sequence_no=1;
 PERFORM shipment_execute(manager_user,second_shipment,step_id_v,1,'start','[]');
 denied:=false; BEGIN PERFORM proceeds_decide(finance_user,reserved_id,2,'cancel','Release after fill'); EXCEPTION WHEN serialization_failure THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'funded allocation release accepted'; END IF;
 PERFORM expense_decide(finance_user,overrun_expense,2,'pay','Pay exceptional cost','overrun-pay');
 IF NOT EXISTS(SELECT 1 FROM sale_proceeds_utilizations u JOIN expense_payments p ON p.id=u.expense_payment_id WHERE u.id=reserved_id AND u.status='consumed' AND p.expense_id=overrun_expense) THEN RAISE EXCEPTION 'overrun did not consume proceeds'; END IF;
 -- A goods budget overrun requires a fresh authorization, not mutation of the plan.
 result:=expense_propose(manager_user,second_shipment,NULL,category,'goods','Extra goods price',1000,target_doc,'goods-overrun');
 budget_expense:=(result->>'id')::uuid;
 result:=overrun_quote(finance_user,budget_expense);
 IF result->>'budgetExcessCents' IS DISTINCT FROM '1000' OR result->>'shortfallCents' IS DISTINCT FROM '1000' THEN RAISE EXCEPTION 'goods overrun quote mismatch %',result; END IF;
 denied:=false; BEGIN PERFORM expense_decide(finance_user,budget_expense,1,'approve','Bypass',NULL); EXCEPTION WHEN raise_exception THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'budget approval bypass'; END IF;
 result:=overrun_propose(staff_id,budget_expense,1,'Goods evidence',allocation_doc,'goods-overrun');
 budget_id:=(result->>'id')::uuid;
 PERFORM overrun_decide(finance_user,budget_id,1,'approve','Approve goods variance');
 PERFORM ledger_post('synthetic_test_credit','test:'||uuidv7(),jsonb_build_array(jsonb_build_object('account_id',external_id,'amount_cents','-1000'),jsonb_build_object('account_id',treasury_id,'amount_cents','1000')));
 PERFORM overrun_decide(finance_user,budget_id,2,'execute','Fund goods variance');
 PERFORM expense_decide(finance_user,budget_expense,2,'pay','Pay goods variance','goods-overrun-pay');
 IF (SELECT expected_goods_cost_cents FROM shipments WHERE id=second_shipment)<>50000 THEN RAISE EXCEPTION 'approved plan mutated'; END IF;
 result:=overrun_read(finance_user,listing_id_v,0);
 IF result->>'reconciliationStatus' IS DISTINCT FROM 'matched' OR result->>'initialCapitalCents' IS DISTINCT FROM '100001' OR result->>'overrunCapitalCents' IS DISTINCT FROM '7999' OR result->>'totalNetCapitalCents' IS DISTINCT FROM '108000' THEN RAISE EXCEPTION 'overrun reconciliation mismatch %',result; END IF;
 denied:=false; BEGIN PERFORM overrun_read(investor_user,listing_id_v,0); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'investor accessed restricted overrun details'; END IF;


 -- BE-20 changes are overlays, not rewrites of the plan or financial identity.
 SELECT id INTO step2 FROM shipment_steps WHERE shipment_id=second_shipment AND sequence_no=2;
 SELECT id INTO step3 FROM shipment_steps WHERE shipment_id=second_shipment AND sequence_no=3;
 SELECT id INTO step4 FROM shipment_steps WHERE shipment_id=second_shipment AND sequence_no=4;
 SELECT id INTO step5 FROM shipment_steps WHERE shipment_id=second_shipment AND sequence_no=5;
 SELECT jsonb_agg(to_jsonb(x)-'status'-'completed_by'-'completed_at'-'verified_by'-'verified_at'-'skip_reason' ORDER BY sequence_no) INTO original_plan FROM shipment_steps x WHERE shipment_id=second_shipment;
 SELECT jsonb_build_object('capital',(SELECT raised_cents FROM listing_capital_summary WHERE listing_id=listing_id_v),'cash',(SELECT balance_cents FROM ledger_balances WHERE account_id=escrow_id),'journals',(SELECT count(*) FROM ledger_transactions),'allocations',(SELECT jsonb_agg(to_jsonb(u) ORDER BY id) FROM sale_proceeds_utilizations u),'expenses',(SELECT jsonb_agg(to_jsonb(e) ORDER BY id) FROM shipment_expenses e)) INTO financial_before;
 result:=sale_evidence_upload(manager_user,second_shipment,'amendment_evidence','schedule.pdf','application/pdf',10,repeat('a',64),repeat('5',64),'test'); proof:=(result->>'documentVersionId')::uuid;
 result:=sale_evidence_upload(staff_id,second_shipment,'incident_evidence','incident.pdf','application/pdf',10,repeat('b',64),repeat('6',64),'test'); incident_doc:=(result->>'documentVersionId')::uuid;
 SELECT version INTO run_v FROM shipment_execution_runs WHERE shipment_id=second_shipment;
 denied:=false; BEGIN PERFORM amendment_propose(manager_user,second_shipment,step2,0,run_v,'duration','2','Wrong proof',allocation_doc,'bad-proof'); EXCEPTION WHEN check_violation THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'wrong evidence purpose accepted'; END IF;
 denied:=false; BEGIN PERFORM amendment_propose(manager_user,second_shipment,step_id_v,0,run_v,'duration','2','In progress',proof,'in-progress'); EXCEPTION WHEN serialization_failure THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'in-progress amendment accepted'; END IF;
 result:=amendment_propose(manager_user,second_shipment,step2,0,run_v,'duration','3','Revised duration',proof,'duration');
 change_a:=(result->>'id')::uuid;
 replay:=amendment_propose(manager_user,second_shipment,step2,0,run_v,'duration','3','Revised duration',proof,'duration');
 IF replay->>'replayed' IS DISTINCT FROM 'true' OR replay->>'id' IS DISTINCT FROM change_a::text THEN RAISE EXCEPTION 'amendment replay mismatch'; END IF;
 denied:=false; BEGIN PERFORM amendment_decide(staff_id,change_a,1,'approve','Gate closed'); EXCEPTION WHEN object_not_in_prerequisite_state THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'amendment gate bypass'; END IF;
 UPDATE system_settings SET value='true'::jsonb WHERE key='trade.shipment_amendments_enabled';
 denied:=false; BEGIN PERFORM amendment_decide(manager_user,change_a,1,'approve','Self'); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'amendment self approval accepted'; END IF;
 result:=amendment_propose(manager_user,second_shipment,step3,0,run_v,'owner','"operations"','Stale parallel request',proof,'stale-owner'); change_b:=(result->>'id')::uuid;
 -- A real applied-overlay command must roll back its event, outbox and plan together.
 BEGIN
  PERFORM amendment_decide(staff_id,change_a,1,'approve','Review duration');
  IF NOT EXISTS(SELECT 1 FROM public.outbox_events e JOIN public.shipment_change_events h ON h.id=e.aggregate_id WHERE h.amendment_id=change_a AND e.aggregate_type='shipment_change_event' AND e.event_type='shipment.amendment_applied') THEN RAISE EXCEPTION 'missing notice before rollback'; END IF;
  RAISE EXCEPTION 'synthetic notice rollback' USING ERRCODE='P1234';
 EXCEPTION WHEN SQLSTATE 'P1234' THEN NULL;
 END;
 IF (SELECT status FROM public.shipment_amendment_requests WHERE change_id=change_a) IS DISTINCT FROM 'proposed'
 OR public.shipment_plan_revision(second_shipment)<>0
 OR EXISTS(SELECT 1 FROM public.outbox_events e JOIN public.shipment_change_events h ON h.id=e.aggregate_id WHERE h.amendment_id=change_a AND e.aggregate_type='shipment_change_event')
 THEN RAISE EXCEPTION 'rolled-back amendment leaked plan or notice'; END IF;
 result:=amendment_decide(staff_id,change_a,1,'approve','Review duration');
 IF result->>'status' IS DISTINCT FROM 'applied' OR result->>'effectiveCycleDays' IS DISTINCT FROM '7' OR (SELECT planned_duration_days FROM shipment_steps WHERE id=step2)<>1 OR (SELECT effective_duration_days FROM shipment_effective_steps WHERE id=step2)<>3 THEN RAISE EXCEPTION 'effective duration mismatch %',result; END IF;
 denied:=false; BEGIN PERFORM amendment_decide(staff_id,change_b,1,'approve','Stale plan'); EXCEPTION WHEN serialization_failure THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'parallel stale amendment accepted'; END IF;
 PERFORM amendment_decide(manager_user,change_b,1,'cancel','Rebase');
 SELECT version INTO run_v FROM shipment_execution_runs WHERE shipment_id=second_shipment;
 result:=amendment_propose(manager_user,second_shipment,step3,1,run_v,'owner','"operations"','New step owner',proof,'owner');
 PERFORM amendment_decide(staff_id,(result->>'id')::uuid,1,'approve','Review owner');
 SELECT version INTO run_v FROM shipment_execution_runs WHERE shipment_id=second_shipment;
 result:=amendment_propose(manager_user,second_shipment,step3,2,run_v,'reorder','2','Swap two pending steps',proof,'reorder');
 PERFORM amendment_decide(staff_id,(result->>'id')::uuid,1,'approve','Review order');
 IF (SELECT effective_sequence_no FROM shipment_effective_steps WHERE id=step3)<>2 OR (SELECT sequence_no FROM shipment_steps WHERE id=step3)<>3 THEN RAISE EXCEPTION 'effective reorder failed'; END IF;
 SELECT version INTO run_v FROM shipment_execution_runs WHERE shipment_id=second_shipment;
 result:=amendment_propose(manager_user,second_shipment,extra_step,3,run_v,'stage','4','Redundant tag change',proof,'stage');
 PERFORM amendment_decide(staff_id,(result->>'id')::uuid,1,'approve','Review stage');
 IF (SELECT z.stage_no FROM shipment_effective_steps x JOIN shipment_stages z ON z.id=x.effective_stage_id WHERE x.id=extra_step)<>4 THEN RAISE EXCEPTION 'effective stage tag failed'; END IF;
 SELECT version INTO run_v FROM shipment_execution_runs WHERE shipment_id=second_shipment;
 PERFORM shipment_execute(manager_user,second_shipment,step_id_v,run_v,'complete','[]');
 SELECT version INTO run_v FROM shipment_execution_runs WHERE shipment_id=second_shipment;
 denied:=false; BEGIN PERFORM shipment_execute(manager_user,second_shipment,step3,run_v,'start','[]'); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'old owner can execute amended step'; END IF;
 denied:=false; BEGIN PERFORM shipment_execute(manager_user,second_shipment,step2,run_v,'start','[]'); EXCEPTION WHEN raise_exception THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'old sequence can execute amended step'; END IF;
 PERFORM shipment_execute(staff_id,second_shipment,step3,run_v,'start','[]');
 SELECT version INTO run_v FROM shipment_execution_runs WHERE shipment_id=second_shipment;
 PERFORM shipment_execute(staff_id,second_shipment,step3,run_v,'complete','[]');
 SELECT version INTO run_v FROM shipment_execution_runs WHERE shipment_id=second_shipment;
 result:=amendment_propose(manager_user,second_shipment,step2,4,run_v,'skip','null','Skip no-cost pending step',proof,'skip');
 result:=amendment_decide(staff_id,(result->>'id')::uuid,1,'approve','Approve skip');
 IF (SELECT status FROM shipment_steps WHERE id=step2)<>'skipped' OR (SELECT derived_stage FROM shipment_progress WHERE shipment_id=second_shipment)<>3 THEN RAISE EXCEPTION 'reviewed skip did not advance stage'; END IF;
 denied:=false; BEGIN PERFORM expense_propose(manager_user,second_shipment,step2,category,'step','Forbidden skip expense',1,target_doc,'skip-expense'); EXCEPTION WHEN check_violation THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'skipped step expense accepted'; END IF;
 SELECT jsonb_agg(to_jsonb(x)-'status'-'completed_by'-'completed_at'-'verified_by'-'verified_at'-'skip_reason' ORDER BY sequence_no) INTO financial_after FROM shipment_steps x WHERE shipment_id=second_shipment;
 IF financial_after IS DISTINCT FROM original_plan THEN RAISE EXCEPTION 'amendment rewrote original plan'; END IF;
 SELECT jsonb_build_object('capital',(SELECT raised_cents FROM listing_capital_summary WHERE listing_id=listing_id_v),'cash',(SELECT balance_cents FROM ledger_balances WHERE account_id=escrow_id),'journals',(SELECT count(*) FROM ledger_transactions),'allocations',(SELECT jsonb_agg(to_jsonb(u) ORDER BY id) FROM sale_proceeds_utilizations u),'expenses',(SELECT jsonb_agg(to_jsonb(e) ORDER BY id) FROM shipment_expenses e)) INTO financial_after;
 IF financial_after IS DISTINCT FROM financial_before THEN RAISE EXCEPTION 'amendment mutated existing financial commitments'; END IF;
 result:=incident_report(staff_id,second_shipment,'lost','write_off','Synthetic loss',incident_doc,'loss');
 incident_v:=(result->>'id')::uuid;
 denied:=false; BEGIN PERFORM incident_decide(staff_id,incident_v,1,'review','Self'); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'self incident review accepted'; END IF;
 PERFORM incident_decide(finance_user,incident_v,1,'review','Independent review only');
 denied:=false; BEGIN PERFORM incident_decide(finance_user,incident_v,2,'resolve','Premature closure'); EXCEPTION WHEN check_violation THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'financial incident incorrectly resolved'; END IF;
 result:=incident_report(manager_user,second_shipment,'delay',NULL,'Delay report',incident_doc,'delay'); delay_v:=(result->>'id')::uuid;
 PERFORM incident_decide(staff_id,delay_v,1,'resolve','Delay resolved without finance');
 result:=sale_listing_reconciliation(finance_user,listing_id_v);
 IF NOT (result->'blockers' ? 'shipment_incident_open') OR result->>'settlementAuthorized' IS DISTINCT FROM 'false' THEN RAISE EXCEPTION 'incident missing settlement blocker'; END IF;
 result:=investor_listing_progress(investor_user,listing_id_v);
 IF result->'schedule'->>'revisedExpectedAt' IS NULL OR result::text LIKE '%evidenceVersionId%' OR result::text LIKE '%Synthetic loss%' THEN RAISE EXCEPTION 'investor schedule missing or private data leaked'; END IF;
 denied:=false; BEGIN PERFORM amendment_read(investor_user,second_shipment,0); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'investor accessed amendment evidence'; END IF;
 -- BE-24: current effective plan is distinct from historical actions and uses the approved version.
 result:=staff_operations_activity(staff_id,(now() AT TIME ZONE 'UTC')::date,(now() AT TIME ZONE 'UTC')::date+1,listing_id_v);
 IF result->>'amendmentAware' IS DISTINCT FROM 'true'
    OR result->>'effectiveStepBasis' IS DISTINCT FROM 'current_approved_shipments_created_in_window'
    OR result->'effectiveStepCurrentStatuses'->>'skipped' IS DISTINCT FROM '1'
    OR result->'amendmentActions'->>'approve' IS DISTINCT FROM '5'
    OR result->'incidentActions'->>'report' IS DISTINCT FROM '2'
    OR result->'incidentActions'->>'resolve' IS DISTINCT FROM '1'
    OR result::text LIKE '%Synthetic loss%' THEN RAISE EXCEPTION 'amendment-aware report mismatch %',result; END IF;
 result:=staff_operations_activity(staff_id,(now() AT TIME ZONE 'UTC')::date,(now() AT TIME ZONE 'UTC')::date+1,uuidv7());
 IF result->'effectiveStepCurrentStatuses'<>'{}'::jsonb OR result->'amendmentActions'<>'{}'::jsonb OR result->'incidentActions'<>'{}'::jsonb THEN RAISE EXCEPTION 'report listing filter mismatch'; END IF;
 denied:=false; BEGIN PERFORM staff_operations_activity(investor_user,(now() AT TIME ZONE 'UTC')::date,(now() AT TIME ZONE 'UTC')::date+1,listing_id_v); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'investor accessed operations report'; END IF;
 report_reference:=staff_operations_activity(staff_id,(now() AT TIME ZONE 'UTC')::date,(now() AT TIME ZONE 'UTC')::date+1,listing_id_v)-'asOf';
 report_start:=clock_timestamp();
 FOR report_run IN 1..20 LOOP
  result:=staff_operations_activity(staff_id,(now() AT TIME ZONE 'UTC')::date,(now() AT TIME ZONE 'UTC')::date+1,listing_id_v)-'asOf';
  IF result IS DISTINCT FROM report_reference THEN RAISE EXCEPTION 'report snapshot changed within fixture'; END IF;
 END LOOP;
 RAISE NOTICE 'BE-24 populated report 20-call fixture total_ms=%',round(extract(epoch FROM clock_timestamp()-report_start)*1000,3);

 -- BE-23: actual committed-in-transaction overlay and delay producers, not loss/recovery notices.
 SELECT count(*) INTO notice_count FROM public.outbox_events e JOIN public.shipment_change_events h ON h.id=e.aggregate_id
 LEFT JOIN public.shipment_amendment_requests a ON a.change_id=h.amendment_id LEFT JOIN public.shipment_plan_changes c ON c.id=a.change_id
 LEFT JOIN public.shipment_incident_reports i ON i.id=h.incident_id
 WHERE e.aggregate_type='shipment_change_event' AND coalesce(c.shipment_id,i.shipment_id)=second_shipment;
 IF notice_count<>7 THEN RAISE EXCEPTION 'shipment change notice count mismatch %',notice_count; END IF;
 IF EXISTS(SELECT 1 FROM public.outbox_events e JOIN public.shipment_change_events h ON h.id=e.aggregate_id WHERE e.aggregate_type='shipment_change_event' AND h.incident_id=incident_v) THEN RAISE EXCEPTION 'unapproved loss notice emitted'; END IF;
 FOR notice IN SELECT e.id,e.event_type,e.aggregate_id,e.payload FROM public.outbox_events e JOIN public.shipment_change_events h ON h.id=e.aggregate_id
 LEFT JOIN public.shipment_amendment_requests a ON a.change_id=h.amendment_id LEFT JOIN public.shipment_plan_changes c ON c.id=a.change_id
 LEFT JOIN public.shipment_incident_reports i ON i.id=h.incident_id
 WHERE e.aggregate_type='shipment_change_event' AND coalesce(c.shipment_id,i.shipment_id)=second_shipment ORDER BY e.id
 LOOP
  -- Prioritize only this disposable fixture event through the real restricted claim command.
  UPDATE public.outbox_events SET available_at='2000-01-01' WHERE id=notice.id;
  SELECT * INTO claimed_notice FROM public.outbox_claim_domain_notice(60);
  IF claimed_notice.id IS DISTINCT FROM notice.id THEN RAISE EXCEPTION 'incorrect shipment notice claim'; END IF;
  IF public.outbox_dispatch_domain_notice(claimed_notice.id,uuidv7()) THEN RAISE EXCEPTION 'foreign lease dispatched notice'; END IF;
  IF EXISTS(SELECT 1 FROM public.notifications WHERE dedupe_key='outbox-domain:'||notice.id::text) THEN RAISE EXCEPTION 'foreign lease created notification'; END IF;
  -- Exercise retry and expired lease reclamation against one real delay event.
  IF notice.event_type='shipment.delay_reported' THEN
   prior_notice_token:=claimed_notice.lease_token;
   IF NOT public.outbox_finish(notice.id,prior_notice_token,false,'handler_failed') THEN RAISE EXCEPTION 'notice retry not recorded'; END IF;
   IF NOT EXISTS(SELECT 1 FROM public.outbox_events WHERE id=notice.id AND status='failed' AND attempt_count=1 AND available_at>clock_timestamp() AND lease_token IS NULL) THEN RAISE EXCEPTION 'notice retry state missing'; END IF;
   UPDATE public.outbox_events SET available_at='2000-01-01' WHERE id=notice.id;
   SELECT * INTO claimed_notice FROM public.outbox_claim_domain_notice(60);
   IF claimed_notice.id IS DISTINCT FROM notice.id OR claimed_notice.lease_token IS NOT DISTINCT FROM prior_notice_token THEN RAISE EXCEPTION 'notice retry not reclaimed'; END IF;
   prior_notice_token:=claimed_notice.lease_token;
   UPDATE public.outbox_events SET lease_until=clock_timestamp()-interval '1 second' WHERE id=notice.id;
   SELECT * INTO claimed_notice FROM public.outbox_claim_domain_notice(60);
   IF claimed_notice.id IS DISTINCT FROM notice.id OR claimed_notice.lease_token IS NOT DISTINCT FROM prior_notice_token THEN RAISE EXCEPTION 'notice expired lease not reclaimed'; END IF;
   IF public.outbox_dispatch_domain_notice(notice.id,prior_notice_token) THEN RAISE EXCEPTION 'expired notice lease accepted'; END IF;
   IF EXISTS(SELECT 1 FROM public.notifications WHERE dedupe_key='outbox-domain:'||notice.id::text) THEN RAISE EXCEPTION 'retry created premature notice'; END IF;
  END IF;
  IF NOT public.outbox_dispatch_domain_notice(claimed_notice.id,claimed_notice.lease_token) THEN RAISE EXCEPTION 'shipment notice failed'; END IF;
  IF public.outbox_dispatch_domain_notice(claimed_notice.id,claimed_notice.lease_token) THEN RAISE EXCEPTION 'shipment notice replayed'; END IF;
  IF NOT EXISTS(SELECT 1 FROM public.notifications n WHERE n.dedupe_key='outbox-domain:'||notice.id::text AND n.recipient_user_id=manager_user AND n.status='delivered' AND n.channel='in_app' AND n.template_code=notice.event_type AND n.payload=jsonb_build_object('entityId',notice.aggregate_id,'eventId',notice.id,'version',(notice.payload->>'version')::integer)) THEN RAISE EXCEPTION 'shipment notice recipient or payload mismatch'; END IF;
 END LOOP;
 -- Existing inbox API must project only owned, delivered metadata.
 SELECT n.id INTO STRICT inbox_id FROM public.notifications n JOIN public.outbox_events e ON n.dedupe_key='outbox-domain:'||e.id::text JOIN public.shipment_change_events h ON h.id=e.aggregate_id WHERE e.aggregate_type='shipment_change_event' AND h.incident_id=delay_v AND h.action='resolve';
 inbox_result:=public.investor_inbox(manager_user,NULL,false);
 IF NOT EXISTS(SELECT 1 FROM jsonb_array_elements(inbox_result->'items') x WHERE x->>'id'=inbox_id::text)
 OR EXISTS(SELECT 1 FROM jsonb_array_elements(inbox_result->'items') x WHERE x ?| ARRAY['payload','template_code','recipient_user_id','reason'])
 THEN RAISE EXCEPTION 'owned notice inbox projection mismatch'; END IF;
 inbox_result:=public.investor_inbox(investor_user,NULL,false);
 IF EXISTS(SELECT 1 FROM jsonb_array_elements(inbox_result->'items') x WHERE x->>'id'=inbox_id::text) THEN RAISE EXCEPTION 'foreign notice leaked'; END IF;
 denied:=false; BEGIN PERFORM public.investor_notification_read(investor_user,inbox_id); EXCEPTION WHEN no_data_found THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'foreign notice marked read'; END IF;
 inbox_result:=public.investor_notification_read(manager_user,inbox_id);
 IF inbox_result->>'id' IS DISTINCT FROM inbox_id::text OR inbox_result->>'readAt' IS NULL THEN RAISE EXCEPTION 'owned notice read marker missing'; END IF;
END $$;
ROLLBACK;
