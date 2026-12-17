BEGIN;
SET LOCAL search_path=public,pg_catalog;
DO $$
DECLARE x jsonb; uid uuid; pid uuid; aid uuid; vid uuid; subid uuid; req uuid; wid uuid; sid uuid; own uuid; reviewer uuid; denied boolean; first_page jsonb; second_page jsonb; final_page jsonb; k text:=uuidv7()::text;
BEGIN
 x:=iam_register_customer('https://test.invalid/',k,k||'@example.invalid','Test','Investor');
 uid:=(x->>'userId')::uuid;pid:=(x->>'partyId')::uuid;
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()::text||'@example.invalid','!test','staff','active') RETURNING id INTO own;
 INSERT INTO user_roles(user_id,role_id) SELECT own,id FROM roles WHERE code='owner';
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()::text||'@example.invalid','!test','staff','active') RETURNING id INTO reviewer;
 INSERT INTO user_roles(user_id,role_id) SELECT reviewer,id FROM roles WHERE code='reviewer';
 x:=iam_create_draft_application(uid,'identity_kyc');aid:=(x->>'id')::uuid;
 UPDATE applications SET status='submitted',current_revision=1 WHERE id=aid;
 INSERT INTO application_versions(application_id,revision,submitted_data_encrypted,encryption_key_id,submitted_by,content_hash) VALUES(aid,1,decode(repeat('ab',28),'hex'),'test',uid,repeat('a',64)) RETURNING id INTO vid;
 SELECT id INTO wid FROM approval_workflows WHERE code='identity_kyc' AND revision=1;
 UPDATE approval_workflows SET status='published',published_at=now() WHERE id=wid AND status='draft';
 SELECT id INTO sid FROM approval_workflow_steps WHERE workflow_id=wid AND sequence_no=1;
 INSERT INTO approval_subjects(subject_type,application_version_id) VALUES('identity_kyc',vid) RETURNING id INTO subid;
 INSERT INTO approval_requests(subject_id,subject_type,workflow_id,requested_by,current_step_id) VALUES(subid,'identity_kyc',wid,uid,sid) RETURNING id INTO req;
 -- All rows share a timestamp to exercise the UUID tie-breaker across pages.
 INSERT INTO approval_actions(request_id,workflow_id,step_id,actor_id,action,assignee_id,created_at)
 SELECT req,wid,sid,own,'assign',own,'2024-01-01 00:00:00+00' FROM generate_series(1,205);
 first_page:=staff_approval_history(own,req,NULL);
 IF jsonb_array_length(first_page->'items')<>100 OR first_page->>'hasMore'<>'true'
    OR (first_page->>'nextCursor') IS DISTINCT FROM (first_page->'items'->99->>'id') THEN
  RAISE EXCEPTION 'invalid first history page';
 END IF;
 -- An action arriving after page one must not shift the older pages.
 INSERT INTO approval_actions(request_id,workflow_id,step_id,actor_id,action,assignee_id,created_at)
 VALUES(req,wid,sid,own,'assign',own,'2025-01-01 00:00:00+00');
 second_page:=staff_approval_history(own,req,(first_page->>'nextCursor')::uuid);
 final_page:=staff_approval_history(own,req,(second_page->>'nextCursor')::uuid);
 IF jsonb_array_length(second_page->'items')<>100 OR second_page->>'hasMore'<>'true'
    OR jsonb_array_length(final_page->'items')<>5 OR final_page->>'hasMore'<>'false' OR final_page->>'nextCursor' IS NOT NULL
    OR (SELECT count(DISTINCT item->>'id') FROM jsonb_array_elements((first_page->'items')||(second_page->'items')||(final_page->'items')) item)<>205 THEN
  RAISE EXCEPTION 'history omitted or duplicated actions across pages';
 END IF;
 BEGIN
  PERFORM staff_approval_history(own,req,uuidv7());
  RAISE EXCEPTION 'unknown history cursor accepted';
 EXCEPTION WHEN invalid_parameter_value THEN NULL;
 END;
 BEGIN
  PERFORM staff_approval_history(reviewer,req,(first_page->>'nextCursor')::uuid);
  RAISE EXCEPTION 'unassigned reviewer read subsequent page';
 EXCEPTION WHEN insufficient_privilege THEN NULL;
 END;
 IF has_function_privilege('shehnat_api_onboarding','public.staff_approval_history(uuid,uuid,uuid)','EXECUTE') THEN
  RAISE EXCEPTION 'customer capability can read paged history';
 END IF;
 PERFORM kyc_decide_identity(own,req,(SELECT version FROM approval_requests WHERE id=req),'reject','Final reason',NULL,NULL,NULL);
 IF NOT EXISTS(SELECT 1 FROM applications WHERE id=aid AND status='rejected') THEN RAISE EXCEPTION 'reject state'; END IF;
 denied:=false;BEGIN PERFORM iam_create_draft_application(uid,'identity_kyc');EXCEPTION WHEN unique_violation THEN denied:=true;END;
 IF NOT denied THEN RAISE EXCEPTION 'new draft bypass'; END IF;
 denied:=false;BEGIN PERFORM registration_reopen(reviewer,aid,2,'not owner');EXCEPTION WHEN insufficient_privilege THEN denied:=true;END;
 IF NOT denied THEN RAISE EXCEPTION 'reviewer reopened'; END IF;
 x:=registration_reopen(own,aid,2,'approved reconsideration');
 IF x->>'status'<>'returned' OR x->>'version'<>'3' OR NOT EXISTS(SELECT 1 FROM audit_logs WHERE entity_id=aid AND action='registration.reopen' AND details->>'reason'='approved reconsideration') THEN RAISE EXCEPTION 'reopen failed'; END IF;
 x:=staff_approval_history(own,req);
 IF x->>'status'<>'rejected' OR x->'items'->0->>'action'<>'reject' THEN RAISE EXCEPTION 'history lost'; END IF;
 denied:=false;BEGIN PERFORM staff_approval_history(uid,req);EXCEPTION WHEN insufficient_privilege THEN denied:=true;END;
 IF NOT denied THEN RAISE EXCEPTION 'customer history exposed'; END IF;
 IF has_function_privilege('shehnat_api_onboarding','public.registration_reopen(uuid,uuid,integer,text)','EXECUTE') THEN RAISE EXCEPTION 'customer capability can reopen'; END IF;
END $$;
ROLLBACK;
