BEGIN;
DO $$
DECLARE denied boolean; u uuid;
BEGIN
 IF EXISTS(SELECT 1 FROM pg_proc p CROSS JOIN LATERAL aclexplode(coalesce(p.proacl,acldefault('f',p.proowner))) a WHERE p.oid IN ('treasury_propose_overdue(uuid,uuid,bigint,text)'::regprocedure,'treasury_review_request(uuid,uuid,integer,text,uuid,text)'::regprocedure) AND a.grantee=0 AND a.privilege_type='EXECUTE') THEN RAISE EXCEPTION 'public treasury command access'; END IF;
 denied:=false;
 BEGIN PERFORM treasury_propose_overdue(uuidv7(),uuidv7(),100,'Test'); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'unknown actor accepted'; END IF;
 INSERT INTO users(email,password_hash,account_type,status) VALUES('treasury-command-'||uuidv7()||'@example.invalid','test','staff','active') RETURNING id INTO u;
 INSERT INTO user_roles(user_id,role_id) SELECT u,id FROM roles WHERE code='finance';
 denied:=false;
 BEGIN PERFORM treasury_propose_overdue(u,uuidv7(),0,'Test'); EXCEPTION WHEN invalid_parameter_value THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'invalid amount accepted'; END IF;
 denied:=false;
 BEGIN PERFORM treasury_review_request(u,uuidv7(),1,'approve',NULL,NULL); EXCEPTION WHEN no_data_found THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'missing request accepted'; END IF;
END $$;
ROLLBACK;
