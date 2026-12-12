BEGIN;
SET LOCAL search_path=public,pg_catalog;
DO $$
DECLARE own uuid; reviewer uuid; uid uuid; aid uuid; vid uuid; subid uuid; wid uuid; sid uuid; req uuid; x jsonb; y jsonb; i integer; stamp timestamptz:=now(); k text;
BEGIN
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','test','staff','active') RETURNING id INTO own;
 INSERT INTO user_roles(user_id,role_id) SELECT own,id FROM roles WHERE code='owner';
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','test','staff','active') RETURNING id INTO reviewer;
 INSERT INTO user_roles(user_id,role_id) SELECT reviewer,id FROM roles WHERE code='reviewer';
 SELECT id INTO STRICT wid FROM approval_workflows WHERE code='identity_kyc' AND revision=1;
 UPDATE approval_workflows SET status='published',published_at=now() WHERE id=wid AND status='draft';
 SELECT id INTO STRICT sid FROM approval_workflow_steps WHERE workflow_id=wid AND sequence_no=1;
 FOR i IN 1..101 LOOP
  k:=uuidv7()::text;
  x:=iam_register_customer('https://queue.invalid',k,k||'@example.invalid','Test','Queue applicant');
  uid:=(x->>'userId')::uuid;
  x:=iam_create_draft_application(uid,'identity_kyc'); aid:=(x->>'id')::uuid;
  UPDATE applications SET status='submitted',current_revision=1 WHERE id=aid;
  INSERT INTO application_versions(application_id,revision,submitted_data_encrypted,encryption_key_id,submitted_by,content_hash) VALUES(aid,1,decode(repeat('ab',28),'hex'),'test',uid,repeat('a',64)) RETURNING id INTO vid;
  INSERT INTO approval_subjects(subject_type,application_version_id) VALUES('identity_kyc',vid) RETURNING id INTO subid;
  INSERT INTO approval_requests(subject_id,subject_type,workflow_id,requested_by,current_step_id,requested_at) VALUES(subid,'identity_kyc',wid,uid,sid,stamp) RETURNING id INTO req;
 END LOOP;
 x:=staff_approval_queue_page(own,'identity_kyc','unassigned',NULL,NULL,100);
 IF jsonb_array_length(x->'items')<>100 OR x->>'hasMore'<>'true' THEN RAISE EXCEPTION 'first page mismatch'; END IF;
 y:=staff_approval_queue_page(own,'identity_kyc','unassigned',(x->'nextCursor'->>'requestedAt')::timestamptz,(x->'nextCursor'->>'id')::uuid,100);
 IF jsonb_array_length(y->'items')<>1 OR y->>'hasMore'<>'false' THEN RAISE EXCEPTION 'last page mismatch'; END IF;
 IF (SELECT count(DISTINCT e->>'id') FROM jsonb_array_elements((x->'items')||(y->'items')) e)<>101 THEN RAISE EXCEPTION 'pagination overlap or omission'; END IF;
 IF EXISTS(SELECT 1 FROM jsonb_array_elements((x->'items')||(y->'items')) e WHERE e->>'applicant_name' IS DISTINCT FROM 'Queue applicant' OR e->>'step_name' IS NULL OR e->>'requested_at' IS NULL) THEN RAISE EXCEPTION 'queue projection mismatch'; END IF;
 x:=staff_approval_queue_page(own,'identity_kyc','mine',NULL,NULL,100);
 IF jsonb_array_length(x->'items')<>0 THEN RAISE EXCEPTION 'assignment filter mismatch'; END IF;
 BEGIN PERFORM staff_approval_queue_page(uid,NULL,'all',NULL,NULL,100); RAISE EXCEPTION 'customer queue access'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 BEGIN PERFORM staff_approval_queue_page(own,NULL,'all',stamp,NULL,100); RAISE EXCEPTION 'incomplete cursor accepted'; EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 BEGIN PERFORM staff_approval_queue_page(own,NULL,'all',NULL,NULL,101); RAISE EXCEPTION 'unbounded page'; EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 PERFORM approval_assign_request(own,req,1,'assign',reviewer,'Synthetic assignment');
 x:=staff_notification_inbox(reviewer,NULL,true);
 IF NOT EXISTS(SELECT 1 FROM jsonb_array_elements(x->'items') e WHERE e->>'kind'='approval_assigned') THEN RAISE EXCEPTION 'assignment notice missing'; END IF;
 IF EXISTS(SELECT 1 FROM public.notifications WHERE recipient_user_id=own AND template_code='staff.approval.assigned') THEN RAISE EXCEPTION 'assignment notice leaked to actor'; END IF;
 BEGIN
 PERFORM approval_assign_request(own,req,2,'assign',own,'Rollback test');
 RAISE EXCEPTION 'synthetic rollback' USING ERRCODE='P0003';
 EXCEPTION WHEN SQLSTATE 'P0003' THEN NULL; END;
 IF EXISTS(SELECT 1 FROM public.notifications WHERE recipient_user_id=own AND template_code='staff.approval.assigned') THEN RAISE EXCEPTION 'rolled back assignment notice persisted'; END IF;
 IF has_function_privilege('shehnat_api_onboarding','public.staff_approval_queue_page(uuid,text,text,timestamptz,uuid,integer)','EXECUTE') THEN RAISE EXCEPTION 'customer adapter grant'; END IF;
END $$;
ROLLBACK;
