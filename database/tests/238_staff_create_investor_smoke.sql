BEGIN;
SET LOCAL search_path=public,pg_catalog;
CREATE FUNCTION pg_temp.up(p_actor uuid,p_party uuid,p_type text) RETURNS uuid LANGUAGE sql AS $$
 SELECT (public.staff_kyc_upload_evidence(p_actor,p_party,p_type,p_type||'.pdf','application/pdf',100,encode(sha256(uuidv7()::text::bytea),'hex'),'smoke/'||uuidv7(),'test')->>'documentVersionId')::uuid $$;
DO $$
DECLARE own uuid; rev uuid; rev2 uuid; fin uuid; u uuid; p uuid; q uuid; x jsonb; country uuid; app uuid; docs uuid[]; req uuid; ver uuid; v integer; n integer; snap bytea:=decode(repeat('ab',40),'hex'); mail text:='staffmade_238@example.invalid'; good jsonb;
BEGIN
 SELECT id INTO country FROM countries WHERE iso2='IN';
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','t','staff','active') RETURNING id INTO own;
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','t','staff','active') RETURNING id INTO rev;
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','t','staff','active') RETURNING id INTO rev2;
 INSERT INTO users(email,password_hash,account_type,status) VALUES(uuidv7()||'@example.invalid','t','staff','active') RETURNING id INTO fin;
 INSERT INTO user_roles(user_id,role_id) SELECT own,id FROM roles WHERE code='owner' UNION ALL SELECT rev,id FROM roles WHERE code='reviewer' UNION ALL SELECT rev2,id FROM roles WHERE code='reviewer' UNION ALL SELECT fin,id FROM roles WHERE code='finance';

 -- Create: permission, input, duplicates.
 BEGIN PERFORM staff_create_investor(fin,mail,'A','A'); RAISE EXCEPTION 'finance created'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 BEGIN PERFORM staff_create_investor(rev,'no-at-sign','A','A'); RAISE EXCEPTION 'bad email'; EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 p:=(staff_create_investor(rev,'  StaffMade_238@Example.invalid ','Amina','Amina K')->>'partyId')::uuid;
 BEGIN PERFORM staff_create_investor(rev2,mail,'A','A'); RAISE EXCEPTION 'duplicate'; EXCEPTION WHEN unique_violation THEN NULL; END;
 SELECT user_id INTO u FROM parties WHERE id=p;
 IF NOT EXISTS(SELECT 1 FROM users WHERE id=u AND email=mail AND status='pending_verification' AND email_verified_at IS NULL AND oidc_issuer IS NULL) THEN RAISE EXCEPTION 'created with a login'; END IF;
 IF NOT EXISTS(SELECT 1 FROM audit_logs WHERE actor_id=rev AND action='investor.create' AND entity_id=p) THEN RAISE EXCEPTION 'creator not audited'; END IF;

 -- Details.
 good:=jsonb_build_object('firstName','Amina','lastName','Khan','dateOfBirth','1990-01-01','nationalityId',country,'residenceId',country,'occupation','Engineer','sourceOfFunds','Salary','mobile','+971500000000','address',jsonb_build_object('line1','1 Road','city','Dubai','line2',''));
 x:=staff_read_kyc_preparation(rev,p); v:=(x->>'version')::integer;
 IF x->>'state'<>'first_kyc' OR (x->>'signedIn')::boolean OR x->'details'->>'firstName'<>'Amina' THEN RAISE EXCEPTION 'preparation %',x; END IF;
 BEGIN PERFORM staff_save_kyc_details(rev,p,v,good||'{"dateOfBirth":"2020-01-01"}'); RAISE EXCEPTION 'minor accepted'; EXCEPTION WHEN check_violation THEN NULL; END;
 BEGIN PERFORM staff_save_kyc_details(rev,p,v,good||'{"mobile":"050"}'); RAISE EXCEPTION 'bad mobile'; EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 BEGIN PERFORM staff_save_kyc_details(rev,p,v,good-'residenceId'); RAISE EXCEPTION 'address without country'; EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 v:=(staff_save_kyc_details(rev,p,v,good)->>'version')::integer;
 BEGIN PERFORM staff_save_kyc_details(rev,p,v-1,good); RAISE EXCEPTION 'stale accepted'; EXCEPTION WHEN serialization_failure THEN NULL; END;
 PERFORM staff_save_kyc_details(rev,p,v,good);
 SELECT count(*) INTO n FROM party_addresses WHERE party_id=p AND is_active; IF n<>1 THEN RAISE EXCEPTION 'addresses %',n; END IF;

 -- Upload by a second reviewer.
 BEGIN PERFORM pg_temp.up(fin,p,'photo_id'); RAISE EXCEPTION 'finance uploaded'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 BEGIN PERFORM pg_temp.up(rev2,p,'bank_proof'); RAISE EXCEPTION 'wrong type'; EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 docs:=ARRAY[pg_temp.up(rev2,p,'photo_id'),pg_temp.up(rev2,p,'proof_of_address')];
 IF EXISTS(SELECT 1 FROM applications WHERE party_id=p) THEN RAISE EXCEPTION 'staff submitted'; END IF;

 -- No staff member can submit for the investor.
 BEGIN PERFORM iam_create_draft_application(rev,'identity_kyc'); RAISE EXCEPTION 'staff draft'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;

 -- First sign-in links the same party; a second identity cannot take it.
 x:=iam_register_customer('https://smoke/','sub-238',upper(mail),'Mina','Mina K');
 IF (x->>'partyId')::uuid<>p OR (x->>'userId')::uuid<>u THEN RAISE EXCEPTION 'not linked %',x; END IF;
 IF NOT EXISTS(SELECT 1 FROM users JOIN parties ON parties.user_id=users.id WHERE users.id=u AND users.status='active' AND email_verified_at IS NOT NULL AND first_name='Amina' AND display_name='Mina K') THEN RAISE EXCEPTION 'link state'; END IF;
 BEGIN PERFORM iam_register_customer('https://smoke/','other-238',mail,'X','X'); RAISE EXCEPTION 'taken over'; EXCEPTION WHEN unique_violation THEN NULL; END;
 -- An unrelated email still registers as before.
 IF (iam_register_customer('https://smoke/','self-238','self_238@example.invalid','S','S')->>'partyId')::uuid=p THEN RAISE EXCEPTION 'wrong party'; END IF;

 -- The investor sees the prepared data and submits it.
 x:=kyc_read_own_profile(u); IF x->>'lastName'<>'Khan' OR x->'mobile'->>'value'<>'+971500000000' OR x->'address'->>'city'<>'Dubai' THEN RAISE EXCEPTION 'prefill %',x; END IF;
 IF jsonb_array_length(kyc_recover_own_evidence(u)->'items')<>2 THEN RAISE EXCEPTION 'evidence not offered'; END IF;
 app:=(iam_create_draft_application(u,'identity_kyc')->>'id')::uuid;
 UPDATE approval_workflows SET status='published',published_at=now() WHERE code='identity_kyc' AND status='draft' AND NOT EXISTS(SELECT 1 FROM approval_workflows WHERE code='identity_kyc' AND status='published');
 req:=(kyc_submit_identity(u,app,1,'1990-01-01',country,country,'Engineer','Salary',docs,true,snap,'test',encode(sha256(snap),'hex'))->>'approvalRequestId')::uuid;
 IF staff_read_kyc_preparation(rev,p)->>'state'<>'under_review' THEN RAISE EXCEPTION 'still open'; END IF;
 BEGIN PERFORM pg_temp.up(rev,p,'photo_id'); RAISE EXCEPTION 'upload during review'; EXCEPTION WHEN check_violation THEN NULL; END;
 BEGIN PERFORM staff_save_kyc_details(rev,p,1,good); RAISE EXCEPTION 'details during review'; EXCEPTION WHEN check_violation THEN NULL; END;

 -- Neither the one who typed nor the one who uploaded can review; the owner can.
 IF iam_reviewer_eligible(rev,req) OR iam_reviewer_eligible(rev2,req) OR NOT iam_reviewer_eligible(own,req) THEN RAISE EXCEPTION 'eligibility'; END IF;
 SELECT id INTO ver FROM application_versions WHERE application_id=app;
 BEGIN INSERT INTO compliance_checks(party_id,application_version_id,check_type,status,result,reviewed_by) VALUES(p,ver,'identity','completed','pass',rev2); RAISE EXCEPTION 'preparer checked'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 INSERT INTO investor_kyc_preparers(party_id,actor_id) VALUES(p,own);
 BEGIN PERFORM kyc_decide_identity(own,req,1,'return','x',NULL,NULL,NULL); RAISE EXCEPTION 'owner decided own preparation'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 DELETE FROM investor_kyc_preparers WHERE actor_id=own;
 PERFORM kyc_decide_identity(own,req,1,'return','x',NULL,NULL,NULL);
 IF staff_read_kyc_preparation(rev,p)->>'state'<>'first_kyc' OR staff_read_kyc_preparation(rev,p)->'details'<>'null'::jsonb THEN RAISE EXCEPTION 'returned state'; END IF;

 -- Renewal: only files uploaded by staff after the approval are offered.
 UPDATE parties SET kyc_status='approved',kyc_verified_at=clock_timestamp()-interval '1 day' WHERE id=p;
 IF staff_read_kyc_preparation(rev,p)->>'state'<>'renewals_off' THEN RAISE EXCEPTION 'renewals should be off'; END IF;
 BEGIN PERFORM pg_temp.up(rev,p,'photo_id'); RAISE EXCEPTION 'upload while off'; EXCEPTION WHEN check_violation THEN NULL; END;
 UPDATE approval_workflows SET status='published',published_at=now() WHERE code='kyc_renewal' AND revision=1;
 q:=pg_temp.up(rev,p,'photo_id');
 x:=kyc_read_own_renewal(u)->'preparedDocuments';
 IF jsonb_array_length(x)<>2 OR NOT x @> jsonb_build_array(jsonb_build_object('documentVersionId',q,'documentType','photo_id')) THEN RAISE EXCEPTION 'prepared %',x; END IF;
 UPDATE parties SET kyc_verified_at=clock_timestamp()+interval '1 second' WHERE id=p;
 IF jsonb_array_length(kyc_read_own_renewal(u)->'preparedDocuments')<>0 THEN RAISE EXCEPTION 'old files offered'; END IF;
 RAISE NOTICE 'SMOKE238 OK';
END $$;
ROLLBACK;
