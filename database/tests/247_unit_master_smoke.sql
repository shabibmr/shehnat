BEGIN;
DO $$
DECLARE own uuid; rev uuid; cat uuid; x jsonb; y jsonb; f jsonb; denied boolean;
BEGIN
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()::text||'@example.invalid','!test','staff','active') RETURNING id INTO own;
 INSERT INTO user_roles(user_id,role_id) SELECT own,id FROM roles WHERE code='owner';
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()::text||'@example.invalid','!test','staff','active') RETURNING id INTO rev;
 INSERT INTO user_roles(user_id,role_id) SELECT rev,id FROM roles WHERE code='reviewer';

 x:=unit_save(own,NULL,NULL,'adw052_bag',' adw052 bag ',true,'CI');
 IF x->>'name'<>'adw052 bag' OR x->>'version'<>'1' THEN RAISE EXCEPTION 'create mismatch %',x; END IF;
 denied:=false; BEGIN PERFORM unit_save(own,NULL,NULL,'adw052_other','ADW052 BAG',true,'Duplicate'); EXCEPTION WHEN unique_violation THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'duplicate name accepted'; END IF;
 denied:=false; BEGIN PERFORM unit_save(own,(x->>'id')::uuid,1,'adw052_other','adw052 bag',true,'Recode'); EXCEPTION WHEN invalid_parameter_value THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'code changed'; END IF;

 cat:=(master_category_save(own,'product-categories',NULL,NULL,'adw052_test','Test category',NULL,true,0,'CI')->>'id')::uuid;
 f:=jsonb_build_object('code','adw052_rice','name','Synthetic ADW-052 rice','categoryId',cat,'unit','adw052 bag','active',true);
 denied:=false; BEGIN PERFORM product_save(own,NULL,NULL,f||'{"unit":"adw052 crate"}','Unknown unit'); EXCEPTION WHEN check_violation THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'unknown unit accepted'; END IF;
 y:=product_save(own,NULL,NULL,f,'CI');

 -- Rename and deactivate the unit: the product keeps its text and can still be edited.
 x:=unit_save(own,(x->>'id')::uuid,1,'adw052_bag','adw052 sack',false,'Rename');
 denied:=false; BEGIN PERFORM unit_save(own,(x->>'id')::uuid,1,'adw052_bag','adw052 bag',true,'Stale'); EXCEPTION WHEN serialization_failure THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'stale accepted'; END IF;
 y:=product_save(own,(y->>'id')::uuid,1,f||'{"grade":"A"}','Edit keeps unit');
 IF y->>'unit'<>'adw052 bag' THEN RAISE EXCEPTION 'unit changed %',y; END IF;
 denied:=false; BEGIN PERFORM product_save(own,(y->>'id')::uuid,2,f||'{"unit":"adw052 sack"}','Inactive unit'); EXCEPTION WHEN check_violation THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'inactive unit accepted'; END IF;

 IF NOT unit_read(own)->'items' @> jsonb_build_array(jsonb_build_object('code','adw052_bag','is_active',false)) THEN RAISE EXCEPTION 'read mismatch'; END IF;
 denied:=false; BEGIN PERFORM unit_read(rev); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'non-owner read'; END IF;
 denied:=false; BEGIN PERFORM unit_save(rev,NULL,NULL,'adw052_x','adw052 x',true,'Non-owner'); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'non-owner save'; END IF;
 IF has_table_privilege('shehnat_api_staff_review','public.units','SELECT,INSERT,UPDATE,DELETE')
  OR has_function_privilege('shehnat_api_onboarding','public.unit_save(uuid,uuid,integer,text,text,boolean,text)','EXECUTE') THEN RAISE EXCEPTION 'unsafe grant'; END IF;
END $$;
ROLLBACK;
