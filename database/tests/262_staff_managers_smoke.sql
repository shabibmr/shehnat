BEGIN;
SET LOCAL search_path=public,pg_catalog;
CREATE FUNCTION pg_temp.person(p_role text) RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE made uuid;
BEGIN
 INSERT INTO public.users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','t','staff','active') RETURNING id INTO made;
 INSERT INTO public.user_roles(user_id,role_id) SELECT made,id FROM public.roles WHERE code=p_role;
 RETURN made;
END $$;
CREATE FUNCTION pg_temp.role(p_owner uuid,p_name text,p_ticks text[]) RETURNS text LANGUAGE plpgsql AS $$
DECLARE made uuid;
BEGIN
 made:=(public.staff_role_save(p_owner,NULL,NULL,p_name,p_ticks,true,'Smoke')->>'id')::uuid;
 RETURN (SELECT code FROM public.roles WHERE id=made);
END $$;
-- Each helper runs one command and returns its error code, or 'ok'.
CREATE FUNCTION pg_temp.manage(p_actor uuid,p_target uuid,p_action text,p_value text) RETURNS text LANGUAGE plpgsql AS $$
BEGIN
 PERFORM public.owner_staff_manage(p_actor,p_target,(SELECT version FROM public.users WHERE id=p_target),p_action,p_value,'Smoke'); RETURN 'ok';
EXCEPTION WHEN OTHERS THEN RETURN SQLSTATE;
END $$;
CREATE FUNCTION pg_temp.reset(p_actor uuid,p_target uuid) RETURNS text LANGUAGE plpgsql AS $$
BEGIN
 PERFORM public.staff_password_target(p_actor,p_target,(SELECT version FROM public.users WHERE id=p_target),'Smoke'); RETURN 'ok';
EXCEPTION WHEN OTHERS THEN RETURN SQLSTATE;
END $$;
CREATE FUNCTION pg_temp.make(p_actor uuid,p_username text,p_role text) RETURNS text LANGUAGE plpgsql AS $$
BEGIN
 PERFORM public.staff_create(p_actor,'https://securetoken.google.com/synthetic-project','sub-'||p_username,p_username,'Synthetic',p_role,'Smoke'); RETURN 'ok';
EXCEPTION WHEN OTHERS THEN RETURN SQLSTATE;
END $$;
CREATE FUNCTION pg_temp.edit(p_actor uuid,p_code text,p_ticks text[],p_name text DEFAULT NULL,p_active boolean DEFAULT true) RETURNS text LANGUAGE plpgsql AS $$
DECLARE r public.roles%ROWTYPE;
BEGIN
 SELECT * INTO r FROM public.roles WHERE code=p_code;
 PERFORM public.staff_role_save(p_actor,r.id,r.version,coalesce(p_name,r.name),p_ticks,p_active,'Smoke'); RETURN 'ok';
EXCEPTION WHEN OTHERS THEN RETURN SQLSTATE;
END $$;
CREATE FUNCTION pg_temp.listed(p_actor uuid,p_code text) RETURNS text LANGUAGE sql AS $$
 SELECT (i->>'canEdit')||' '||(i->>'canAssign') FROM jsonb_array_elements(public.staff_role_list(p_actor)->'items') i WHERE i->>'code'=p_code
$$;
CREATE FUNCTION pg_temp.reachable(p_actor uuid,p_target uuid) RETURNS boolean LANGUAGE sql AS $$
 SELECT (i->>'can_manage')::boolean FROM jsonb_array_elements(public.owner_staff_directory(p_actor,NULL,100)->'items') i WHERE i->>'id'=p_target::text
$$;

DO $$
DECLARE own uuid; other_owner uuid; rev uuid; fin uuid; mgr uuid; peer uuid; junior uuid; wide uuid; held uuid; n integer;
 manager_role text; junior_role text; lister_role text; approver_role text; made_role text;
