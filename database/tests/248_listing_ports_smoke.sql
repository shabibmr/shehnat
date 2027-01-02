BEGIN;
SET LOCAL search_path=public,pg_catalog;
DO $$
DECLARE plan jsonb; result jsonb; x jsonb; d jsonb; uid uuid; pid uuid; lid uuid; staffid uuid; owner_id uuid; offer uuid; load uuid; disch uuid; off uuid; india uuid; uae uuid; ver integer; denied boolean; sub text:=uuidv7()::text;
BEGIN
 x:=iam_register_customer('https://listing-draft-test.invalid/',sub,sub||'@example.invalid','Test','Manager');
 uid:=(x->>'userId')::uuid; pid:=(x->>'partyId')::uuid;
 INSERT INTO users(email,password_hash,account_type,status) VALUES('staff-'||uuidv7()||'@example.invalid','test','staff','active') RETURNING id INTO staffid;
 UPDATE parties SET kyc_status='approved', date_of_birth=(current_date-interval '30 years')::date, nationality_id=(SELECT id FROM countries WHERE iso2='IN'), residence_country_id=(SELECT id FROM countries WHERE iso2='AE'), kyc_verified_at=now() WHERE id=pid;
 INSERT INTO manager_profiles(party_id,trading_name,exposure_limit,approved_at) VALUES(pid,'Synthetic manager',1000000,now());
 INSERT INTO party_roles(party_id,role_code,status,approved_by,approved_at) VALUES(pid,'manager','active',staffid,now());
 INSERT INTO users(email,password_hash,account_type,status) VALUES('owner-'||uuidv7()||'@example.invalid','test','staff','active') RETURNING id INTO owner_id;
 INSERT INTO user_roles(user_id,role_id) SELECT owner_id,id FROM roles WHERE code='owner';
 SELECT id INTO india FROM countries WHERE iso2='IN';
 SELECT id INTO uae FROM countries WHERE iso2='AE';
 denied:=false; BEGIN PERFORM port_save(owner_id,NULL,NULL,'AEZZ2','adw052 wrong country',india,true,'CI'); EXCEPTION WHEN check_violation THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'code from another country accepted'; END IF;
 load:=(port_save(owner_id,NULL,NULL,'INZZ2','adw052 loading',india,true,'CI')->>'id')::uuid;
 disch:=(port_save(owner_id,NULL,NULL,'AEZZ2','adw052 discharge',uae,true,'CI')->>'id')::uuid;
 off:=(port_save(owner_id,NULL,NULL,'INZZ3','adw052 inactive',india,false,'CI')->>'id')::uuid;
 denied:=false; BEGIN PERFORM port_save(owner_id,load,1,'INZZ2','adw052 loading',uae,true,'Move'); EXCEPTION WHEN invalid_parameter_value THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'port moved'; END IF;
 denied:=false; BEGIN PERFORM port_read(uid); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'broker read port master'; END IF;
 x:=trade_port_options(uid,india);
 IF NOT x->'items' @> jsonb_build_array(jsonb_build_object('id',load)) OR x->'items' @> jsonb_build_array(jsonb_build_object('id',off)) THEN RAISE EXCEPTION 'options mismatch %',x; END IF;
 denied:=false; BEGIN PERFORM trade_port_options(staffid,india); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'staff read broker options'; END IF;
 d:=trade_create_listing_draft(uid); lid:=(d->>'id')::uuid;
 plan:=jsonb_build_object('version',1,'name','Test plan','categoryId',(SELECT id FROM product_categories WHERE code='food'),'originCountryId',(SELECT id FROM countries WHERE iso2='IN'),'destinationCountryId',(SELECT id FROM countries WHERE iso2='AE'),'buyerCountryId',(SELECT id FROM countries WHERE iso2='AE'),'buyerName','Test buyer','managerCapitalPct',20,'investorProfitPct',60,'minimumInvestmentCents','100','financialRuleVersionId',(SELECT id FROM financial_rule_versions WHERE code='listing_settlement' AND revision=1),'documentVersionIds','[]'::jsonb,'shipments',jsonb_build_array(jsonb_build_object('name','Test shipment','startDays',0,'goodsCostCents','100000','saleCents','120000','items',jsonb_build_array(jsonb_build_object('description','Test item','quantity','1','unit','kg')),'steps',(SELECT jsonb_agg(jsonb_build_object('name',name,'ownerKind','operations','durationDays',1,'costCents','100','stageNo',stage_no,'verificationRequired',false,'requiredDocuments','[]'::jsonb) ORDER BY stage_no) FROM shipment_stages WHERE stage_no BETWEEN 1 AND 5))));
 denied:=false; BEGIN PERFORM trade_save_listing_plan(uid,lid,plan||jsonb_build_object('loadingPortId',disch)); EXCEPTION WHEN check_violation THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'loading port outside origin country'; END IF;
 denied:=false; BEGIN PERFORM trade_save_listing_plan(uid,lid,plan||jsonb_build_object('dischargePortId',load)); EXCEPTION WHEN check_violation THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'discharge port outside destination country'; END IF;
 denied:=false; BEGIN PERFORM trade_save_listing_plan(uid,lid,plan||jsonb_build_object('loadingPortId',off)); EXCEPTION WHEN check_violation THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'inactive port picked'; END IF;
 denied:=false; BEGIN PERFORM trade_save_listing_plan(uid,lid,plan||jsonb_build_object('loadingPortId',uuidv7())); EXCEPTION WHEN check_violation THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'unknown port picked'; END IF;
 plan:=plan||jsonb_build_object('loadingPortId',load,'dischargePortId',disch);
 result:=trade_save_listing_plan(uid,lid,plan);
 -- Deactivating the port later must not block the draft that already names it.
 UPDATE ports SET is_active=false WHERE id=load;
 result:=trade_save_listing_plan(uid,lid,jsonb_set(plan,'{version}',to_jsonb((result->>'version')::integer)));
 ver:=(result->>'version')::integer;
 UPDATE approval_workflows SET status='published',published_at=now() WHERE code='listing_review' AND subject_type='listing_review' AND revision=1 AND status='draft';
 result:=trade_submit_listing_for_review(uid,lid,ver);
 PERFORM trade_offer_listing_terms(owner_id,(result->>'approvalRequestId')::uuid,1,20,60,100,'Synthetic');
 SELECT o.id INTO STRICT offer FROM listing_terms_offers o JOIN listing_versions v ON v.id=o.listing_version_id WHERE v.listing_id=lid;
 SELECT version INTO ver FROM listings WHERE id=lid;
 PERFORM trade_respond_listing_terms(uid,lid,ver,offer,'accept');
 IF (SELECT count(*) FROM listing_versions WHERE listing_id=lid)<>3
  OR EXISTS(SELECT 1 FROM listing_versions WHERE listing_id=lid AND (loading_port_id IS DISTINCT FROM load OR discharge_port_id IS DISTINCT FROM disch))
 THEN RAISE EXCEPTION 'port lost on a later revision'; END IF;
 IF trade_port_name(disch)<>'adw052 discharge (AEZZ2)' THEN RAISE EXCEPTION 'port name'; END IF;
 IF has_table_privilege('shehnat_api_staff_review','public.ports','SELECT,INSERT,UPDATE,DELETE')
  OR has_function_privilege('shehnat_api_onboarding','public.port_save(uuid,uuid,integer,text,text,uuid,boolean,text)','EXECUTE') THEN RAISE EXCEPTION 'unsafe grant'; END IF;
END $$;
ROLLBACK;
