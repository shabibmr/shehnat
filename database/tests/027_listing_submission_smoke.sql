BEGIN;
SET LOCAL search_path=public,pg_catalog;
DO $$
DECLARE plan jsonb; result jsonb; x jsonb; d jsonb; uid uuid; pid uuid; lid uuid; staffid uuid; denied boolean; sub text:=uuidv7()::text;
BEGIN
 IF has_function_privilege('shehnat_financial_read','public.trade_submit_listing_for_review(uuid,uuid,integer)','EXECUTE') OR has_function_privilege('shehnat_funding_commands','public.trade_submit_listing_for_review(uuid,uuid,integer)','EXECUTE') THEN RAISE EXCEPTION 'unexpected financial role grant'; END IF;
 denied:=false;
 BEGIN PERFORM trade_create_listing_draft(uuidv7()); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'unknown actor accepted'; END IF;
 x:=iam_register_customer('https://listing-draft-test.invalid/',sub,sub||'@example.invalid','Test','Manager');
 uid:=(x->>'userId')::uuid; pid:=(x->>'partyId')::uuid;
 denied:=false;
 BEGIN PERFORM trade_create_listing_draft(uid); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'unapproved manager accepted'; END IF;
 INSERT INTO users(email,password_hash,account_type,status) VALUES('staff-'||uuidv7()||'@example.invalid','test','staff','active') RETURNING id INTO staffid;
 UPDATE parties SET kyc_status='approved', date_of_birth=(current_date-interval '30 years')::date, nationality_id=(SELECT id FROM countries WHERE iso2='IN'), residence_country_id=(SELECT id FROM countries WHERE iso2='AE'), kyc_verified_at=now() WHERE id=pid;
 INSERT INTO manager_profiles(party_id,trading_name,exposure_limit,approved_at) VALUES(pid,'Synthetic manager',1000000,now());
 INSERT INTO party_roles(party_id,role_code,status,approved_by,approved_at) VALUES(pid,'manager','active',staffid,now());
 d:=trade_create_listing_draft(uid); lid:=(d->>'id')::uuid;
 IF d->>'status' IS DISTINCT FROM 'draft' OR d->>'version' IS DISTINCT FROM '1' OR NOT EXISTS(SELECT 1 FROM listings WHERE id=lid AND manager_party_id=pid AND created_by=uid AND current_revision=0) THEN RAISE EXCEPTION 'draft mismatch'; END IF;
 IF (SELECT count(*) FROM audit_logs WHERE actor_id=uid AND entity_id=lid AND action='listing.create')<>1 THEN RAISE EXCEPTION 'audit mismatch'; END IF;
 plan:=jsonb_build_object('version',1,'name','Test plan','categoryId',(SELECT id FROM product_categories WHERE code='food'),'originCountryId',(SELECT id FROM countries WHERE iso2='IN'),'destinationCountryId',(SELECT id FROM countries WHERE iso2='AE'),'buyerCountryId',(SELECT id FROM countries WHERE iso2='AE'),'buyerName','Test buyer','managerCapitalPct',20,'investorProfitPct',60,'minimumInvestmentCents','100','financialRuleVersionId',(SELECT id FROM financial_rule_versions WHERE code='listing_settlement' AND revision=1),'documentVersionIds','[]'::jsonb,'shipments',jsonb_build_array(jsonb_build_object('name','Test shipment','startDays',0,'goodsCostCents','100000','saleCents','120000','items',jsonb_build_array(jsonb_build_object('description','Test item','quantity','1','unit','kg')),'steps',(SELECT jsonb_agg(jsonb_build_object('name',name,'ownerKind','operations','durationDays',1,'costCents','100','stageNo',stage_no,'verificationRequired',false,'requiredDocuments','[]'::jsonb) ORDER BY stage_no) FROM shipment_stages WHERE stage_no BETWEEN 1 AND 5))));
 result:=trade_save_listing_plan(uid,lid,plan);
 IF result->'totals'->>'target' IS DISTINCT FROM '100500' OR result->>'version' IS DISTINCT FROM '2' OR result->'totals'->>'cycle' IS DISTINCT FROM '5' THEN RAISE EXCEPTION 'plan totals mismatch'; END IF;
 denied:=false;
 BEGIN PERFORM trade_save_listing_plan(uid,lid,plan); EXCEPTION WHEN serialization_failure THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'stale plan accepted'; END IF;
 denied:=false;
 BEGIN PERFORM trade_save_listing_plan(uid,lid,jsonb_set(jsonb_set(plan,'{version}','2'),'{documentVersionIds}',jsonb_build_array(uuidv7()))); EXCEPTION WHEN check_violation THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'unknown evidence accepted'; END IF;
 IF (SELECT count(*) FROM listing_versions WHERE listing_id=lid)<>1 THEN RAISE EXCEPTION 'failed plan created revision'; END IF;
 denied:=false;
 BEGIN PERFORM trade_submit_listing_for_review(uid,lid,1); EXCEPTION WHEN serialization_failure THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'stale submission accepted'; END IF;
 -- Confirm unpublished workflow fails closed without changing listing state.
 denied:=false;
 BEGIN PERFORM trade_submit_listing_for_review(uid,lid,2); EXCEPTION WHEN raise_exception THEN IF SQLERRM<>'listing_workflow_unavailable' THEN RAISE; END IF; denied:=true; END;
 IF NOT denied OR NOT EXISTS(SELECT 1 FROM listings WHERE id=lid AND status='draft' AND version=2) THEN RAISE EXCEPTION 'unpublished workflow did not fail closed'; END IF;
 -- Publish only in this disposable, rollback-based fixture.
 UPDATE approval_workflows SET status='published',published_at=now() WHERE code='listing_review' AND subject_type='listing_review' AND revision=1 AND status='draft';
 IF NOT FOUND THEN RAISE EXCEPTION 'listing workflow fixture missing'; END IF;
 result:=trade_submit_listing_for_review(uid,lid,2);
 IF result->>'status' IS DISTINCT FROM 'in_review' OR result->>'version' IS DISTINCT FROM '3' OR NOT EXISTS(SELECT 1 FROM approval_requests r JOIN approval_subjects s ON s.id=r.subject_id JOIN listing_versions v ON v.id=s.listing_version_id WHERE r.id=(result->>'approvalRequestId')::uuid AND v.listing_id=lid AND r.requested_by=uid AND r.status='pending') THEN RAISE EXCEPTION 'submission mismatch'; END IF;
 IF (SELECT count(*) FROM audit_logs WHERE action='listing.submit' AND entity_id=lid)<>1 OR (SELECT count(*) FROM outbox_events WHERE event_type='listing.submitted' AND aggregate_id=lid)<>1 THEN RAISE EXCEPTION 'submission audit or event mismatch'; END IF;
 denied:=false;
 BEGIN PERFORM trade_submit_listing_for_review(uid,lid,3); EXCEPTION WHEN serialization_failure THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'duplicate submission accepted'; END IF;
END $$;
ROLLBACK;
