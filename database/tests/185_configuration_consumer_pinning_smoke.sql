-- Disposable-only consumer pinning regressions for migration 185.
-- Exercise the ungranted publication candidate only inside a rollback.
-- The two synthetic owners do not establish production publication authority.
BEGIN;
SET LOCAL search_path=public,pg_catalog;
DO $$
DECLARE maker uuid; checker uuid; role_id_v uuid; permission_id_v uuid;
 customer uuid; application_id_v uuid; application_version_id_v uuid; subject_id_v uuid;
 request_id_v uuid; workflow_id_v uuid; workflow_step_id_v uuid; latest_id uuid; previous_id uuid;
 baseline jsonb; predecessor jsonb; draft jsonb; first_published jsonb; replacement jsonb;
 items jsonb; result jsonb; request_before jsonb; k text:=uuidv7()::text;
BEGIN
 INSERT INTO users(email,password_hash,account_type,status) VALUES('cfg-maker-'||uuidv7()||'@example.invalid','synthetic','staff','active') RETURNING id INTO maker;
 INSERT INTO users(email,password_hash,account_type,status) VALUES('cfg-checker-'||uuidv7()||'@example.invalid','synthetic','staff','active') RETURNING id INTO checker;
 INSERT INTO user_roles(user_id,role_id) SELECT maker,id FROM roles WHERE code='owner';
 INSERT INTO user_roles(user_id,role_id) SELECT checker,id FROM roles WHERE code='owner';
 SELECT id INTO STRICT role_id_v FROM roles WHERE code='reviewer';
 SELECT id INTO STRICT permission_id_v FROM permissions WHERE code='application.approve';
 -- Use the canonical KYC consumer code, retaining any seeded predecessor.
 SELECT id INTO STRICT latest_id FROM approval_workflows WHERE code='identity_kyc' ORDER BY revision DESC LIMIT 1;
 baseline:=configuration_candidate_template_read(maker,'workflow',latest_id);
 SELECT id INTO previous_id FROM approval_workflows WHERE code='identity_kyc' AND status='published';
 IF previous_id IS NOT NULL THEN predecessor:=configuration_candidate_template_read(maker,'workflow',previous_id); END IF;
 items:=jsonb_build_array(jsonb_build_object('sequence',1,'name','Pinned synthetic review','roleId',role_id_v,'permissionId',permission_id_v,'requiredApprovals',1,'makerChecker',true,'allowOwnerOverride',true));
 draft:=configuration_candidate_template_save(maker,uuidv7(),'workflow','identity_kyc','Pinned synthetic revision '||k,'identity_kyc',baseline,items,'disposable fixture');
 result:=configuration_candidate_template_publish(checker,uuidv7(),'workflow',(draft->>'id')::uuid,draft,predecessor,'disposable fixture');
 first_published:=result->'published'; workflow_id_v:=(first_published->>'id')::uuid;
 SELECT id INTO STRICT workflow_step_id_v FROM approval_workflow_steps WHERE workflow_id=workflow_id_v AND sequence_no=1;

 -- Reuse the synthetic application/request fixture pattern of 041_approval_history_smoke.
 result:=iam_register_customer('https://cfg-pinning-test.invalid/',k,k||'@example.invalid','Test','Investor');
 customer:=(result->>'userId')::uuid;
 result:=iam_create_draft_application(customer,'identity_kyc'); application_id_v:=(result->>'id')::uuid;
 UPDATE applications SET status='submitted',current_revision=1 WHERE id=application_id_v;
 INSERT INTO application_versions(application_id,revision,submitted_data_encrypted,encryption_key_id,submitted_by,content_hash)
 VALUES(application_id_v,1,decode(repeat('ab',28),'hex'),'test',customer,repeat('a',64)) RETURNING id INTO application_version_id_v;
 INSERT INTO approval_subjects(subject_type,application_version_id) VALUES('identity_kyc',application_version_id_v) RETURNING id INTO subject_id_v;
 INSERT INTO approval_requests(subject_id,subject_type,workflow_id,requested_by,current_step_id)
 VALUES(subject_id_v,'identity_kyc',workflow_id_v,customer,workflow_step_id_v) RETURNING id INTO request_id_v;
 SELECT to_jsonb(q) INTO STRICT request_before FROM approval_requests q WHERE q.id=request_id_v;

 -- A replacement deliberately removes owner override; existing requests still
 -- use their pinned original step, not the latest workflow's permissions.
 replacement:=configuration_candidate_template_save(maker,uuidv7(),'workflow','identity_kyc','Replacement synthetic revision '||k,'identity_kyc',first_published,jsonb_set(items,'{0,allowOwnerOverride}','false'::jsonb),'disposable fixture');
 result:=configuration_candidate_template_publish(checker,uuidv7(),'workflow',(replacement->>'id')::uuid,replacement,first_published,'disposable fixture');
 IF result->'retired' IS DISTINCT FROM jsonb_set(first_published,'{status}','"retired"'::jsonb) THEN RAISE EXCEPTION 'previous workflow retirement mismatch'; END IF;
 IF (SELECT to_jsonb(q) FROM approval_requests q WHERE q.id=request_id_v) IS DISTINCT FROM request_before THEN RAISE EXCEPTION 'publication changed pinned request'; END IF;
 IF NOT EXISTS(SELECT 1 FROM approval_workflow_steps WHERE id=workflow_step_id_v AND workflow_id=workflow_id_v AND allow_owner_override) THEN RAISE EXCEPTION 'old workflow step changed'; END IF;
 -- Execute the real historical KYC decision command against the pinned request.
 PERFORM kyc_decide_identity(checker,request_id_v,1,'reject','Synthetic historical decision',NULL,NULL,NULL);
 IF NOT EXISTS(SELECT 1 FROM approval_requests WHERE id=request_id_v AND status='rejected' AND workflow_id=workflow_id_v AND current_step_id=workflow_step_id_v)
 OR NOT EXISTS(SELECT 1 FROM approval_actions WHERE request_id=request_id_v AND workflow_id=workflow_id_v AND step_id=workflow_step_id_v AND action='reject')
 OR NOT EXISTS(SELECT 1 FROM applications WHERE id=application_id_v AND status='rejected') THEN RAISE EXCEPTION 'historical KYC command did not retain pinned workflow'; END IF;
