BEGIN;
SET LOCAL search_path=public,pg_catalog;
DO $$
DECLARE own uuid; customer_id uuid; x jsonb; denied boolean; f text;
BEGIN
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','test','staff','active') RETURNING id INTO own;
 INSERT INTO user_roles(user_id,role_id) SELECT own,id FROM roles WHERE code='owner';
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','test','customer','active') RETURNING id INTO customer_id;

 x:=public.staff_broker_approval_queue_page(own,NULL,'all',NULL,NULL,100);
 IF jsonb_typeof(x->'items')<>'array' OR x->>'hasMore' IS NULL THEN RAISE EXCEPTION 'broker queue shape'; END IF;
 denied:=false; BEGIN PERFORM public.staff_broker_approval_queue_page(customer_id,NULL,'all',NULL,NULL,50); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'customer broker queue access'; END IF;
 denied:=false; BEGIN PERFORM public.staff_broker_approval_queue_page(own,'waiver','all',NULL,NULL,50); EXCEPTION WHEN invalid_parameter_value THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'non-broker queue type'; END IF;
 IF public.staff_registration_broker(own,uuidv7()) IS NOT NULL THEN RAISE EXCEPTION 'unknown registration has no broker'; END IF;

 FOREACH f IN ARRAY ARRAY[
  'public.staff_broker_approval_queue_page(uuid,text,text,timestamptz,uuid,integer)',
  'public.staff_registration_broker(uuid,uuid)'] LOOP
  IF has_function_privilege('shehnat_api_onboarding',f,'EXECUTE') OR NOT has_function_privilege('shehnat_api_staff_review',f,'EXECUTE') THEN RAISE EXCEPTION 'wrong grant on %',f; END IF;
 END LOOP;
END $$;
ROLLBACK;
