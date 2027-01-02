BEGIN;
SET LOCAL search_path=public,pg_catalog;
-- Everything the database would let this staff member do, as one comparable string.
CREATE FUNCTION pg_temp.can(p uuid) RETURNS text LANGUAGE plpgsql AS $$
DECLARE got text[]:='{}'; r record;
BEGIN
 IF public.treasury_staff(p) THEN got:=array_append(got,'treasury'); END IF;
 BEGIN PERFORM public.treasury_require_permission(p); got:=array_append(got,'treasury_command'); EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 BEGIN PERFORM public.bank_require_staff(p); got:=array_append(got,'bank'); EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 IF (public.overrun_staff_capabilities(p)->>'finance')::boolean THEN got:=array_append(got,'finance'); END IF;
 IF (public.overrun_staff_capabilities(p)->>'operations')::boolean THEN got:=array_append(got,'operations'); END IF;
 BEGIN IF public.shipment_actor(p,uuidv7())='operations' THEN got:=array_append(got,'shipment'); END IF; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 IF public.amendment_assignee_valid(uuidv7(),'operations',p) THEN got:=array_append(got,'assignee'); END IF;
 FOR r IN SELECT w.subject_type::text AS kind,s.id FROM public.approval_workflow_steps s JOIN public.approval_workflows w ON w.id=s.workflow_id LOOP
  IF public.common_can_review(p,r.id) THEN got:=array_append(got,'review:'||r.kind); END IF;
 END LOOP;
 RETURN array_to_string(ARRAY(SELECT t FROM unnest(got) t GROUP BY t ORDER BY t COLLATE "C"),' ');
END $$;
CREATE FUNCTION pg_temp.person(p_role text) RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE made uuid;
BEGIN
 INSERT INTO public.users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','t','staff','active') RETURNING id INTO made;
 IF p_role IS NOT NULL THEN INSERT INTO public.user_roles(user_id,role_id) SELECT made,id FROM public.roles WHERE code=p_role; END IF;
 RETURN made;
END $$;
-- Runs one save and returns the error code, or 'ok'.
CREATE FUNCTION pg_temp.try(p_actor uuid,p_id uuid,p_version integer,p_name text,p_ticks text[],p_active boolean,p_reason text DEFAULT 'Smoke') RETURNS text LANGUAGE plpgsql AS $$
BEGIN
 PERFORM public.staff_role_save(p_actor,p_id,p_version,p_name,p_ticks,p_active,p_reason); RETURN 'ok';
EXCEPTION WHEN OTHERS THEN RETURN SQLSTATE;
END $$;

DO $$
DECLARE own uuid; rev uuid; ops uuid; fin uuid; worker uuid; u uuid; x jsonb; rid uuid; role_code text; ver integer; got text; n integer;
 country uuid; p uuid; b uuid; w uuid; ext uuid; wd uuid; aid uuid; vid uuid; subid uuid; wid uuid; sid uuid; req uuid;
 approve_apps text:='review:identity_kyc review:investor_registration review:kyc_renewal review:manager_registration';
 c record;
