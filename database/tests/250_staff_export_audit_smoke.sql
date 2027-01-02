BEGIN;
SET LOCAL search_path=public,pg_catalog;
DO $$
DECLARE rev uuid; gone uuid; customer uuid; entity uuid:=uuidv7(); x jsonb;
BEGIN
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','t','staff','active') RETURNING id INTO rev;
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','t','staff','suspended') RETURNING id INTO gone;
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','t','customer','active') RETURNING id INTO customer;
 x:=staff_record_export(rev,'investor-statement','pdf',12,entity);
 IF NOT EXISTS(SELECT 1 FROM audit_logs WHERE id=(x->>'exportId')::uuid AND actor_id=rev AND action='report.export' AND entity_type='report'
  AND entity_id=entity AND details=jsonb_build_object('report','investor-statement','format','pdf','rows',12)) THEN RAISE EXCEPTION 'export not recorded'; END IF;
 PERFORM staff_record_export(rev,'investors','xlsx',0,NULL);
 BEGIN PERFORM staff_record_export(gone,'investors','pdf',1,NULL); RAISE EXCEPTION 'suspended staff exported'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 BEGIN PERFORM staff_record_export(customer,'investors','pdf',1,NULL); RAISE EXCEPTION 'customer exported'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 BEGIN PERFORM staff_record_export(rev,'investors','csv',1,NULL); RAISE EXCEPTION 'bad format'; EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 BEGIN PERFORM staff_record_export(rev,'Free text','pdf',1,NULL); RAISE EXCEPTION 'bad report'; EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 BEGIN PERFORM staff_record_export(rev,'investors','pdf',10001,NULL); RAISE EXCEPTION 'bad count'; EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 IF (SELECT count(*) FROM audit_logs WHERE actor_id IN (rev,gone,customer) AND action='report.export')<>2 THEN RAISE EXCEPTION 'refused export recorded'; END IF;
 IF has_function_privilege('shehnat_api_onboarding','public.staff_record_export(uuid,text,text,integer,uuid)','EXECUTE') THEN RAISE EXCEPTION 'customer grant'; END IF;
END $$;
ROLLBACK;
