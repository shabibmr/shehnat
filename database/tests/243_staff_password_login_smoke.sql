BEGIN;
SET LOCAL search_path=public,pg_catalog;
DO $$
DECLARE own uuid; rev uuid; other_owner uuid; made uuid; x jsonb; bad text[]; denied boolean;
 iss constant text:='https://securetoken.google.com/synthetic-project';
BEGIN
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','test','staff','active') RETURNING id INTO own;
 INSERT INTO user_roles(user_id,role_id) SELECT own,id FROM roles WHERE code='owner';
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','test','staff','active') RETURNING id INTO other_owner;
 INSERT INTO user_roles(user_id,role_id) SELECT other_owner,id FROM roles WHERE code='owner';
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','test','staff','active') RETURNING id INTO rev;
 INSERT INTO user_roles(user_id,role_id) SELECT rev,id FROM roles WHERE code='reviewer';

 x:=staff_create(own,iss,'adw054-one','adw054.smoke','Synthetic Staff','finance','Synthetic create');
 made:=(x->>'id')::uuid;
 IF (SELECT (staff_username,email::text,staff_display_name,account_type,status,oidc_issuer,oidc_subject,version)::text FROM users WHERE id=made)
  IS DISTINCT FROM (SELECT ('adw054.smoke','adw054.smoke@staff.shehnat.invalid','Synthetic Staff','staff','active',iss,'adw054-one',(x->>'version')::integer)::text) THEN RAISE EXCEPTION 'created staff mismatch'; END IF;
 IF (SELECT array_agg(r.code::text) FROM user_roles ur JOIN roles r ON r.id=ur.role_id WHERE ur.user_id=made AND ur.revoked_at IS NULL)<>ARRAY['finance'] THEN RAISE EXCEPTION 'starting role mismatch'; END IF;
 IF NOT EXISTS(SELECT 1 FROM audit_logs WHERE actor_id=own AND entity_id=made AND action='staff.provision') THEN RAISE EXCEPTION 'creation audit missing'; END IF;
 IF staff_self_identity(made)->>'username'<>'adw054.smoke' OR staff_self_identity(rev)->'username'<>'null'::jsonb THEN RAISE EXCEPTION 'identity username mismatch'; END IF;
 IF NOT EXISTS(SELECT 1 FROM jsonb_array_elements(owner_staff_directory(own,NULL,100)->'items') i WHERE i->>'id'=made::text AND i->>'username'='adw054.smoke') THEN RAISE EXCEPTION 'directory username missing'; END IF;

 denied:=false; BEGIN PERFORM staff_create(own,iss,'adw054-two','adw054.smoke','Synthetic Staff','finance','Duplicate'); EXCEPTION WHEN unique_violation THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'duplicate username accepted'; END IF;
 denied:=false; BEGIN PERFORM staff_create(rev,iss,'adw054-two','adw054.two','Synthetic Staff','finance','Not owner'); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'reviewer created staff'; END IF;
 FOREACH bad SLICE 1 IN ARRAY ARRAY[['adw054.two','owner'],['Adw054','finance'],['ab','finance'],['1adw','finance'],['adw..two','finance'],['adw054.','finance'],['a@b.c','finance'],[repeat('a',31),'finance']] LOOP
  denied:=false; BEGIN PERFORM staff_create(own,iss,'adw054-two',bad[1],'Synthetic Staff',bad[2],'Invalid'); EXCEPTION WHEN invalid_parameter_value THEN denied:=true; END;
  IF NOT denied THEN RAISE EXCEPTION 'accepted % as %',bad[1],bad[2]; END IF;
 END LOOP;

 x:=staff_password_target(own,made,(SELECT version FROM users WHERE id=made),'Synthetic reset');
 IF x->>'subject'<>'adw054-one' OR (x->>'version')::integer<>(SELECT version FROM users WHERE id=made) THEN RAISE EXCEPTION 'reset target mismatch'; END IF;
 IF NOT EXISTS(SELECT 1 FROM audit_logs WHERE actor_id=own AND entity_id=made AND action='staff.password_reset_requested') THEN RAISE EXCEPTION 'reset audit missing'; END IF;
 denied:=false; BEGIN PERFORM staff_password_target(own,made,1,'Stale'); EXCEPTION WHEN serialization_failure THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'stale reset'; END IF;
 denied:=false; BEGIN PERFORM staff_password_target(own,rev,1,'Google account'); EXCEPTION WHEN invalid_parameter_value THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'reset without a password login'; END IF;
 denied:=false; BEGIN PERFORM staff_password_target(own,own,1,'Self'); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'self reset'; END IF;
 denied:=false; BEGIN PERFORM staff_password_target(own,other_owner,1,'Owner'); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'owner reset'; END IF;
 denied:=false; BEGIN PERFORM staff_password_target(rev,made,(SELECT version FROM users WHERE id=made),'Not owner'); EXCEPTION WHEN insufficient_privilege THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'reviewer reset'; END IF;
 denied:=false; BEGIN UPDATE users SET staff_username='adw054.other' WHERE id=made; EXCEPTION WHEN check_violation THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'username drifted from its address'; END IF;

 IF has_function_privilege('shehnat_api_onboarding','public.staff_create(uuid,text,text,text,text,text,text)','EXECUTE')
  OR has_function_privilege('shehnat_api_onboarding','public.staff_password_target(uuid,uuid,integer,text)','EXECUTE')
  OR has_function_privilege('shehnat_api_staff_review','public.iam_provision_named_staff(uuid,text,text,text,text,text,text)','EXECUTE')
  OR NOT has_function_privilege('shehnat_api_staff_review','public.staff_create(uuid,text,text,text,text,text,text)','EXECUTE') THEN RAISE EXCEPTION 'unexpected grants'; END IF;
END $$;
ROLLBACK;
