BEGIN;
SET LOCAL search_path=public,pg_catalog;
DO $$
DECLARE own uuid; target uuid; other_owner uuid; x jsonb;
BEGIN
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','test','staff','active') RETURNING id INTO own;
 INSERT INTO user_roles(user_id,role_id) SELECT own,id FROM roles WHERE code='owner';
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','test','staff','active') RETURNING id INTO other_owner;
 INSERT INTO user_roles(user_id,role_id) SELECT other_owner,id FROM roles WHERE code='owner';
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','test','staff','active') RETURNING id INTO target;
 INSERT INTO user_roles(user_id,role_id) SELECT target,id FROM roles WHERE code='reviewer';
 BEGIN PERFORM owner_staff_manage(target,own,1,'status','suspended','Denied'); RAISE EXCEPTION 'reviewer escalation'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 BEGIN PERFORM owner_staff_manage(own,other_owner,1,'display_name','Changed','Denied'); RAISE EXCEPTION 'owner target changed'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 x:=owner_staff_manage(own,target,1,'grant_role','finance','Synthetic grant');
 IF x->>'version'<>'2' THEN RAISE EXCEPTION 'role grant version'; END IF;
 BEGIN PERFORM owner_staff_manage(own,target,1,'status','suspended','Stale'); RAISE EXCEPTION 'stale command'; EXCEPTION WHEN serialization_failure THEN NULL; END;
 x:=owner_staff_manage(own,target,2,'revoke_role','finance','Synthetic revoke');
 IF x->>'version'<>'3' THEN RAISE EXCEPTION 'role revoke version'; END IF;
 x:=owner_staff_manage(own,target,3,'status','suspended','Synthetic suspend');
 IF x->>'version'<>'4' OR (SELECT status FROM users WHERE id=target)<>'suspended' THEN RAISE EXCEPTION 'suspension mismatch'; END IF;
 x:=owner_staff_manage(own,target,4,'status','active','Synthetic reactivate');
 IF x->>'version'<>'5' OR (SELECT status FROM users WHERE id=target)<>'active' THEN RAISE EXCEPTION 'activation mismatch'; END IF;
 IF (SELECT count(*) FROM audit_logs WHERE actor_id=own AND entity_id=target AND action IN ('staff.role.grant','staff.role.revoke','staff.status'))<>4 THEN RAISE EXCEPTION 'audit missing'; END IF;
 IF has_function_privilege('shehnat_api_staff_review','public.iam_provision_staff(uuid,text,text,text,text,text)','EXECUTE') OR has_function_privilege('shehnat_api_staff_review','public.iam_change_staff_role(uuid,uuid,integer,text,boolean,text)','EXECUTE') OR has_function_privilege('shehnat_api_onboarding','public.owner_staff_manage(uuid,uuid,integer,text,text,text)','EXECUTE') THEN RAISE EXCEPTION 'unexpected grants'; END IF;
END $$;
ROLLBACK;
