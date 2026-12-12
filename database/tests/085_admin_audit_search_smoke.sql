BEGIN;
SET LOCAL search_path=public,pg_catalog;
DO $$
DECLARE own uuid; other_staff uuid; entity uuid:=uuidv7(); stamp timestamptz:=now(); x jsonb; y jsonb; denied boolean; c integer;
BEGIN
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','test','staff','active') RETURNING id INTO own;
 INSERT INTO user_roles(user_id,role_id) SELECT own,id FROM roles WHERE code='owner';
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','test','staff','active') RETURNING id INTO other_staff;
 INSERT INTO user_roles(user_id,role_id) SELECT other_staff,id FROM roles WHERE code='reviewer';
 INSERT INTO audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details,request_id,created_at)
 SELECT own,'user','test.audit.search','synthetic',entity,jsonb_build_object('private','must not leak'),'private-ref',stamp FROM generate_series(1,101);
 x:=public.owner_audit_search(own,'test.audit.search','synthetic',entity,stamp,stamp+interval '1 second',NULL,NULL,100);
 IF jsonb_array_length(x->'items')<>100 OR x->>'hasMore'<>'true' THEN RAISE EXCEPTION 'first page mismatch'; END IF;
 y:=public.owner_audit_search(own,'test.audit.search','synthetic',entity,stamp,stamp+interval '1 second',(x->'nextCursor'->>'createdAt')::timestamptz,(x->'nextCursor'->>'id')::uuid,100);
 IF jsonb_array_length(y->'items')<>1 OR y->>'hasMore'<>'false' OR y->'nextCursor' IS DISTINCT FROM 'null'::jsonb THEN RAISE EXCEPTION 'last page mismatch'; END IF;
 SELECT count(DISTINCT e->>'id') INTO c FROM jsonb_array_elements((x->'items')||(y->'items')) e;
 IF c<>101 THEN RAISE EXCEPTION 'missing or duplicate audit events'; END IF;
 IF EXISTS(SELECT 1 FROM jsonb_array_elements((x->'items')||(y->'items')) e WHERE e ? 'details' OR e ? 'request_id' OR e->>'entity_id'<>entity::text) THEN RAISE EXCEPTION 'audit projection leaked sensitive fields'; END IF;
 denied:=false; BEGIN PERFORM public.owner_audit_search(other_staff,NULL,NULL,NULL,NULL,NULL,NULL,NULL,100); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'reviewer accessed owner audit'; END IF;
 denied:=false; BEGIN PERFORM public.owner_audit_search(own,NULL,NULL,NULL,NULL,NULL,stamp,NULL,100); EXCEPTION WHEN invalid_parameter_value THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'accepted incomplete cursor'; END IF;
 denied:=false; BEGIN PERFORM public.owner_audit_search(own,NULL,NULL,NULL,NULL,NULL,NULL,NULL,101); EXCEPTION WHEN invalid_parameter_value THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'accepted unbounded page'; END IF;
 IF has_function_privilege('shehnat_api_onboarding','public.owner_audit_search(uuid,text,text,uuid,timestamptz,timestamptz,timestamptz,uuid,integer)','EXECUTE') THEN RAISE EXCEPTION 'customer adapter grant'; END IF;
 UPDATE users SET status='suspended' WHERE id=own;
 denied:=false; BEGIN PERFORM public.owner_audit_search(own,NULL,NULL,NULL,NULL,NULL,NULL,NULL,100); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'suspended owner accessed audit'; END IF;
END $$;
ROLLBACK;
