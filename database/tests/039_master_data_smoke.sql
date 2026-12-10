BEGIN;
DO $$
DECLARE own uuid; rev uuid; c uuid; x jsonb; y jsonb; denied boolean;
BEGIN
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()::text||'@example.invalid','!test','staff','active') RETURNING id INTO own;
 INSERT INTO user_roles(user_id,role_id) SELECT own,id FROM roles WHERE code='owner';
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()::text||'@example.invalid','!test','staff','active') RETURNING id INTO rev;
 INSERT INTO user_roles(user_id,role_id) SELECT rev,id FROM roles WHERE code='reviewer';
 x:=master_category_save(own,'product-categories',NULL,NULL,'be06_test','Test parent',NULL,true,0,'CI');
 y:=master_category_save(own,'product-categories',NULL,NULL,'be06_child','Test child',(x->>'id')::uuid,true,0,'CI');
 denied:=false; BEGIN PERFORM master_category_save(own,'product-categories',(x->>'id')::uuid,1,'be06_test','Test parent',(y->>'id')::uuid,true,0,'Cycle'); EXCEPTION WHEN check_violation THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'cycle accepted'; END IF;
 denied:=false; BEGIN PERFORM master_category_save(own,'product-categories',(x->>'id')::uuid,1,'be06_test','Test parent',NULL,false,0,'Deactivate'); EXCEPTION WHEN check_violation THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'active child orphaned'; END IF;
 x:=master_goods_save(own,NULL,NULL,'Synthetic prohibited item',true,'CI');
 y:=master_goods_save(own,(x->>'id')::uuid,1,'Synthetic prohibited item',false,'CI deactivate');
 IF y->>'version'<>'2' THEN RAISE EXCEPTION 'version mismatch'; END IF;
 denied:=false; BEGIN PERFORM master_goods_save(own,(x->>'id')::uuid,1,'Synthetic prohibited item',true,'Stale'); EXCEPTION WHEN serialization_failure THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'stale accepted'; END IF;
 SELECT id INTO c FROM countries WHERE iso2='AE';
 x:=master_country_block(own,c,'all','CI');
 y:=master_country_revoke(own,(x->>'id')::uuid,1,'CI revoke');
 IF y->>'revoked_at' IS NULL OR y->>'version'<>'2' THEN RAISE EXCEPTION 'revoke mismatch'; END IF;
 denied:=false; BEGIN PERFORM master_read(rev,'prohibited-goods',0); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'reviewer access'; END IF;
 IF (SELECT count(*) FROM audit_logs WHERE actor_id=own AND action LIKE 'master.%')<>6 THEN RAISE EXCEPTION 'audit mismatch'; END IF;
 IF has_table_privilege('shehnat_api_staff_review','public.prohibited_goods','INSERT,UPDATE,DELETE') OR has_function_privilege('shehnat_api_onboarding','public.master_goods_save(uuid,uuid,integer,text,boolean,text)','EXECUTE') OR has_table_privilege('shehnat_api_staff_review','public.financial_rule_versions','UPDATE') THEN RAISE EXCEPTION 'unsafe grant'; END IF;
END $$;
ROLLBACK;