BEGIN
 own:=pg_temp.person('owner'); other_owner:=pg_temp.person('owner'); rev:=pg_temp.person('reviewer'); fin:=pg_temp.person('finance');
 manager_role:=pg_temp.role(own,'Smoke manager',ARRAY['application.review','staff.manage']);
 junior_role:=pg_temp.role(own,'Smoke junior',ARRAY['application.review']);
 lister_role:=pg_temp.role(own,'Smoke lister',ARRAY['application.review','listing.review']);
 approver_role:=pg_temp.role(own,'Smoke approver',ARRAY['application.review','application.approve']);
 mgr:=pg_temp.person(manager_role);
 wide:=pg_temp.person(lister_role);

 -- Only the owner and a staff manager open the staff screens.
 junior:=pg_temp.person(junior_role);
 BEGIN PERFORM owner_staff_directory(junior,NULL,100); RAISE EXCEPTION 'non-manager listed staff'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 BEGIN PERFORM staff_role_list(rev); RAISE EXCEPTION 'reviewer listed roles'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 IF pg_temp.manage(junior,mgr,'display_name','No')<>'42501' OR pg_temp.make(junior,'smoke.nope',junior_role)<>'42501' THEN RAISE EXCEPTION 'non-manager acted'; END IF;

 -- A staff manager creates and runs accounts within their own access.
 IF pg_temp.make(mgr,'smoke.one',junior_role)<>'ok' THEN RAISE EXCEPTION 'manager could not create'; END IF;
 SELECT id INTO held FROM users WHERE staff_username='smoke.one';
 IF pg_temp.manage(mgr,held,'display_name','Renamed')<>'ok' OR pg_temp.reset(mgr,held)<>'ok'
  OR pg_temp.manage(mgr,held,'status','suspended')<>'ok' OR pg_temp.manage(mgr,held,'status','active')<>'ok' THEN RAISE EXCEPTION 'manager could not manage'; END IF;
 IF pg_temp.edit(mgr,junior_role,ARRAY['application.review'],'Smoke junior renamed')<>'ok' THEN RAISE EXCEPTION 'manager could not edit a role within reach'; END IF;
 made_role:=pg_temp.role(mgr,'Smoke made by manager',ARRAY['staff.manage']);
 IF pg_temp.manage(mgr,held,'grant_role',made_role)<>'ok' OR pg_temp.manage(mgr,held,'revoke_role',made_role)<>'ok' THEN RAISE EXCEPTION 'manager could not grant'; END IF;

 -- Never beyond their own access, and never what only the owner handles.
 IF pg_temp.make(mgr,'smoke.two','reviewer')<>'42501' OR pg_temp.make(mgr,'smoke.two','finance')<>'42501' OR pg_temp.make(mgr,'smoke.two','operations')<>'42501'
  OR pg_temp.make(mgr,'smoke.two',lister_role)<>'42501' OR pg_temp.make(mgr,'smoke.two',approver_role)<>'42501' OR pg_temp.make(mgr,'smoke.two',manager_role)<>'42501' THEN RAISE EXCEPTION 'manager created too wide'; END IF;
 IF pg_temp.manage(mgr,held,'grant_role','finance')<>'42501' OR pg_temp.manage(mgr,held,'grant_role',lister_role)<>'42501' OR pg_temp.manage(mgr,held,'grant_role',manager_role)<>'42501' THEN RAISE EXCEPTION 'manager granted too wide'; END IF;
 FOREACH n IN ARRAY ARRAY[1,2,3,4,5] LOOP
  DECLARE target uuid:=(ARRAY[own,other_owner,rev,fin,wide])[n];
  BEGIN
   IF pg_temp.manage(mgr,target,'display_name','No')<>'42501' OR pg_temp.manage(mgr,target,'status','suspended')<>'42501'
    OR pg_temp.manage(mgr,target,'grant_role',junior_role)<>'42501' OR pg_temp.reset(mgr,target)<>'42501' THEN RAISE EXCEPTION 'manager reached target %',n; END IF;
   IF pg_temp.reachable(mgr,target) THEN RAISE EXCEPTION 'target % shown as manageable',n; END IF;
  END;
 END LOOP;
 IF pg_temp.manage(mgr,mgr,'display_name','No')<>'42501' OR pg_temp.reachable(mgr,mgr) OR NOT pg_temp.reachable(mgr,held) THEN RAISE EXCEPTION 'self or reach wrong'; END IF;
 IF pg_temp.edit(mgr,manager_role,ARRAY['application.review','staff.manage'],'Mine')<>'42501' THEN RAISE EXCEPTION 'manager edited a role they hold'; END IF;
 IF pg_temp.edit(mgr,lister_role,ARRAY['application.review'])<>'42501' OR pg_temp.edit(mgr,approver_role,ARRAY['application.review'])<>'42501' THEN RAISE EXCEPTION 'manager narrowed a wider role'; END IF;
 IF pg_temp.edit(mgr,junior_role,ARRAY['application.review','application.approve'])<>'42501' OR pg_temp.edit(mgr,junior_role,ARRAY['application.review','listing.review'])<>'42501' THEN RAISE EXCEPTION 'manager widened a role'; END IF;
 BEGIN PERFORM pg_temp.role(mgr,'Smoke too wide',ARRAY['bank.verify']); RAISE EXCEPTION 'manager made a money role'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 IF pg_temp.listed(mgr,junior_role)<>'true true' OR pg_temp.listed(mgr,manager_role)<>'false false' OR pg_temp.listed(mgr,approver_role)<>'false false'
  OR pg_temp.listed(mgr,'reviewer')<>'false false' OR pg_temp.listed(mgr,'owner')<>'false false' THEN RAISE EXCEPTION 'role flags wrong'; END IF;
 IF pg_temp.listed(own,junior_role)<>'true true' OR pg_temp.listed(own,'finance')<>'false true' OR pg_temp.listed(own,'owner')<>'false false' OR NOT pg_temp.reachable(own,fin) THEN RAISE EXCEPTION 'owner flags changed'; END IF;

 -- A general role that an owner-handled person also holds is the owner's to edit.
 IF pg_temp.manage(own,fin,'grant_role',junior_role)<>'ok' THEN RAISE EXCEPTION 'owner grant'; END IF;
 IF pg_temp.edit(mgr,junior_role,ARRAY['application.review'],'Smoke changed')<>'42501' OR pg_temp.listed(mgr,junior_role)<>'false true' THEN RAISE EXCEPTION 'manager edited a role a finance person holds'; END IF;

 -- Manage staff never goes with owner-handled access, whoever asks.
 IF pg_temp.manage(own,mgr,'grant_role','finance')<>'23514' OR pg_temp.manage(own,mgr,'grant_role','reviewer')<>'23514'
  OR pg_temp.manage(own,mgr,'grant_role',approver_role)<>'23514' OR pg_temp.manage(own,fin,'grant_role',manager_role)<>'23514' THEN RAISE EXCEPTION 'combination granted'; END IF;
 IF pg_temp.edit(own,junior_role,ARRAY['application.review','staff.manage'])<>'23514' THEN RAISE EXCEPTION 'combination made by editing a role'; END IF;
 IF pg_temp.edit(own,manager_role,ARRAY['application.review','application.approve','staff.manage'])<>'22023'
  OR pg_temp.edit(own,manager_role,ARRAY['staff.manage','treasury.manage'])<>'22023' THEN RAISE EXCEPTION 'mixed role saved'; END IF;
 IF pg_temp.manage(own,mgr,'grant_role',lister_role)<>'ok' OR pg_temp.edit(own,lister_role,ARRAY['bank.verify'])<>'23514' THEN RAISE EXCEPTION 'combination made by widening a second role'; END IF;

 -- A role given outside these commands never makes a manager who can also approve.
 peer:=pg_temp.person(manager_role);
 IF pg_temp.reachable(mgr,peer) IS NOT TRUE THEN RAISE EXCEPTION 'peer manager not reachable'; END IF;
 INSERT INTO user_roles(user_id,role_id) SELECT peer,id FROM roles WHERE code='finance';
 IF pg_temp.manage(peer,held,'display_name','No')<>'42501' THEN RAISE EXCEPTION 'mixed account still manages'; END IF;

 -- Removing the tick stops the next command.
 IF pg_temp.edit(own,manager_role,ARRAY['application.review'])<>'ok' THEN RAISE EXCEPTION 'owner could not remove the tick'; END IF;
 IF pg_temp.manage(mgr,held,'display_name','No')<>'42501' THEN RAISE EXCEPTION 'removed manager still acts'; END IF;

 IF NOT EXISTS(SELECT 1 FROM audit_logs WHERE actor_id=mgr AND action='staff.provision' AND entity_id=held)
  OR NOT EXISTS(SELECT 1 FROM audit_logs WHERE actor_id=mgr AND action='staff.status' AND entity_id=held) THEN RAISE EXCEPTION 'manager actions not audited'; END IF;
 IF has_function_privilege('shehnat_api_staff_review','public.iam_change_staff_role(uuid,uuid,integer,text,boolean,text)','EXECUTE')
  OR has_function_privilege('shehnat_api_staff_review','public.iam_set_staff_status(uuid,uuid,integer,text,text)','EXECUTE')
  OR has_function_privilege('shehnat_api_staff_review','public.staff_may_manage(uuid,uuid)','EXECUTE') THEN RAISE EXCEPTION 'unexpected grants'; END IF;
 RAISE NOTICE 'SMOKE262 OK';
END $$;
ROLLBACK;
