BEGIN;
DO $$ DECLARE e uuid; f uuid; token uuid;
BEGIN
 IF NOT has_function_privilege('shehnat_outbox_worker','public.outbox_dispatch_financial_notice(uuid,uuid)','EXECUTE') OR has_function_privilege('shehnat_api_trade','public.outbox_dispatch_financial_notice(uuid,uuid)','EXECUTE') THEN RAISE EXCEPTION 'incorrect financial notice ACL'; END IF;
 INSERT INTO public.outbox_events(event_type,aggregate_type,aggregate_id,dedupe_key,available_at) VALUES('withdrawal.unknown','withdrawal',uuidv7(),uuidv7()::text,'2000-01-01') RETURNING id INTO e;
 IF EXISTS(SELECT 1 FROM public.outbox_claim_financial_notice(60) x WHERE x.id=e) OR public.outbox_dispatch_financial_notice(e,uuidv7()) THEN RAISE EXCEPTION 'unsupported event dispatched'; END IF;
 -- A malformed funding event must never manufacture a financial notice.
 INSERT INTO public.outbox_events(event_type,aggregate_type,aggregate_id,dedupe_key,payload,available_at)
 VALUES('listing.funded','listing',uuidv7(),uuidv7()::text,'{}','1900-01-01') RETURNING id INTO f;
 SELECT x.lease_token INTO token FROM public.outbox_claim_financial_notice(60) x WHERE x.id=f;
 IF token IS NULL THEN RAISE EXCEPTION 'financial test claim missing'; END IF;
 IF public.outbox_dispatch_financial_notice(f,token) THEN RAISE EXCEPTION 'malformed funding event published'; END IF;
 IF EXISTS(SELECT 1 FROM public.notifications WHERE dedupe_key='outbox-financial:'||f::text) THEN RAISE EXCEPTION 'malformed financial notice created'; END IF;
 IF NOT public.outbox_finish(f,token,false,'handler_failed') THEN RAISE EXCEPTION 'financial retry rejected'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.outbox_events WHERE id=f AND status='failed' AND published_at IS NULL) THEN RAISE EXCEPTION 'financial failure not persisted'; END IF;
END $$;
ROLLBACK;

BEGIN;
SET LOCAL search_path=public,pg_catalog;
DO $$
DECLARE
 staff_id uuid; manager_user uuid; investor_user uuid; other_user uuid;
 manager_party uuid; investor_party uuid; other_party uuid;
 origin uuid; destination uuid; category uuid; rule_id uuid;
 listing_id_v uuid; version_id_v uuid; shipment_id_v uuid; workflow_id_v uuid; step_id_v uuid; subject_id_v uuid; request_id_v uuid;
 manager_wallet uuid; investor_wallet uuid; other_wallet uuid; external_id uuid; escrow_id uuid;
 result jsonb; replay jsonb; denied boolean; n int; stage_id_v uuid; ev record; claimed uuid; tok uuid; expected_user uuid; notice_count integer;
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
 denied:=false;
 BEGIN PERFORM fund_listing(listing_id_v,manager_user,'manager',20001,'second-deposit'); EXCEPTION WHEN raise_exception THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'duplicate manager deposit accepted'; END IF;
 PERFORM fund_listing(listing_id_v,investor_user,'investor',75000,'investment-1');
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

 -- Exercise authoritative recipient selection using actual funding-produced events.
 -- All financial setup above is the existing rollback-only synthetic fixture.
 IF (SELECT count(*) FROM outbox_events WHERE aggregate_id=listing_id_v AND event_type='listing.funded')<>3 THEN RAISE EXCEPTION 'funding producer count mismatch'; END IF;
 UPDATE outbox_events SET available_at='1800-01-01' WHERE aggregate_id=listing_id_v AND event_type='listing.funded';
 FOR ev IN SELECT e.id,e.payload,e.dedupe_key FROM outbox_events e WHERE e.aggregate_id=listing_id_v AND e.event_type='listing.funded' ORDER BY e.id LOOP
  SELECT p.user_id INTO STRICT expected_user FROM contributions x JOIN parties p ON p.id=x.party_id WHERE x.id=(ev.payload->>'contributionId')::uuid AND x.listing_id=listing_id_v;
  SELECT x.id,x.lease_token INTO claimed,tok FROM public.outbox_claim_financial_notice(60) x;
  IF claimed IS DISTINCT FROM ev.id OR tok IS NULL THEN RAISE EXCEPTION 'financial claim identity mismatch'; END IF;
  IF public.outbox_dispatch_financial_notice(claimed,uuidv7()) THEN RAISE EXCEPTION 'foreign lease accepted'; END IF;
  IF NOT public.outbox_dispatch_financial_notice(claimed,tok) THEN RAISE EXCEPTION 'valid contribution notice rejected'; END IF;
  IF NOT EXISTS(SELECT 1 FROM notifications WHERE dedupe_key='outbox-financial:'||claimed::text AND recipient_user_id=expected_user AND channel='in_app' AND template_code='listing.funded' AND status='delivered' AND delivered_at IS NOT NULL AND payload=jsonb_build_object('entityId',listing_id_v,'listingId',listing_id_v,'eventId',claimed)) THEN RAISE EXCEPTION 'recipient or payload mismatch'; END IF;
  IF public.outbox_dispatch_financial_notice(claimed,tok) THEN RAISE EXCEPTION 'published lease replay accepted'; END IF;
  IF (SELECT count(*) FROM notifications WHERE dedupe_key='outbox-financial:'||claimed::text)<>1 THEN RAISE EXCEPTION 'duplicate financial notice'; END IF;
  IF NOT EXISTS(SELECT 1 FROM outbox_events WHERE id=claimed AND status='published' AND lease_token IS NULL AND published_at IS NOT NULL) THEN RAISE EXCEPTION 'publication not atomic'; END IF;
 END LOOP;
 IF (SELECT count(*) FROM notifications n JOIN outbox_events e ON n.dedupe_key='outbox-financial:'||e.id::text WHERE e.aggregate_id=listing_id_v AND e.event_type='listing.funded')<>3 THEN RAISE EXCEPTION 'financial notice count mismatch'; END IF;
 IF (SELECT balance_cents FROM ledger_balances WHERE account_id=escrow_id) IS DISTINCT FROM 100001::numeric THEN RAISE EXCEPTION 'notification changed escrow'; END IF;
END $$;
ROLLBACK;
