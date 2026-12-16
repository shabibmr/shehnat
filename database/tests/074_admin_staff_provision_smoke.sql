BEGIN;
SET LOCAL search_path=public,pg_catalog;
DO $$
DECLARE own uuid; reviewer uuid; uid uuid; receipt jsonb; k text:=uuidv7()::text;
BEGIN
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','test','staff','active') RETURNING id INTO own;
 INSERT INTO user_roles(user_id,role_id) SELECT own,id FROM roles WHERE code='owner';
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','test','staff','active') RETURNING id INTO reviewer;
 INSERT INTO user_roles(user_id,role_id) SELECT reviewer,id FROM roles WHERE code='reviewer';
 receipt:=iam_provision_named_staff(own,'https://securetoken.google.com/shehnat-synthetic',k,k||'@example.invalid','reviewer','Synthetic Reviewer','Synthetic verified identity');
 uid:=(receipt->>'id')::uuid;
 IF receipt->>'version'<>'2' OR NOT EXISTS(SELECT 1 FROM users WHERE id=uid AND oidc_subject=k AND staff_display_name='Synthetic Reviewer' AND account_type='staff' AND status='active') THEN RAISE EXCEPTION 'named provision mismatch'; END IF;
 IF staff_self_identity(uid)->'roles' IS DISTINCT FROM '["reviewer"]'::jsonb THEN RAISE EXCEPTION 'provisioned role mismatch'; END IF;
 IF (SELECT count(*) FROM audit_logs WHERE actor_id=own AND entity_id=uid AND action IN ('staff.provision','staff.display_name'))<>2 THEN RAISE EXCEPTION 'provision audit missing'; END IF;
 BEGIN PERFORM iam_provision_named_staff(reviewer,'https://securetoken.google.com/shehnat-synthetic',k||'x',k||'x@example.invalid','owner','Denied','Denied'); RAISE EXCEPTION 'reviewer provisioned owner'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 BEGIN PERFORM iam_provision_named_staff(own,'https://securetoken.google.com/shehnat-synthetic',k||'y',k||'y@example.invalid','reviewer',' ','Invalid'); RAISE EXCEPTION 'blank name accepted'; EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 IF EXISTS(SELECT 1 FROM users WHERE oidc_subject=k||'y') THEN RAISE EXCEPTION 'partial provision'; END IF;
 IF has_function_privilege('shehnat_api_staff_review','public.iam_provision_named_staff(uuid,text,text,text,text,text,text)','EXECUTE') OR has_function_privilege('shehnat_api_onboarding','public.iam_provision_named_staff(uuid,text,text,text,text,text,text)','EXECUTE') THEN RAISE EXCEPTION 'unsafe provisioning grant'; END IF;
END $$;
ROLLBACK;
