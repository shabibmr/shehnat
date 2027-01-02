BEGIN;
SET LOCAL search_path=public,pg_catalog;
-- Leaves only the renewal block in front of a synthetic contribution row.
ALTER TABLE contributions DISABLE TRIGGER gate_contributions;
ALTER TABLE contributions DISABLE TRIGGER a_guard_cancellation_contribution;
CREATE FUNCTION pg_temp.invest(p_party uuid,p_source text) RETURNS text LANGUAGE plpgsql AS $$
BEGIN
 INSERT INTO public.contributions(listing_id,listing_version_id,source,party_id,source_account_id,amount_cents,ledger_transaction_id,created_by) VALUES(uuidv7(),uuidv7(),p_source,p_party,uuidv7(),100,uuidv7(),uuidv7());
 RETURN 'inserted';
EXCEPTION WHEN check_violation THEN RETURN SQLERRM; WHEN OTHERS THEN RETURN 'allowed past the ID check';
END $$;
CREATE FUNCTION pg_temp.docs(p_party uuid,p_user uuid) RETURNS uuid[] LANGUAGE plpgsql AS $$
DECLARE t text; d uuid; v uuid; r uuid[]:='{}';
BEGIN
 FOREACH t IN ARRAY ARRAY['photo_id','proof_of_address'] LOOP
  SELECT (public.kyc_upload_evidence(p_user,t,t||'.pdf','application/pdf',100,encode(sha256(uuidv7()::text::bytea),'hex'),'smoke/'||uuidv7(),'test')->>'documentVersionId')::uuid INTO v;
  r:=r||v;
 END LOOP;
 RETURN r;
