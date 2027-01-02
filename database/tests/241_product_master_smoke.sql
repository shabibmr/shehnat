BEGIN;
DO $$
DECLARE own uuid; rev uuid; cat uuid; x jsonb; y jsonb; f jsonb; denied boolean;
BEGIN
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()::text||'@example.invalid','!test','staff','active') RETURNING id INTO own;
 INSERT INTO user_roles(user_id,role_id) SELECT own,id FROM roles WHERE code='owner';
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()::text||'@example.invalid','!test','staff','active') RETURNING id INTO rev;
 INSERT INTO user_roles(user_id,role_id) SELECT rev,id FROM roles WHERE code='reviewer';
 cat:=(master_category_save(own,'product-categories',NULL,NULL,'adw049_test','Test category',NULL,true,0,'CI')->>'id')::uuid;
 PERFORM unit_save(own,NULL,NULL,'adw049_bag','bag',true,'CI');
 PERFORM unit_save(own,NULL,NULL,'adw049_sack','sack',true,'CI');
 f:=jsonb_build_object('code','adw049_rice','name',' Synthetic rice ','categoryId',cat,'unit','bag','grade','A',
  'hsCode','100630','netWeightKg','25.5','certificates',jsonb_build_array('Origin'),'active',true);

 x:=product_save(own,NULL,NULL,f,'CI');
 IF x->>'name'<>'Synthetic rice' OR x->>'net_weight_kg'<>'25.500' OR x->>'version'<>'1' THEN RAISE EXCEPTION 'create mismatch %',x; END IF;
 y:=product_save(own,(x->>'id')::uuid,1,f-'grade'||'{"grade":"A","unit":"sack"}','CI edit');
 IF y->>'unit'<>'sack' OR y->>'version'<>'2' THEN RAISE EXCEPTION 'edit mismatch'; END IF;

 denied:=false; BEGIN PERFORM product_save(own,(x->>'id')::uuid,1,f,'Stale'); EXCEPTION WHEN serialization_failure THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'stale accepted'; END IF;
 denied:=false; BEGIN PERFORM product_save(own,(x->>'id')::uuid,2,f||'{"code":"adw049_other"}','Recode'); EXCEPTION WHEN invalid_parameter_value THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'code changed'; END IF;
 denied:=false; BEGIN PERFORM product_save(own,NULL,NULL,f||'{"name":"Another","grade":"B"}','Duplicate code'); EXCEPTION WHEN unique_violation THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'duplicate code accepted'; END IF;
 denied:=false; BEGIN PERFORM product_save(own,NULL,NULL,f||'{"code":"adw049_dup","name":"SYNTHETIC RICE","grade":"a"}','Duplicate name'); EXCEPTION WHEN unique_violation THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'duplicate name and grade accepted'; END IF;
 PERFORM product_save(own,NULL,NULL,f||'{"code":"adw049_rice_b","grade":"B"}','Second grade');

 denied:=false; BEGIN PERFORM master_category_save(own,'product-categories',cat,1,'adw049_test','Test category',NULL,false,0,'Deactivate'); EXCEPTION WHEN check_violation THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'category with active products deactivated'; END IF;
 UPDATE products SET is_active=false WHERE category_id=cat;
 PERFORM master_category_save(own,'product-categories',cat,1,'adw049_test','Test category',NULL,false,0,'Deactivate');
 denied:=false; BEGIN PERFORM product_save(own,NULL,NULL,f||'{"code":"adw049_new","grade":"C"}','Inactive category'); EXCEPTION WHEN check_violation THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'inactive category accepted'; END IF;

 x:=product_read(own,'RICE',cat,0);
 IF jsonb_array_length(x->'items')<>2 OR (x->>'hasMore')::boolean THEN RAISE EXCEPTION 'search mismatch %',x; END IF;
 IF jsonb_array_length(product_read(own,'100630',NULL,0)->'items')<2 THEN RAISE EXCEPTION 'hs search mismatch'; END IF;
 denied:=false; BEGIN PERFORM product_read(rev,NULL,NULL,0); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'non-owner read'; END IF;
 denied:=false; BEGIN PERFORM product_save(rev,NULL,NULL,f,'Non-owner'); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'non-owner save'; END IF;
 IF has_table_privilege('shehnat_api_staff_review','public.products','SELECT,INSERT,UPDATE,DELETE')
  OR has_function_privilege('shehnat_api_onboarding','public.product_save(uuid,uuid,integer,jsonb,text)','EXECUTE') THEN RAISE EXCEPTION 'unsafe grant'; END IF;
END $$;
ROLLBACK;
