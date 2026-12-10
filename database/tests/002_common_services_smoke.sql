-- Disposable PostgreSQL 18 only. Requires seeds 001 and 002. All fixtures roll back.
BEGIN;
DO $$
DECLARE customer uuid; reviewer uuid; p uuid; a uuid; av uuid; w uuid; st uuid; sub uuid; req uuid; denied boolean; n int;
BEGIN
 SELECT count(*) INTO n FROM information_schema.tables WHERE table_schema='public' AND table_name IN ('approval_workflows','approval_workflow_steps','approval_subjects','approval_requests','approval_actions','documents','document_versions','document_links','document_access_logs','audit_logs','notifications','comments','legal_documents','user_consents','idempotency_keys','outbox_events');
 IF n<>16 THEN RAISE EXCEPTION 'expected 16 common tables'; END IF;
 INSERT INTO users(email,password_hash,account_type,status) VALUES ('customer-'||uuidv7()||'@example.invalid','test','customer','active') RETURNING id INTO customer;
 INSERT INTO users(email,password_hash,account_type,status) VALUES ('reviewer-'||uuidv7()||'@example.invalid','test','staff','active') RETURNING id INTO reviewer;
 INSERT INTO user_roles(user_id,role_id) SELECT reviewer,id FROM roles WHERE code='reviewer';
 INSERT INTO parties(user_id,party_number,first_name,display_name,status,kyc_status) VALUES(customer,left(uuidv7()::text,30),'Test','Test','active','pending') RETURNING id INTO p;
 INSERT INTO applications(application_number,party_id,application_type,status,current_revision) VALUES(left(uuidv7()::text,30),p,'identity_kyc','submitted',1) RETURNING id INTO a;
 INSERT INTO application_versions(application_id,revision,submitted_data_encrypted,encryption_key_id,submitted_by,content_hash) VALUES(a,1,decode('ab','hex'),'test',customer,repeat('a',64)) RETURNING id INTO av;
 SELECT id INTO w FROM approval_workflows WHERE code='identity_kyc' AND revision=1;
 SELECT id INTO st FROM approval_workflow_steps WHERE workflow_id=w AND sequence_no=1;
 UPDATE approval_workflows SET status='published',published_at=now() WHERE id=w;
 INSERT INTO approval_subjects(subject_type,application_version_id) VALUES('identity_kyc',av) RETURNING id INTO sub;
 INSERT INTO approval_requests(subject_id,subject_type,workflow_id,requested_by,current_step_id) VALUES(sub,'identity_kyc',w,customer,st) RETURNING id INTO req;
 denied:=false;
 BEGIN
 INSERT INTO approval_actions(request_id,workflow_id,step_id,actor_id,action) VALUES(req,w,st,customer,'approve');
 EXCEPTION WHEN raise_exception THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'customer self approval accepted'; END IF;
 INSERT INTO approval_actions(request_id,workflow_id,step_id,actor_id,action) VALUES(req,w,st,reviewer,'approve');
 IF (SELECT status FROM approval_requests WHERE id=req)<>'approved' THEN RAISE EXCEPTION 'approval not recorded'; END IF;
 IF (SELECT status FROM applications WHERE id=a)<>'submitted' THEN RAISE EXCEPTION 'engine must not activate domain automatically'; END IF;
 IF NOT EXISTS(SELECT 1 FROM audit_logs WHERE entity_id=req AND action='approval.approve') THEN RAISE EXCEPTION 'audit missing'; END IF;
 denied:=false;
 BEGIN UPDATE approval_workflow_steps SET name='changed' WHERE id=st; EXCEPTION WHEN raise_exception THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'published step mutable'; END IF;
 denied:=false;
 BEGIN DELETE FROM audit_logs WHERE entity_id=req; EXCEPTION WHEN raise_exception THEN denied:=true; END;
 IF NOT denied THEN RAISE EXCEPTION 'audit mutable'; END IF;
END $$;
ROLLBACK;
