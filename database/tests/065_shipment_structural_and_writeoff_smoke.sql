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
 scope_doc uuid; scope_key uuid; scope_step uuid; scope_result jsonb; scope_run integer; scope_plan integer; scope_storage text;
 finance_user uuid; proof uuid; incident_proof uuid; step2 uuid; step4 uuid; step5 uuid; added uuid; cid uuid; incident uuid; exp uuid; run_v integer; prior_cash bigint; prior_journals bigint; restricted_id uuid; resale_incident uuid; resale_doc uuid;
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
 -- Before full funding or activation, a reviewed overlay may update the
 -- effective plan without changing approved funding or creating a run.
 INSERT INTO users(email,password_hash,account_type,status) VALUES('amendment-finance-'||uuidv7()||'@example.invalid','test','staff','active') RETURNING id INTO finance_user;
 INSERT INTO user_roles(user_id,role_id) SELECT finance_user,id FROM roles WHERE code='finance';
 SELECT id INTO step2 FROM shipment_steps WHERE shipment_id=shipment_id_v AND sequence_no=2;
 SELECT id INTO step4 FROM shipment_steps WHERE shipment_id=shipment_id_v AND sequence_no=4;
 SELECT id INTO step5 FROM shipment_steps WHERE shipment_id=shipment_id_v AND sequence_no=5;
 result:=sale_evidence_upload(manager_user,shipment_id_v,'amendment_evidence','structure.pdf','application/pdf',10,repeat('a',64),repeat('8',64),'test');
 proof:=(result->>'documentVersionId')::uuid;
 UPDATE system_settings SET value='true'::jsonb WHERE key IN ('trade.shipment_execution_enabled','trade.shipment_amendments_enabled');
 SELECT count(*) INTO prior_journals FROM ledger_transactions;
 added:=uuidv7();
 result:=amendment_propose(manager_user,shipment_id_v,step4,0,0,'add',jsonb_build_object('id',added,'name','Additional inspection','ownerKind','operations','durationDays',2,'stage',4,'costCents','1000','verificationRequired',true,'requiredDocuments',jsonb_build_array('inspection_report')),'Additional inspection',proof,'add-structural');
 cid:=(result->>'id')::uuid;
 IF result->>'financeRequired' IS DISTINCT FROM 'true' THEN RAISE EXCEPTION 'cost addition did not require finance'; END IF;
 result:=amendment_decide(staff_id,cid,1,'approve','Reviewer approves new step');
 IF result->>'status' IS DISTINCT FROM 'reviewed' OR EXISTS(SELECT 1 FROM shipment_steps WHERE id=added) THEN RAISE EXCEPTION 'premature step insertion'; END IF;
 PERFORM amendment_decide(finance_user,cid,2,'finance_approve','Approve added cost budget only');
 IF NOT EXISTS(SELECT 1 FROM shipment_effective_steps WHERE id=added AND effective_sequence_no=5 AND effective_cost_cents=1000 AND amendment_origin_id=cid) OR NOT EXISTS(SELECT 1 FROM shipment_step_requirements WHERE step_id=added AND document_type='inspection_report' AND required) OR EXISTS(SELECT 1 FROM shipment_execution_runs WHERE shipment_id=shipment_id_v) OR (SELECT calculated_target_cents FROM listing_plan_totals WHERE listing_version_id=version_id_v)<>100001 OR (SELECT calculated_cycle_days FROM listing_plan_totals WHERE listing_version_id=version_id_v)<>5 OR (SELECT count(*) FROM ledger_transactions)<>prior_journals THEN RAISE EXCEPTION 'structural addition changed original plan or cash'; END IF;
 result:=amendment_propose(manager_user,shipment_id_v,step5,1,0,'cost','"2000"','Revise remaining step cost',proof,'cost-change');
 cid:=(result->>'id')::uuid;
 PERFORM amendment_decide(staff_id,cid,1,'approve','Review cost');
 PERFORM amendment_decide(finance_user,cid,2,'finance_approve','Approve effective cost only');
 IF (SELECT effective_cost_cents FROM shipment_effective_steps WHERE id=step5)<>2000 OR (SELECT planned_cost_cents FROM shipment_steps WHERE id=step5)<>0 THEN RAISE EXCEPTION 'cost overlay failed'; END IF;
 -- Current role and party eligibility, not UUID shape or broad staff access.
 IF NOT amendment_assignee_valid(shipment_id_v,'manager',manager_user)
    OR amendment_assignee_valid(shipment_id_v,'manager',investor_user)
    OR amendment_assignee_valid(shipment_id_v,'operations',manager_user)
    OR amendment_assignee_valid(shipment_id_v,'operations',finance_user)
    OR NOT amendment_assignee_valid(shipment_id_v,'operations',staff_id) THEN RAISE EXCEPTION 'assignee eligibility matrix mismatch'; END IF;
 scope_result:=ops_step_assignees(staff_id,shipment_id_v,step2,2,0,NULL,1);
 IF scope_result->>'ownerKind'<>'manager' OR jsonb_array_length(scope_result->'items')<>1 OR scope_result->'items'->0->>'id'<>manager_user::text OR scope_result->>'hasMore'<>'false' OR (scope_result->'items'->0 ? 'email') THEN RAISE EXCEPTION 'manager assignee discovery mismatch'; END IF;
 scope_result:=ops_step_assignees(staff_id,shipment_id_v,added,2,0,NULL,100);
 IF NOT EXISTS(SELECT 1 FROM jsonb_array_elements(scope_result->'items') x WHERE x->>'id'=staff_id::text)
    OR EXISTS(SELECT 1 FROM jsonb_array_elements(scope_result->'items') x WHERE x->>'id' IN (finance_user::text,manager_user::text,investor_user::text) OR x ? 'email')
 THEN RAISE EXCEPTION 'operations assignee discovery mismatch'; END IF;
 denied:=false; BEGIN PERFORM ops_step_assignees(finance_user,shipment_id_v,step2,2,0,NULL,100); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'finance-only assignee discovery accepted'; END IF;
 denied:=false; BEGIN PERFORM ops_step_assignees(manager_user,shipment_id_v,step2,2,0,NULL,100); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'customer staff-assignee discovery accepted'; END IF;
 denied:=false; BEGIN PERFORM ops_step_assignees(staff_id,shipment_id_v,step2,1,0,NULL,100); EXCEPTION WHEN serialization_failure THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'stale assignee discovery accepted'; END IF;
 denied:=false; BEGIN PERFORM ops_step_evidence(staff_id,shipment_id_v,added,2,0,NULL,100); EXCEPTION WHEN serialization_failure THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'pending Step evidence discovery accepted'; END IF;
 IF has_table_privilege('shehnat_api_trade','public.shipment_step_evidence_uploads','SELECT,INSERT,UPDATE,DELETE,TRUNCATE') OR has_function_privilege('shehnat_api_trade','public.ops_step_context(uuid,uuid,uuid,integer,integer,text)','EXECUTE') THEN RAISE EXCEPTION 'raw Step evidence capability exposed'; END IF;
 denied:=false; BEGIN PERFORM amendment_propose(finance_user,shipment_id_v,step2,2,0,'assigned_user',to_jsonb(manager_user),'Unauthorized maker',proof,'finance-maker'); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'finance-only amendment maker accepted'; END IF;
 denied:=false; BEGIN PERFORM amendment_propose(manager_user,shipment_id_v,step2,2,0,'assigned_user',to_jsonb(investor_user),'Wrong party',proof,'wrong-assignee'); EXCEPTION WHEN check_violation THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'unrelated investor assignment accepted'; END IF;
 result:=amendment_propose(manager_user,shipment_id_v,step2,2,0,'assigned_user',to_jsonb(manager_user),'Assign manager explicitly',proof,'assign-user');
 PERFORM amendment_decide(staff_id,(result->>'id')::uuid,1,'approve','Review assignee');
 IF (SELECT effective_owner_user_id FROM shipment_effective_steps WHERE id=step2) IS DISTINCT FROM manager_user OR (SELECT owner_user_id FROM shipment_steps WHERE id=step2) IS NOT NULL THEN RAISE EXCEPTION 'assignment overlay failed'; END IF;
 -- Restore default gate to exercise the existing activation-denial test.
 UPDATE system_settings SET value='false'::jsonb WHERE key='trade.shipment_execution_enabled';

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
 -- The synthetic fully funded, activated shipment must still deny unrelated
 -- investors and finance-only staff before any execution state is changed.
 SELECT id INTO step_id_v FROM shipment_steps WHERE shipment_id=shipment_id_v AND sequence_no=1;
 denied:=false; BEGIN PERFORM shipment_execute(investor_user,shipment_id_v,step_id_v,1,'start','[]'); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'investor transition accepted'; END IF;
 denied:=false; BEGIN PERFORM shipment_execute(finance_user,shipment_id_v,step_id_v,1,'start','[]'); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'finance-only transition accepted'; END IF;
 IF (SELECT version FROM shipment_execution_runs WHERE shipment_id=shipment_id_v)<>1 OR (SELECT status FROM shipment_steps WHERE id=step_id_v)<>'pending' THEN RAISE EXCEPTION 'unauthorized transition changed shipment'; END IF;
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

 -- Roll back this isolated Step evidence exercise, preserving the original
 -- structural removal, takeover and financial test.
 BEGIN
  SELECT public.shipment_plan_revision(shipment_id_v) INTO scope_plan;
  FOR n IN 2..4 LOOP
   SELECT id INTO scope_step FROM shipment_steps WHERE shipment_id=shipment_id_v AND sequence_no=n;
   SELECT version INTO scope_run FROM shipment_execution_runs WHERE shipment_id=shipment_id_v;
   PERFORM shipment_execute(manager_user,shipment_id_v,scope_step,scope_run,'start','[]');
   SELECT version INTO scope_run FROM shipment_execution_runs WHERE shipment_id=shipment_id_v;
   PERFORM shipment_execute(manager_user,shipment_id_v,scope_step,scope_run,'complete','[]');
  END LOOP;
  SELECT version INTO scope_run FROM shipment_execution_runs WHERE shipment_id=shipment_id_v;
  PERFORM shipment_execute(staff_id,shipment_id_v,added,scope_run,'start','[]');
  SELECT version INTO scope_run FROM shipment_execution_runs WHERE shipment_id=shipment_id_v;
  scope_result:=ops_step_evidence(staff_id,shipment_id_v,added,scope_plan,scope_run,NULL,10);
  IF scope_result->'requirements' IS DISTINCT FROM jsonb_build_array(jsonb_build_object('documentType','inspection_report','required',true)) OR jsonb_array_length(scope_result->'items')<>0 THEN RAISE EXCEPTION 'initial Step evidence projection mismatch'; END IF;
  scope_key:=uuidv7(); scope_storage:=replace(gen_random_uuid()::text||gen_random_uuid()::text,'-','');
  denied:=false; BEGIN PERFORM ops_step_evidence_upload(finance_user,shipment_id_v,added,scope_plan,scope_run,'inspection_report',scope_key,'inspection.pdf','application/pdf',10,repeat('a',64),scope_storage,'test'); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
  IF NOT denied THEN RAISE EXCEPTION 'finance-only Step upload accepted'; END IF;
  denied:=false; BEGIN PERFORM ops_step_evidence_upload(staff_id,shipment_id_v,added,scope_plan,scope_run,'photo_id',scope_key,'inspection.pdf','application/pdf',10,repeat('a',64),scope_storage,'test'); EXCEPTION WHEN check_violation THEN denied:=true; END;
  IF NOT denied THEN RAISE EXCEPTION 'unrequired Step upload type accepted'; END IF;
  denied:=false; BEGIN PERFORM ops_step_evidence_upload(staff_id,shipment_id_v,added,scope_plan,scope_run-1,'inspection_report',scope_key,'inspection.pdf','application/pdf',10,repeat('a',64),scope_storage,'test'); EXCEPTION WHEN serialization_failure THEN denied:=true; END;
  IF NOT denied THEN RAISE EXCEPTION 'stale Step upload accepted'; END IF;
  scope_result:=ops_step_evidence_upload(staff_id,shipment_id_v,added,scope_plan,scope_run,'inspection_report',scope_key,'inspection.pdf','application/pdf',10,repeat('a',64),scope_storage,'test');
  scope_doc:=(scope_result->>'documentVersionId')::uuid;
  IF scope_result->>'scanStatus'<>'clean' OR scope_result->>'replayed'<>'false' OR scope_result->>'stepId'<>added::text THEN RAISE EXCEPTION 'Step upload receipt mismatch'; END IF;
  replay:=ops_step_evidence_upload(staff_id,shipment_id_v,added,scope_plan,scope_run,'inspection_report',scope_key,'inspection.pdf','application/pdf',10,repeat('a',64),scope_storage,'test');
  IF replay->>'documentVersionId'<>scope_doc::text OR replay->>'replayed'<>'true' THEN RAISE EXCEPTION 'Step evidence replay mismatch'; END IF;
  denied:=false; BEGIN PERFORM ops_step_evidence_upload(staff_id,shipment_id_v,added,scope_plan,scope_run,'inspection_report',scope_key,'changed.pdf','application/pdf',10,repeat('a',64),scope_storage,'test'); EXCEPTION WHEN serialization_failure THEN denied:=true; END;
  IF NOT denied THEN RAISE EXCEPTION 'changed Step upload replay accepted'; END IF;
  scope_result:=ops_step_evidence(staff_id,shipment_id_v,added,scope_plan,scope_run,NULL,10);
  IF jsonb_array_length(scope_result->'items')<>1 OR scope_result->'items'->0->>'documentVersionId'<>scope_doc::text OR (scope_result->'items'->0 ? 'storageKey') OR (scope_result->'items'->0 ? 'sha256') THEN RAISE EXCEPTION 'Step evidence discovery scope mismatch'; END IF;
  IF NOT EXISTS(SELECT 1 FROM document_versions v JOIN documents d ON d.id=v.document_id WHERE v.id=scope_doc AND d.document_type='shipment_step_evidence') OR expense_evidence_valid(scope_doc,manager_party) THEN RAISE EXCEPTION 'Step proof crossed evidence purpose'; END IF;
  IF (SELECT version FROM shipment_execution_runs WHERE shipment_id=shipment_id_v)<>scope_run OR EXISTS(SELECT 1 FROM shipment_execution_evidence WHERE step_id=added) THEN RAISE EXCEPTION 'upload changed execution'; END IF;
  denied:=false; BEGIN PERFORM shipment_execute(staff_id,shipment_id_v,added,scope_run,'complete',jsonb_build_array(jsonb_build_object('documentType','inspection_report','documentVersionId',proof))); EXCEPTION WHEN raise_exception THEN denied:=true; END;
  IF NOT denied THEN RAISE EXCEPTION 'amendment proof substituted for Step proof'; END IF;
  PERFORM shipment_execute(staff_id,shipment_id_v,added,scope_run,'complete',jsonb_build_array(jsonb_build_object('documentType','inspection_report','documentVersionId',scope_doc)));
  IF NOT EXISTS(SELECT 1 FROM shipment_execution_evidence WHERE step_id=added AND document_version_id=scope_doc) THEN RAISE EXCEPTION 'Step evidence completion link missing'; END IF;
  RAISE EXCEPTION USING ERRCODE='PZ001',MESSAGE='rollback isolated Step evidence fixture';
 EXCEPTION WHEN SQLSTATE 'PZ001' THEN NULL;
 END;
 SELECT version INTO run_v FROM shipment_execution_runs WHERE shipment_id=shipment_id_v;
 result:=amendment_propose(manager_user,shipment_id_v,added,3,run_v,'remove','null','Remove unused added step',proof,'remove-added');
 cid:=(result->>'id')::uuid;
 PERFORM amendment_decide(staff_id,cid,1,'approve','Review removal');
 PERFORM amendment_decide(finance_user,cid,2,'finance_approve','Approve removal of unused budget');
 IF NOT EXISTS(SELECT 1 FROM shipment_steps WHERE id=added AND amendment_origin_id IS NOT NULL) OR EXISTS(SELECT 1 FROM shipment_effective_steps WHERE id=added) OR (SELECT effective_sequence_no FROM shipment_effective_steps WHERE id=step5)<>5 OR (SELECT calculated_cycle_days FROM listing_plan_totals WHERE listing_version_id=version_id_v)<>5 THEN RAISE EXCEPTION 'removed step identity or original plan lost'; END IF;
 SELECT version INTO run_v FROM shipment_execution_runs WHERE shipment_id=shipment_id_v;
 denied:=false; BEGIN PERFORM shipment_execute(staff_id,shipment_id_v,added,run_v,'start','[]'); EXCEPTION WHEN no_data_found THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'removed step executed'; END IF;
 denied:=false; BEGIN PERFORM shipment_execute(staff_id,shipment_id_v,step2,run_v,'start','[]'); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'unauthorized takeover'; END IF;
 INSERT INTO party_restrictions(party_id,restriction_type,reason,effective_from,imposed_by) VALUES(manager_party,'account_suspension','Synthetic compliance takeover',now()-interval '1 day',staff_id) RETURNING id INTO restricted_id;
 IF NOT shipment_manager_takeover(shipment_id_v) THEN RAISE EXCEPTION 'takeover not detected'; END IF;
 denied:=false; BEGIN PERFORM shipment_execute(manager_user,shipment_id_v,step2,run_v,'start','[]'); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'suspended manager executed'; END IF;
 PERFORM shipment_execute(staff_id,shipment_id_v,step2,run_v,'start','[]');
 SELECT version INTO run_v FROM shipment_execution_runs WHERE shipment_id=shipment_id_v;
 PERFORM shipment_execute(staff_id,shipment_id_v,step2,run_v,'complete','[]');
 UPDATE party_restrictions SET released_at=now(),released_by=staff_id,release_reason='Synthetic release' WHERE id=restricted_id;
 IF shipment_manager_takeover(shipment_id_v) OR (SELECT status FROM shipment_steps WHERE id=step2)<>'done' OR NOT EXISTS(SELECT 1 FROM audit_logs WHERE entity_id=shipment_id_v AND action='shipment.complete' AND details->>'operationsTakeover'='true') THEN RAISE EXCEPTION 'takeover audit missing'; END IF;
 result:=shipment_execution_read(manager_user,shipment_id_v);
 IF jsonb_array_length(result->'stepSchedule')<>5 OR result->'schedule'->>'revisedExpectedAt' IS NULL THEN RAISE EXCEPTION 'schedule forecast missing'; END IF;
 result:=expense_propose(manager_user,shipment_id_v,step5,category,'step','Amended cost expense',1500,request_id_v,'effective-budget');
 exp:=(result->>'id')::uuid;
 IF (SELECT planned_amount_cents FROM shipment_expenses WHERE id=exp)<>2000 OR overrun_budget_excess(exp)<>0 THEN RAISE EXCEPTION 'effective expense budget not integrated'; END IF;
 result:=sale_evidence_upload(staff_id,shipment_id_v,'incident_evidence','loss.pdf','application/pdf',10,repeat('b',64),repeat('9',64),'test');
 incident_proof:=(result->>'documentVersionId')::uuid;

 -- Isolated nonposting resale preflight; preserve existing zero-writeoff fixture.
 BEGIN
  SELECT count(*) INTO prior_journals FROM ledger_transactions;
  SELECT balance_cents INTO prior_cash FROM ledger_balances WHERE account_id=escrow_id;
  resale_incident:=(incident_report(staff_id,shipment_id_v,'rejected','resale','Synthetic resale assessment',incident_proof,'resale-preflight')->>'id')::uuid;
  resale_doc:=(sale_evidence_upload(staff_id,shipment_id_v,'sale_invoice','replacement.pdf','application/pdf',10,repeat('c',64),repeat('7',64),'test')->>'documentVersionId')::uuid;
  result:=incident_resale_preflight(staff_id,resale_incident,1,NULL,'Replacement buyer',destination,12345,resale_doc);
  IF result->>'amountCents' IS DISTINCT FROM '12345' OR result->>'countryScreenPassed' IS DISTINCT FROM 'true' OR result->>'saleEvidenceChecked' IS DISTINCT FROM 'true' OR result->>'financialExecutionAuthorized' IS DISTINCT FROM 'false' THEN RAISE EXCEPTION 'resale preflight contract mismatch'; END IF;
  denied:=false; BEGIN PERFORM incident_resale_preflight(manager_user,resale_incident,1,NULL,'Replacement buyer',destination,12345,resale_doc); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
  IF NOT denied THEN RAISE EXCEPTION 'manager resale preflight accepted'; END IF;
  denied:=false; BEGIN PERFORM incident_resale_preflight(staff_id,resale_incident,1,NULL,'Synthetic buyer',destination,12345,resale_doc); EXCEPTION WHEN check_violation THEN denied:=true; END;
  IF NOT denied THEN RAISE EXCEPTION 'original buyer accepted'; END IF;
  denied:=false; BEGIN PERFORM incident_resale_preflight(staff_id,resale_incident,1,NULL,'Replacement buyer',destination,12345,incident_proof); EXCEPTION WHEN check_violation THEN denied:=true; END;
  IF NOT denied THEN RAISE EXCEPTION 'wrong evidence purpose accepted'; END IF;
  denied:=false; BEGIN PERFORM incident_resale_preflight(staff_id,resale_incident,2,NULL,'Replacement buyer',destination,12345,resale_doc); EXCEPTION WHEN serialization_failure THEN denied:=true; END;
  IF NOT denied THEN RAISE EXCEPTION 'stale incident accepted'; END IF;
  PERFORM owner_set_shareholder(staff_id,investor_party,0,true,'Synthetic shareholder review');
  result:=incident_resale_preflight(staff_id,resale_incident,1,investor_party,NULL,destination,12345,resale_doc);
  IF result->>'ownerReviewRequired' IS DISTINCT FROM 'true' OR result->>'marketPriceReviewRequired' IS DISTINCT FROM 'true' OR result->>'financialExecutionAuthorized' IS DISTINCT FROM 'false' THEN RAISE EXCEPTION 'shareholder approval prerequisites missing'; END IF;
  INSERT INTO country_restrictions(country_id,restriction_type,reason,effective_from,created_by) VALUES(destination,'shipment_destination','Synthetic blocked resale',now(),staff_id);
  denied:=false; BEGIN PERFORM incident_resale_preflight(staff_id,resale_incident,1,NULL,'Replacement buyer',destination,12345,resale_doc); EXCEPTION WHEN check_violation THEN denied:=true; END;
  IF NOT denied THEN RAISE EXCEPTION 'blocked resale destination accepted'; END IF;
  IF EXISTS(SELECT 1 FROM shipment_sales WHERE shipment_id=shipment_id_v) OR EXISTS(SELECT 1 FROM shipment_resolutions WHERE shipment_id=shipment_id_v) OR (SELECT balance_cents FROM ledger_balances WHERE account_id=escrow_id)<>prior_cash OR (SELECT count(*) FROM ledger_transactions)<>prior_journals THEN RAISE EXCEPTION 'resale preflight changed financial state'; END IF;
  RAISE EXCEPTION USING ERRCODE='PZ001',MESSAGE='rollback successful isolated resale fixture';
 EXCEPTION WHEN SQLSTATE 'PZ001' THEN NULL;
 END;

 result:=incident_report(staff_id,shipment_id_v,'lost','write_off','Confirmed synthetic loss',incident_proof,'zero-loss');
 incident:=(result->>'id')::uuid;
 PERFORM incident_decide(finance_user,incident,1,'review','Independent review');
 denied:=false; BEGIN PERFORM incident_execute_zero_writeoff(finance_user,incident,2,'Gate closed'); EXCEPTION WHEN object_not_in_prerequisite_state THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'writeoff gate bypass'; END IF;
 UPDATE system_settings SET value='true'::jsonb WHERE key='finance.shipment_zero_writeoff_enabled';
 denied:=false; BEGIN PERFORM incident_execute_zero_writeoff(staff_id,incident,2,'Self execution'); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'writeoff self execution'; END IF;
 denied:=false; BEGIN PERFORM incident_execute_zero_writeoff(finance_user,incident,2,'Unresolved expense'); EXCEPTION WHEN check_violation THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'writeoff with pending expense'; END IF;
 PERFORM expense_decide(finance_user,exp,1,'reject','Reject unincurred cost',NULL);
 SELECT balance_cents INTO prior_cash FROM ledger_balances WHERE account_id=escrow_id;
 SELECT count(*) INTO prior_journals FROM ledger_transactions;
 result:=incident_execute_zero_writeoff(finance_user,incident,2,'Verified zero recovery');
 replay:=incident_execute_zero_writeoff(finance_user,incident,2,'Verified zero recovery');
 IF result->>'status' IS DISTINCT FROM 'resolved' OR replay->>'resolutionId' IS DISTINCT FROM result->>'resolutionId' OR replay->>'replayed' IS DISTINCT FROM 'true' OR (SELECT derived_stage FROM shipment_progress WHERE shipment_id=shipment_id_v)<>5 OR sale_collection_projection(shipment_id_v)->>'collectionStatus' IS DISTINCT FROM 'written_off' OR (SELECT balance_cents FROM ledger_balances WHERE account_id=escrow_id)<>prior_cash OR (SELECT count(*) FROM ledger_transactions)<>prior_journals THEN RAISE EXCEPTION 'writeoff did not close without fictitious cash'; END IF;
 denied:=false; BEGIN PERFORM expense_propose(manager_user,shipment_id_v,NULL,category,'goods','After writeoff',100,request_id_v,'after-writeoff'); EXCEPTION WHEN raise_exception THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'expense after writeoff'; END IF;
 result:=sale_listing_reconciliation(finance_user,listing_id_v);
 IF result->>'preconditionsSatisfied' IS DISTINCT FROM 'true' OR result->>'settlementAuthorized' IS DISTINCT FROM 'false' THEN RAISE EXCEPTION 'writeoff settlement reconciliation mismatch %',result; END IF;

END $$;
ROLLBACK;