END $$;
DO $$
DECLARE rev uuid; cust uuid; p uuid; country uuid; app uuid; ver uuid; req uuid; x jsonb; n integer; snap bytea:=decode(repeat('ab',40),'hex'); h text; t text; msg text; new_date date:=current_date+1000;
BEGIN
 h:=encode(sha256(snap),'hex');
 SELECT id INTO country FROM countries WHERE iso2='IN';
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','test','staff','active') RETURNING id INTO rev;
 INSERT INTO user_roles(user_id,role_id) SELECT rev,id FROM roles WHERE code='reviewer';
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','test','customer','active') RETURNING id INTO cust;
 INSERT INTO user_roles(user_id,role_id) SELECT cust,id FROM roles WHERE code='customer';
 INSERT INTO parties(user_id,party_number,first_name,display_name,date_of_birth,nationality_id,residence_country_id,status,kyc_status,kyc_verified_at)
 VALUES(cust,'SMOKE-237','Legal','Renewal','1990-01-01',country,country,'active','approved',now()) RETURNING id INTO p;
 INSERT INTO party_roles(party_id,role_code,status,approved_by,approved_at) VALUES(p,'investor','active',rev,now());
 INSERT INTO applications(application_number,party_id,application_type,status,current_revision,submitted_at,approved_at) VALUES('SMOKE-237',p,'identity_kyc','approved',1,now()-interval '1 day',now()-interval '1 day') RETURNING id INTO app;
 INSERT INTO application_versions(application_id,revision,submitted_data_encrypted,encryption_key_id,content_hash,submitted_by) VALUES(app,1,snap,'test',h,cust) RETURNING id INTO ver;
 INSERT INTO identity_document_expiries(application_version_id,expiry_date) VALUES(ver,current_date-1);

 -- Before activation nobody is blocked, reminded or able to submit.
 IF pg_temp.invest(p,'investor')='id_expired' OR public.kyc_send_renewal_reminders()<>0 OR (public.kyc_read_own_renewal(cust)->>'canSubmit')::boolean THEN RAISE EXCEPTION 'active before publication'; END IF;
 BEGIN PERFORM public.kyc_submit_renewal(cust,pg_temp.docs(p,cust),new_date,snap,'test',h); RAISE EXCEPTION 'submitted without workflow'; EXCEPTION WHEN raise_exception THEN IF SQLERRM<>'kyc_workflow_unavailable' THEN RAISE; END IF; END;
 UPDATE approval_workflows SET status='published',published_at=now() WHERE code='kyc_renewal' AND revision=1;

 -- Rule 2: blocked after expiry. A Deal Broker deposit is not an investment.
 IF pg_temp.invest(p,'investor')<>'id_expired' THEN RAISE EXCEPTION 'expired investor not blocked: %',pg_temp.invest(p,'investor'); END IF;
 IF pg_temp.invest(p,'manager')='id_expired' THEN RAISE EXCEPTION 'deposit blocked'; END IF;
 x:=public.kyc_read_own_renewal(cust);
 IF NOT (x->>'canSubmit')::boolean OR x->>'idExpiryDate'<>(current_date-1)::text OR x->>'status' IS NOT NULL THEN RAISE EXCEPTION 'own renewal %',x; END IF;

 -- Refused dates.
 FOREACH msg IN ARRAY ARRAY['id_expired','required_evidence_missing'] LOOP
  BEGIN
   PERFORM public.kyc_submit_renewal(cust,CASE WHEN msg='id_expired' THEN pg_temp.docs(p,cust) ELSE ARRAY[uuidv7(),uuidv7()] END,CASE WHEN msg='id_expired' THEN current_date-1 ELSE new_date END,snap,'test',h);
   RAISE EXCEPTION 'accepted %',msg;
  EXCEPTION WHEN check_violation THEN IF SQLERRM<>msg THEN RAISE; END IF; END;
 END LOOP;

 -- Round 1 is rejected, round 2 approved.
 FOREACH t IN ARRAY ARRAY['reject','approve'] LOOP
  req:=(public.kyc_submit_renewal(cust,pg_temp.docs(p,cust),new_date,snap,'test',h)->>'approvalRequestId')::uuid;
  IF (public.kyc_read_own_renewal(cust)->>'canSubmit')::boolean THEN RAISE EXCEPTION 'second open renewal offered'; END IF;
  BEGIN PERFORM public.kyc_submit_renewal(cust,pg_temp.docs(p,cust),new_date,snap,'test',h); RAISE EXCEPTION 'second open renewal'; EXCEPTION WHEN serialization_failure THEN NULL; END;
  IF pg_temp.invest(p,'investor')<>'id_expired' THEN RAISE EXCEPTION 'unblocked before approval'; END IF;
  INSERT INTO approval_actions(request_id,workflow_id,step_id,actor_id,action,assignee_id) SELECT id,workflow_id,current_step_id,rev,'assign',rev FROM approval_requests WHERE id=req;
  IF jsonb_array_length(public.staff_application_review(rev,req,'identity_kyc','detail')->'documents')<>2 THEN RAISE EXCEPTION 'review documents'; END IF;
  PERFORM public.staff_approval_history(rev,req,NULL);
  PERFORM public.staff_comment_application_id(rev,req);
  SELECT version INTO n FROM approval_requests WHERE id=req;
  IF t='reject' THEN
   x:=public.kyc_decide_identity(rev,req,n,'reject','Photo is unreadable',NULL,NULL,NULL);
   -- Rules 3 to 5: approval, role and withdrawal eligibility stay; resubmission is open.
   IF NOT EXISTS(SELECT 1 FROM parties WHERE id=p AND kyc_status='approved') OR NOT EXISTS(SELECT 1 FROM party_roles WHERE party_id=p AND role_code='investor' AND status='active') THEN RAISE EXCEPTION 'rejection changed the approval'; END IF;
   x:=public.kyc_read_own_renewal(cust);
   IF x->>'status'<>'rejected' OR x->>'decisionReason'<>'Photo is unreadable' OR NOT (x->>'canSubmit')::boolean THEN RAISE EXCEPTION 'resubmission %',x; END IF;
  ELSE
   BEGIN PERFORM public.kyc_decide_identity(rev,req,n,'approve',NULL,'1990-01-01',country,country); RAISE EXCEPTION 'approved without checks'; EXCEPTION WHEN check_violation THEN IF SQLERRM<>'compliance_checks_required' THEN RAISE; END IF; END;
   PERFORM public.kyc_record_check(rev,req,n,'identity','pass','ok',NULL);
   PERFORM public.kyc_record_check(rev,req,n+1,'address','pass','ok',NULL);
   PERFORM public.kyc_record_check(rev,req,n+2,'sanctions','pass',NULL,'REF-1');
   x:=public.kyc_decide_identity(rev,req,n+3,'approve',NULL,'1990-01-01',country,country);
   IF x->>'status'<>'approved' OR (x->>'investorActivated')::boolean THEN RAISE EXCEPTION 'approval %',x; END IF;
  END IF;
 END LOOP;
 IF public.party_identity_expiry(p)<>new_date OR pg_temp.invest(p,'investor')='id_expired' THEN RAISE EXCEPTION 'still blocked after renewal'; END IF;
 SELECT count(*) INTO n FROM applications WHERE party_id=p AND application_type='kyc_renewal';
 IF n<>1 THEN RAISE EXCEPTION 'resubmission opened % applications',n; END IF;
 IF EXISTS(SELECT 1 FROM outbox_events WHERE aggregate_type='application' AND aggregate_id IN (SELECT id FROM applications WHERE party_id=p)) THEN RAISE EXCEPTION 'renewal entered the registration queue'; END IF;
 BEGIN PERFORM public.kyc_submit_renewal(cust,pg_temp.docs(p,cust),new_date,snap,'test',h); RAISE EXCEPTION 'same date accepted'; EXCEPTION WHEN check_violation THEN IF SQLERRM<>'id_expiry_not_later' THEN RAISE; END IF; END;

 -- Rule 1: one reminder per window, valid through the expiry date itself.
 FOREACH n IN ARRAY ARRAY[31,30,8,7,0] LOOP
  INSERT INTO applications(application_number,party_id,application_type,status,current_revision,submitted_at,approved_at) VALUES('SMOKE-237-'||n,p,'identity_kyc','approved',1,now(),clock_timestamp()+interval '1 hour'-make_interval(mins=>n)) RETURNING id INTO app;
  INSERT INTO application_versions(application_id,revision,submitted_data_encrypted,encryption_key_id,content_hash,submitted_by) VALUES(app,1,snap,'test',h,cust) RETURNING id INTO ver;
  INSERT INTO identity_document_expiries(application_version_id,expiry_date) VALUES(ver,current_date+n);
  PERFORM public.kyc_send_renewal_reminders(); PERFORM public.kyc_send_renewal_reminders();
  IF (SELECT count(*) FROM notifications WHERE recipient_user_id=cust AND template_code='kyc.renewal_due' AND dedupe_key LIKE '%:'||(current_date+n)||':'||CASE WHEN n<=7 THEN '7' ELSE '30' END)<>(CASE WHEN n=31 THEN 0 ELSE 1 END) THEN RAISE EXCEPTION 'reminder at % days',n; END IF;
 END LOOP;
 IF pg_temp.invest(p,'investor')='id_expired' THEN RAISE EXCEPTION 'blocked on the expiry date'; END IF;
 IF public.investor_inbox(cust,NULL,false)->'items'->0->>'notice'<>'kyc.renewal_due' THEN RAISE EXCEPTION 'inbox label'; END IF;
 IF has_function_privilege('shehnat_api_onboarding','public.kyc_send_renewal_reminders()','EXECUTE') OR has_function_privilege('shehnat_api_staff_review','public.kyc_submit_renewal(uuid,uuid[],date,bytea,text,text)','EXECUTE') THEN RAISE EXCEPTION 'grants'; END IF;
END $$;
ROLLBACK;
