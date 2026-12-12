BEGIN;
SET LOCAL search_path=public,pg_catalog;
DO $$
DECLARE own uuid; reviewer uuid; x jsonb; stamp timestamptz:=now(); entity uuid:=uuidv7();
BEGIN
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','test','staff','active') RETURNING id INTO own;
 INSERT INTO user_roles(user_id,role_id) SELECT own,id FROM roles WHERE code='owner';
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','test','staff','active') RETURNING id INTO reviewer;
 INSERT INTO user_roles(user_id,role_id) SELECT reviewer,id FROM roles WHERE code='reviewer';
 INSERT INTO audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details,created_at)
 SELECT own,'user','synthetic.export','synthetic',entity,jsonb_build_object('secret','never export'),stamp FROM generate_series(1,101);
 x:=owner_audit_export(own,'synthetic.export','synthetic',entity,stamp-interval '1 day',stamp+interval '1 day','Synthetic acceptance');
 IF x->>'count'<>'101' OR jsonb_array_length(x->'items')<>101 OR EXISTS(SELECT 1 FROM jsonb_array_elements(x->'items') e WHERE e ? 'details' OR e ? 'request_id') THEN RAISE EXCEPTION 'incomplete or sensitive export'; END IF;
 IF NOT EXISTS(SELECT 1 FROM audit_logs WHERE id=(x->>'exportId')::uuid AND actor_id=own AND action='audit.export' AND details->>'count'='101') THEN RAISE EXCEPTION 'export audit missing'; END IF;
 BEGIN PERFORM owner_audit_export(reviewer,NULL,NULL,NULL,stamp-interval '1 day',stamp+interval '1 day','Denied'); RAISE EXCEPTION 'unauthorized export'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 BEGIN PERFORM owner_audit_export(own,NULL,NULL,NULL,stamp-interval '32 days',stamp,'Invalid'); RAISE EXCEPTION 'unbounded date range'; EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 INSERT INTO audit_logs(actor_kind,action,entity_type,entity_id,created_at) SELECT 'system','synthetic.export','synthetic',entity,stamp FROM generate_series(1,900);
 BEGIN PERFORM owner_audit_export(own,'synthetic.export','synthetic',entity,stamp-interval '1 day',stamp+interval '1 day','Oversized'); RAISE EXCEPTION 'truncated export accepted'; EXCEPTION WHEN program_limit_exceeded THEN NULL; END;
 IF (SELECT count(*) FROM audit_logs WHERE actor_id=own AND action='audit.export')<>1 THEN RAISE EXCEPTION 'failed export audited as success'; END IF;
 IF has_function_privilege('shehnat_api_onboarding','public.owner_audit_export(uuid,text,text,uuid,timestamptz,timestamptz,text)','EXECUTE') THEN RAISE EXCEPTION 'customer grant'; END IF;
END $$;
ROLLBACK;
