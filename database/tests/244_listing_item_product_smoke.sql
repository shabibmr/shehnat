BEGIN;
SET LOCAL search_path=public,pg_catalog;
DO $$
DECLARE plan jsonb; result jsonb; x jsonb; d jsonb; uid uuid; pid uuid; lid uuid; staffid uuid; owner_id uuid; offer uuid; cat uuid; prod uuid; other uuid; ver integer; denied boolean; sub text:=uuidv7()::text;
BEGIN
 x:=iam_register_customer('https://listing-draft-test.invalid/',sub,sub||'@example.invalid','Test','Manager');
 uid:=(x->>'userId')::uuid; pid:=(x->>'partyId')::uuid;
 INSERT INTO users(email,password_hash,account_type,status) VALUES('staff-'||uuidv7()||'@example.invalid','test','staff','active') RETURNING id INTO staffid;
 UPDATE parties SET kyc_status='approved', date_of_birth=(current_date-interval '30 years')::date, nationality_id=(SELECT id FROM countries WHERE iso2='IN'), residence_country_id=(SELECT id FROM countries WHERE iso2='AE'), kyc_verified_at=now() WHERE id=pid;
 INSERT INTO manager_profiles(party_id,trading_name,exposure_limit,approved_at) VALUES(pid,'Synthetic manager',1000000,now());
 INSERT INTO party_roles(party_id,role_code,status,approved_by,approved_at) VALUES(pid,'manager','active',staffid,now());
 INSERT INTO users(email,password_hash,account_type,status) VALUES('owner-'||uuidv7()||'@example.invalid','test','staff','active') RETURNING id INTO owner_id;
 INSERT INTO user_roles(user_id,role_id) SELECT owner_id,id FROM roles WHERE code='owner';
 SELECT id INTO cat FROM product_categories WHERE code='food';
 PERFORM unit_save(owner_id,NULL,NULL,'adw049_carton','carton',true,'CI');
 PERFORM unit_save(owner_id,NULL,NULL,'adw049_bag','bag',true,'CI');
 prod:=(product_save(owner_id,NULL,NULL,jsonb_build_object('code','adw049_pick','name','Synthetic dates','grade','A','categoryId',cat,'unit','carton','active',true),'CI')->>'id')::uuid;
 other:=(product_save(owner_id,NULL,NULL,jsonb_build_object('code','adw049_off','name','Synthetic off','categoryId',cat,'unit','bag','active',false),'CI')->>'id')::uuid;
 x:=trade_product_options(uid,'synthetic');
 IF jsonb_array_length(x->'items')<>1 OR x->'items'->0->>'id'<>prod::text THEN RAISE EXCEPTION 'options mismatch %',x; END IF;
 denied:=false; BEGIN PERFORM trade_product_options(staffid,NULL); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'staff read broker options'; END IF;
 d:=trade_create_listing_draft(uid); lid:=(d->>'id')::uuid;
 plan:=jsonb_build_object('version',1,'name','Test plan','categoryId',(SELECT id FROM product_categories WHERE code='food'),'originCountryId',(SELECT id FROM countries WHERE iso2='IN'),'destinationCountryId',(SELECT id FROM countries WHERE iso2='AE'),'buyerCountryId',(SELECT id FROM countries WHERE iso2='AE'),'buyerName','Test buyer','managerCapitalPct',20,'investorProfitPct',60,'minimumInvestmentCents','100','financialRuleVersionId',(SELECT id FROM financial_rule_versions WHERE code='listing_settlement' AND revision=1),'documentVersionIds','[]'::jsonb,'shipments',jsonb_build_array(jsonb_build_object('name','Test shipment','startDays',0,'goodsCostCents','100000','saleCents','120000','items',jsonb_build_array(jsonb_build_object('description','Test item','quantity','1','unit','kg')),'steps',(SELECT jsonb_agg(jsonb_build_object('name',name,'ownerKind','operations','durationDays',1,'costCents','100','stageNo',stage_no,'verificationRequired',false,'requiredDocuments','[]'::jsonb) ORDER BY stage_no) FROM shipment_stages WHERE stage_no BETWEEN 1 AND 5))));
 denied:=false; BEGIN PERFORM trade_save_listing_plan(uid,lid,jsonb_set(plan,'{shipments,0,items,0,productId}',to_jsonb(other))); EXCEPTION WHEN check_violation THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'inactive product picked'; END IF;
 denied:=false; BEGIN PERFORM trade_save_listing_plan(uid,lid,jsonb_set(plan,'{shipments,0,items,0,productId}',to_jsonb(uuidv7()))); EXCEPTION WHEN check_violation THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'unknown product picked'; END IF;
 plan:=jsonb_set(plan,'{shipments,0,items,0,productId}',to_jsonb(prod));
 result:=trade_save_listing_plan(uid,lid,plan);
 -- Deactivating the product later must not block the draft that already names it.
 UPDATE products SET is_active=false WHERE id=prod;
 result:=trade_save_listing_plan(uid,lid,jsonb_set(plan,'{version}',to_jsonb((result->>'version')::integer)));
 ver:=(result->>'version')::integer;
 UPDATE approval_workflows SET status='published',published_at=now() WHERE code='listing_review' AND subject_type='listing_review' AND revision=1 AND status='draft';
 result:=trade_submit_listing_for_review(uid,lid,ver);
 PERFORM trade_offer_listing_terms(owner_id,(result->>'approvalRequestId')::uuid,1,20,60,100,'Synthetic');
 SELECT o.id INTO STRICT offer FROM listing_terms_offers o JOIN listing_versions v ON v.id=o.listing_version_id WHERE v.listing_id=lid;
 SELECT version INTO ver FROM listings WHERE id=lid;
 PERFORM trade_respond_listing_terms(uid,lid,ver,offer,'accept');
 IF EXISTS(SELECT 1 FROM listing_versions v JOIN shipments s ON s.listing_version_id=v.id JOIN shipment_items i ON i.shipment_id=s.id
   JOIN listings l ON l.id=v.listing_id AND l.current_revision=v.revision WHERE v.listing_id=lid AND i.product_id IS DISTINCT FROM prod)
 THEN RAISE EXCEPTION 'product link lost on accepted terms'; END IF;
 IF (SELECT count(*) FROM listing_versions WHERE listing_id=lid)<>3 THEN RAISE EXCEPTION 'revision count'; END IF;
 IF trade_product_name(prod)<>'Synthetic dates · A' THEN RAISE EXCEPTION 'product name'; END IF;
 IF has_function_privilege('shehnat_api_onboarding','public.trade_product_options(uuid,text)','EXECUTE')
   AND NOT pg_has_role('shehnat_api_onboarding','shehnat_api_trade','MEMBER') THEN RAISE EXCEPTION 'unsafe grant'; END IF;
END $$;
ROLLBACK;