END $$;

DO $$
DECLARE maker uuid; checker uuid; manager uuid; manager_party uuid; stage_v uuid;
 listing_id_v uuid; listing_version_id_v uuid; shipment_step_id_v uuid; template_item_id_v uuid;
 code_v text:='cfg_pin_'||replace(uuidv7()::text,'-',''); k text:=uuidv7()::text;
 items jsonb; draft jsonb; first_published jsonb; replacement jsonb; result jsonb; plan jsonb;
 step_before jsonb; item_before jsonb; denied boolean; new_version_id uuid; new_step_id uuid;
BEGIN
 INSERT INTO users(email,password_hash,account_type,status) VALUES('cfg-step-maker-'||uuidv7()||'@example.invalid','synthetic','staff','active') RETURNING id INTO maker;
 INSERT INTO users(email,password_hash,account_type,status) VALUES('cfg-step-checker-'||uuidv7()||'@example.invalid','synthetic','staff','active') RETURNING id INTO checker;
 INSERT INTO user_roles(user_id,role_id) SELECT maker,id FROM roles WHERE code='owner';
 INSERT INTO user_roles(user_id,role_id) SELECT checker,id FROM roles WHERE code='owner';
 SELECT id INTO STRICT stage_v FROM shipment_stages WHERE stage_no=1;
 items:=jsonb_build_array(jsonb_build_object('sequence',1,'name',(SELECT name FROM shipment_stages WHERE id=stage_v),'plannedDurationDays',1,'stageId',stage_v,'verificationRequired',false));
 draft:=configuration_candidate_template_save(maker,uuidv7(),'step',code_v,'Synthetic pinned Step',NULL,NULL,items,'disposable fixture');
 result:=configuration_candidate_template_publish(checker,uuidv7(),'step',(draft->>'id')::uuid,draft,NULL,'disposable fixture');
 first_published:=result->'published';
 SELECT i.id,to_jsonb(i) INTO STRICT template_item_id_v,item_before FROM step_template_items i WHERE i.template_id=(first_published->>'id')::uuid AND i.sequence_no=1;

 -- Reuse 026_listing_plan_smoke's manager and listing plan fixture.
 result:=iam_register_customer('https://cfg-step-test.invalid/',k,k||'@example.invalid','Test','Manager');
 manager:=(result->>'userId')::uuid; manager_party:=(result->>'partyId')::uuid;
 UPDATE parties SET kyc_status='approved',date_of_birth=(current_date-interval '30 years')::date,nationality_id=(SELECT id FROM countries WHERE iso2='IN'),residence_country_id=(SELECT id FROM countries WHERE iso2='AE'),kyc_verified_at=now() WHERE id=manager_party;
 INSERT INTO manager_profiles(party_id,trading_name,exposure_limit,approved_at) VALUES(manager_party,'Synthetic manager',1000000,now());
 INSERT INTO party_roles(party_id,role_code,status,approved_by,approved_at) VALUES(manager_party,'manager','active',maker,now());
 result:=trade_create_listing_draft(manager); listing_id_v:=(result->>'id')::uuid;
 plan:=jsonb_build_object('version',1,'name','Template pinning fixture','categoryId',(SELECT id FROM product_categories WHERE code='food'),'originCountryId',(SELECT id FROM countries WHERE iso2='IN'),'destinationCountryId',(SELECT id FROM countries WHERE iso2='AE'),'buyerCountryId',(SELECT id FROM countries WHERE iso2='AE'),'buyerName','Synthetic buyer','managerCapitalPct',20,'investorProfitPct',60,'minimumInvestmentCents','100','financialRuleVersionId',(SELECT id FROM financial_rule_versions WHERE code='listing_settlement' AND revision=1),'documentVersionIds','[]'::jsonb,'shipments',jsonb_build_array(jsonb_build_object('name','Test shipment','startDays',0,'goodsCostCents','100000','saleCents','120000','items',jsonb_build_array(jsonb_build_object('description','Test item','quantity','1','unit','kg')),'steps',(SELECT jsonb_agg(jsonb_build_object('name',name,'ownerKind','operations','durationDays',1,'costCents','100','stageNo',stage_no,'verificationRequired',false,'requiredDocuments','[]'::jsonb) ORDER BY stage_no) FROM shipment_stages WHERE stage_no BETWEEN 1 AND 5))));
 plan:=jsonb_set(plan,'{shipments,0,steps,0,templateItemId}',to_jsonb(template_item_id_v));
 PERFORM trade_save_listing_plan(manager,listing_id_v,plan);
 SELECT id INTO STRICT listing_version_id_v FROM listing_versions WHERE listing_id=listing_id_v AND revision=1;
 SELECT st.id INTO STRICT shipment_step_id_v FROM shipment_steps st JOIN shipments sh ON sh.id=st.shipment_id WHERE sh.listing_version_id=listing_version_id_v AND st.sequence_no=1;
 IF NOT EXISTS(SELECT 1 FROM shipment_steps WHERE id=shipment_step_id_v AND template_item_id=template_item_id_v) THEN RAISE EXCEPTION 'plan save did not bind template item'; END IF;
 SELECT to_jsonb(st) INTO STRICT step_before FROM shipment_steps st WHERE st.id=shipment_step_id_v;
 replacement:=configuration_candidate_template_save(maker,uuidv7(),'step',code_v,'Synthetic replacement Step',NULL,first_published,jsonb_set(items,'{0,plannedDurationDays}','2'::jsonb),'disposable fixture');
 result:=configuration_candidate_template_publish(checker,uuidv7(),'step',(replacement->>'id')::uuid,replacement,first_published,'disposable fixture');
 IF result->'retired' IS DISTINCT FROM jsonb_set(first_published,'{status}','"retired"'::jsonb) THEN RAISE EXCEPTION 'previous Step retirement mismatch'; END IF;
 IF (SELECT to_jsonb(st) FROM shipment_steps st WHERE st.id=shipment_step_id_v) IS DISTINCT FROM step_before
 OR (SELECT to_jsonb(i) FROM step_template_items i WHERE i.id=template_item_id_v) IS DISTINCT FROM item_before
 OR NOT EXISTS(SELECT 1 FROM shipment_steps st JOIN step_template_items i ON i.id=st.template_item_id WHERE st.id=shipment_step_id_v AND i.template_id=(first_published->>'id')::uuid AND i.planned_duration_days=1)
 THEN RAISE EXCEPTION 'historical shipment Step changed during template publication'; END IF;
 IF NOT EXISTS(SELECT 1 FROM step_template_items WHERE template_id=(replacement->>'id')::uuid AND sequence_no=1 AND planned_duration_days=2) THEN RAISE EXCEPTION 'replacement Step fixture mismatch'; END IF;
 plan:=jsonb_set(plan,'{version}','2'::jsonb);
 denied:=false;
 BEGIN PERFORM trade_save_listing_plan(manager,listing_id_v,plan #- '{shipments,0,steps,0,templateItemId}'); EXCEPTION WHEN check_violation THEN IF SQLERRM<>'template_pin_changed' THEN RAISE; END IF; denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'silent pin removal accepted'; END IF;
 denied:=false;
 BEGIN PERFORM trade_save_listing_plan(manager,listing_id_v,jsonb_set(plan,'{shipments,0,steps,0,durationDays}','2'::jsonb)); EXCEPTION WHEN check_violation THEN IF SQLERRM<>'template_pin_changed' THEN RAISE; END IF; denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'pinned fields changed'; END IF;
 IF (SELECT current_revision FROM listings WHERE id=listing_id_v)<>1 THEN RAISE EXCEPTION 'rejected save created revision'; END IF;
 PERFORM trade_save_listing_plan(manager,listing_id_v,plan);
 SELECT id INTO STRICT new_version_id FROM listing_versions WHERE listing_id=listing_id_v AND revision=2;
 SELECT st.id INTO STRICT new_step_id FROM shipment_steps st JOIN shipments sh ON sh.id=st.shipment_id WHERE sh.listing_version_id=new_version_id AND st.sequence_no=1;
 IF NOT EXISTS(SELECT 1 FROM shipment_steps WHERE id=new_step_id AND template_item_id=template_item_id_v AND planned_duration_days=1) THEN RAISE EXCEPTION 'retired pin was not preserved in new revision'; END IF;
 IF (SELECT to_jsonb(st) FROM shipment_steps st WHERE st.id=shipment_step_id_v) IS DISTINCT FROM step_before THEN RAISE EXCEPTION 'old listing revision changed'; END IF;
 -- The same retired item cannot be assigned to a different listing as a new pin.
 result:=trade_create_listing_draft(manager);
 denied:=false;
 BEGIN PERFORM trade_save_listing_plan(manager,(result->>'id')::uuid,jsonb_set(plan,'{version}','1'::jsonb)); EXCEPTION WHEN check_violation THEN IF SQLERRM<>'invalid_template_pin' THEN RAISE; END IF; denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'new retired pin accepted'; END IF;
END $$;
ROLLBACK;