BEGIN
 own:=pg_temp.person('owner'); rev:=pg_temp.person('reviewer'); ops:=pg_temp.person('operations'); fin:=pg_temp.person('finance');

 -- Built-in roles keep exactly what they had.
 IF pg_temp.can(rev)<>'review:identity_kyc review:investor_registration review:kyc_renewal review:listing_review review:manager_registration' THEN RAISE EXCEPTION 'reviewer changed: %',pg_temp.can(rev); END IF;
 IF pg_temp.can(ops)<>'assignee operations shipment' THEN RAISE EXCEPTION 'operations changed: %',pg_temp.can(ops); END IF;
 IF pg_temp.can(fin)<>'bank finance review:treasury_funding treasury treasury_command' THEN RAISE EXCEPTION 'finance changed: %',pg_temp.can(fin); END IF;
 IF pg_temp.can(own)<>'assignee bank finance operations review:identity_kyc review:investor_registration review:kyc_renewal review:listing_review review:manager_registration review:treasury_funding shipment treasury treasury_command' THEN RAISE EXCEPTION 'owner changed: %',pg_temp.can(own); END IF;

 -- Each tick set does its own work and nothing else.
 x:=staff_role_save(own,NULL,NULL,'Smoke custom',ARRAY['application.review'],true,'Create');
 rid:=(x->>'id')::uuid; SELECT code INTO role_code FROM roles WHERE id=rid;
 IF (x->>'version')::integer<>1 OR role_code !~ '^custom_[0-9a-f]{32}$' THEN RAISE EXCEPTION 'created role %',x; END IF;
 worker:=pg_temp.person(role_code);
 ver:=1;
 FOR c IN SELECT * FROM (VALUES
   (ARRAY['application.review'],''),
   (ARRAY['application.review','application.approve'],approve_apps),
   (ARRAY['application.review','listing.review'],''),
   (ARRAY['application.review','listing.review','listing.approve'],'review:listing_review'),
   (ARRAY['bank.verify'],'bank'),
   (ARRAY['treasury.manage'],'finance review:treasury_funding treasury treasury_command'),
   (ARRAY['shipment.operate'],'assignee operations shipment')) AS t(ticks,expected)
 LOOP
  ver:=(staff_role_save(own,rid,ver,'Smoke custom',c.ticks,true,'Change ticks')->>'version')::integer;
  got:=pg_temp.can(worker);
  IF got<>c.expected THEN RAISE EXCEPTION 'ticks % gave "%"',c.ticks,got; END IF;
  IF common_is_owner(worker) THEN RAISE EXCEPTION 'custom role became owner'; END IF;
 END LOOP;

 -- A treasury tick also counts as finance where commands asked for the finance role.
 ver:=(staff_role_save(own,rid,ver,'Smoke custom',ARRAY['treasury.manage'],true,'Treasury')->>'version')::integer;
 BEGIN PERFORM staff_shareholder_review(worker,uuidv7()); RAISE EXCEPTION 'unknown review returned'; EXCEPTION WHEN no_data_found THEN NULL; END;
 SELECT id INTO country FROM countries WHERE iso2='IN';
 u:=pg_temp.person(NULL); UPDATE users SET account_type='customer' WHERE id=u;
 INSERT INTO parties(user_id,party_number,first_name,display_name,date_of_birth,nationality_id,residence_country_id,status,kyc_status,kyc_verified_at) VALUES(u,left(uuidv7()::text,30),'Test','Withdrawal','1990-01-01',country,country,'active','approved',now()) RETURNING id INTO p;
 INSERT INTO party_roles(party_id,role_code,status,approved_by,approved_at) VALUES(p,'investor','active',own,now());
 INSERT INTO party_bank_accounts(party_id,bank_name,bank_country_id,account_holder_name,account_number_encrypted,account_fingerprint,encryption_key_id,verification_status,verified_by,verified_at) VALUES(p,'Synthetic Bank',country,'Test',decode('00','hex'),repeat('a',64),'test','verified',own,now()) RETURNING id INTO b;
 SELECT id INTO w FROM ledger_accounts WHERE party_id=p AND kind='wallet';
 SELECT id INTO ext FROM ledger_accounts WHERE code='external:clearing';
 PERFORM ledger_post('synthetic_test_credit','test:'||uuidv7(),jsonb_build_array(jsonb_build_object('account_id',ext,'amount_cents','-1000000'),jsonb_build_object('account_id',w,'amount_cents','1000000')));
 UPDATE system_settings SET value='true'::jsonb WHERE key='finance.withdrawal_requests_enabled';
 wd:=(withdrawal_request(u,b,1000000,'test')->>'id')::uuid;
 BEGIN PERFORM withdrawal_decide(rev,wd,1,'finance_approve','Not treasury'); RAISE EXCEPTION 'reviewer approved money'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 x:=withdrawal_decide(worker,wd,1,'finance_approve','Custom finance');
 IF x->>'status'<>'review' THEN RAISE EXCEPTION 'custom finance approval %',x; END IF;
 BEGIN PERFORM withdrawal_decide(worker,wd,2,'owner_approve','Self'); RAISE EXCEPTION 'custom role acted as owner'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;

 -- A custom approver decides a real application, and cannot be stripped while it waits for them.
 ver:=(staff_role_save(own,rid,ver,'Smoke custom',ARRAY['application.review','application.approve'],true,'Reviewer')->>'version')::integer;
 x:=iam_register_customer('https://smoke245/','sub-245','smoke245@example.invalid','Test','Applicant'); u:=(x->>'userId')::uuid;
 aid:=(iam_create_draft_application(u,'identity_kyc')->>'id')::uuid;
 UPDATE applications SET status='submitted',current_revision=1 WHERE id=aid;
 INSERT INTO application_versions(application_id,revision,submitted_data_encrypted,encryption_key_id,submitted_by,content_hash) VALUES(aid,1,decode(repeat('ab',28),'hex'),'test',u,repeat('a',64)) RETURNING id INTO vid;
 INSERT INTO approval_subjects(subject_type,application_version_id) VALUES('identity_kyc',vid) RETURNING id INTO subid;
 SELECT s.workflow_id,s.id INTO wid,sid FROM approval_workflow_steps s JOIN approval_workflows f ON f.id=s.workflow_id WHERE f.subject_type='identity_kyc' ORDER BY f.revision DESC LIMIT 1;
 UPDATE approval_workflows SET status='published',published_at=now() WHERE id=wid AND status='draft';
 INSERT INTO approval_requests(subject_id,subject_type,workflow_id,requested_by,current_step_id) VALUES(subid,'identity_kyc',wid,u,sid) RETURNING id INTO req;
 IF NOT iam_reviewer_eligible(worker,req) THEN RAISE EXCEPTION 'custom reviewer not offered'; END IF;
 UPDATE approval_requests SET assigned_to=worker WHERE id=req;
 IF pg_temp.try(own,rid,ver,'Smoke custom',ARRAY['application.review'],true)<>'23514' THEN RAISE EXCEPTION 'pending review stranded'; END IF;
 IF pg_temp.try(own,rid,ver,'Smoke custom',ARRAY['bank.verify'],true)<>'23514' THEN RAISE EXCEPTION 'pending review stranded by new ticks'; END IF;
 IF NOT iam_reviewer_eligible(worker,req) THEN RAISE EXCEPTION 'refused save changed the ticks'; END IF;
 ver:=(staff_role_save(own,rid,ver,'Smoke renamed',ARRAY['application.review','application.approve','bank.verify'],true,'Widen and rename')->>'version')::integer;
 PERFORM kyc_decide_identity(worker,req,1,'return','Synthetic return',NULL,NULL,NULL);
 IF (SELECT status::text FROM approval_requests WHERE id=req)='pending' THEN RAISE EXCEPTION 'custom reviewer did not decide'; END IF;

 -- Identity and list.
 IF staff_self_identity(worker)->'roleNames'<>'["Smoke renamed"]'::jsonb OR staff_self_identity(rev)->'roleNames'<>'["reviewer"]'::jsonb THEN RAISE EXCEPTION 'role names %',staff_self_identity(worker); END IF;
 x:=(SELECT i FROM jsonb_array_elements(staff_role_list(own)->'items') i WHERE i->>'id'=rid::text);
 IF x->>'name'<>'Smoke renamed' OR (x->>'system')::boolean OR NOT (x->>'active')::boolean OR (x->>'version')::integer<>ver OR (x->>'holders')::integer<>1
  OR x->'permissions'<>'["application.approve","application.review","bank.verify"]'::jsonb THEN RAISE EXCEPTION 'listed role %',x; END IF;
 IF EXISTS(SELECT 1 FROM jsonb_array_elements(staff_role_list(own)->'items') i WHERE i->>'code'='customer') THEN RAISE EXCEPTION 'customer listed'; END IF;
 BEGIN PERFORM staff_role_list(rev); RAISE EXCEPTION 'reviewer listed roles'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;

 -- Refusals.
 IF pg_temp.try(rev,NULL,NULL,'Nope',ARRAY['bank.verify'],true)<>'42501' OR pg_temp.try(worker,rid,ver,'Nope',ARRAY['bank.verify'],true)<>'42501' THEN RAISE EXCEPTION 'non-owner saved'; END IF;
 IF pg_temp.try(own,(SELECT id FROM roles WHERE code='reviewer'),1,'Mine',ARRAY['bank.verify'],true)<>'42501'
  OR pg_temp.try(own,(SELECT id FROM roles WHERE code='customer'),1,'Mine',ARRAY['bank.verify'],true)<>'42501' THEN RAISE EXCEPTION 'built-in edited'; END IF;
 IF pg_temp.try(own,rid,ver-1,'Stale',ARRAY['bank.verify'],true)<>'40001' THEN RAISE EXCEPTION 'stale save'; END IF;
 IF pg_temp.try(own,NULL,NULL,'SMOKE RENAMED',ARRAY['bank.verify'],true)<>'23505' OR pg_temp.try(own,NULL,NULL,' Reviewer ',ARRAY['bank.verify'],true)<>'23505' THEN RAISE EXCEPTION 'name reused'; END IF;
 FOR c IN SELECT * FROM (VALUES
   ('Bad',ARRAY[]::text[],true,'r'),('Bad',ARRAY['staff.manage'],true,'r'),('Bad',ARRAY['settings.manage'],true,'r'),('Bad',ARRAY['audit.read'],true,'r'),
   ('Bad',ARRAY['bank.verify','bank.verify'],true,'r'),('Bad',ARRAY['bank.verify',NULL],true,'r'),('Bad',ARRAY['application.approve'],true,'r'),
   ('Bad',ARRAY['application.review','listing.approve'],true,'r'),('Bad',ARRAY['listing.review'],true,'r'),
   ('  ',ARRAY['bank.verify'],true,'r'),('Bad',ARRAY['bank.verify'],true,' '),('Bad',ARRAY['bank.verify'],false,'r')) AS t(name,ticks,active,reason)
 LOOP
  IF pg_temp.try(own,NULL,NULL,c.name,c.ticks,c.active,c.reason)<>'22023' THEN RAISE EXCEPTION 'accepted % % % %',c.name,c.ticks,c.active,c.reason; END IF;
 END LOOP;

 -- Granting, creating staff and deactivating.
 u:=pg_temp.person('operations');
 SELECT version INTO n FROM users WHERE id=u;
 x:=owner_staff_manage(own,u,n,'grant_role',role_code,'Grant custom');
 IF pg_temp.can(u)<>'assignee bank operations review:identity_kyc review:investor_registration review:kyc_renewal review:manager_registration shipment' THEN RAISE EXCEPTION 'combined roles %',pg_temp.can(u); END IF;
 IF pg_temp.try(own,rid,ver,'Smoke renamed',ARRAY['bank.verify'],false)<>'23514' THEN RAISE EXCEPTION 'deactivated a role in use'; END IF;
 PERFORM owner_staff_manage(own,u,(x->>'version')::integer,'revoke_role',role_code,'Revoke custom');
 x:=staff_create(own,'https://securetoken.google.com/synthetic-project','adw055-one','adw055.smoke','Synthetic Custom',role_code,'Create with custom role');
 IF staff_self_identity((x->>'id')::uuid)->'roles'<>jsonb_build_array(role_code) THEN RAISE EXCEPTION 'custom starting role'; END IF;
 UPDATE user_roles SET revoked_at=now() WHERE role_id=rid;
 ver:=(staff_role_save(own,rid,ver,'Smoke renamed',ARRAY['bank.verify'],false,'Deactivate')->>'version')::integer;
 UPDATE user_roles SET revoked_at=NULL WHERE role_id=rid AND user_id=worker;
 IF pg_temp.can(worker)<>'' THEN RAISE EXCEPTION 'inactive role still works: %',pg_temp.can(worker); END IF;
 SELECT version INTO n FROM users WHERE id=u;
 BEGIN PERFORM owner_staff_manage(own,u,n,'grant_role',role_code,'Inactive'); RAISE EXCEPTION 'granted inactive role'; EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 BEGIN PERFORM owner_staff_manage(own,u,n,'grant_role','owner','Owner'); RAISE EXCEPTION 'granted owner'; EXCEPTION WHEN invalid_parameter_value THEN NULL; END;

 IF (SELECT count(*) FROM audit_logs WHERE entity_type='role' AND entity_id=rid AND action='staff.role.create')<>1
  OR NOT EXISTS(SELECT 1 FROM audit_logs WHERE entity_type='role' AND entity_id=rid AND action='staff.role.update' AND actor_id=own AND details->'before'->'permissions'='["application.approve","application.review","bank.verify"]'::jsonb AND details->'after'->'permissions'='["bank.verify"]'::jsonb AND details->'after'->>'active'='false') THEN RAISE EXCEPTION 'role audit missing'; END IF;
 IF has_function_privilege('shehnat_api_onboarding','public.staff_role_save(uuid,uuid,integer,text,text[],boolean,text)','EXECUTE')
  OR has_function_privilege('shehnat_api_onboarding','public.staff_role_list(uuid)','EXECUTE')
  OR NOT has_function_privilege('shehnat_api_staff_review','public.staff_role_save(uuid,uuid,integer,text,text[],boolean,text)','EXECUTE')
  OR NOT has_function_privilege('shehnat_api_staff_review','public.staff_role_list(uuid)','EXECUTE') THEN RAISE EXCEPTION 'unexpected grants'; END IF;
 RAISE NOTICE 'SMOKE245 OK';
END $$;
ROLLBACK;
