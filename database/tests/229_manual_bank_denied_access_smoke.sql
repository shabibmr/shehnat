\set ON_ERROR_STOP on
-- Issue #136 gap 8b (#196): a refused proof download of a known version is logged as 'denied'.
BEGIN;
SET LOCAL search_path=public,pg_catalog;
DO $$
DECLARE u_party uuid; party uuid; maker uuid; checker uuid; owner uuid; reviewer uuid; inactive uuid; country uuid; bank uuid;
 top uuid; proof uuid; doc uuid; bankproof uuid; w uuid; payout_proof uuid; n integer;
BEGIN
 SELECT c.id INTO country FROM countries c WHERE c.iso2='IN';
 INSERT INTO users(email,password_hash,account_type,status) VALUES('da-party@example.invalid','synthetic','customer','active') RETURNING users.id INTO u_party;
 INSERT INTO users(email,password_hash,account_type,status) VALUES('da-maker@example.invalid','synthetic','staff','active') RETURNING users.id INTO maker;
 INSERT INTO users(email,password_hash,account_type,status) VALUES('da-checker@example.invalid','synthetic','staff','active') RETURNING users.id INTO checker;
 INSERT INTO users(email,password_hash,account_type,status) VALUES('da-owner@example.invalid','synthetic','staff','active') RETURNING users.id INTO owner;
 INSERT INTO users(email,password_hash,account_type,status) VALUES('da-reviewer@example.invalid','synthetic','staff','active') RETURNING users.id INTO reviewer;
 INSERT INTO users(email,password_hash,account_type,status) VALUES('da-inactive@example.invalid','synthetic','staff','suspended') RETURNING users.id INTO inactive;
 INSERT INTO user_roles(user_id,role_id) SELECT maker,ro.id FROM roles ro WHERE ro.code='finance';
 INSERT INTO user_roles(user_id,role_id) SELECT checker,ro.id FROM roles ro WHERE ro.code='finance';
 INSERT INTO user_roles(user_id,role_id) SELECT owner,ro.id FROM roles ro WHERE ro.code='owner';
 INSERT INTO user_roles(user_id,role_id) SELECT reviewer,ro.id FROM roles ro WHERE ro.code='reviewer';
 INSERT INTO parties(user_id,party_number,display_name,first_name,last_name,status,kyc_status,date_of_birth,nationality_id,residence_country_id,kyc_verified_at)
 VALUES(u_party,'DA-1','Denied Access Party','Denied','Access','active','approved','1990-01-01',country,country,now()) RETURNING parties.id INTO party;
 INSERT INTO party_roles(party_id,role_code,status,approved_by,approved_at) VALUES(party,'investor','active',owner,now());
 PERFORM operator_receiving_account(owner,'DA-ACCOUNT',true,'synthetic');
 UPDATE system_settings SET value='true' WHERE key IN ('finance.manual_bank_enabled','finance.withdrawal_requests_enabled');

 proof:=(manual_topup_upload_proof(maker,party,'a.pdf','application/pdf',10,repeat('a',64),'da-p1','k')->>'documentVersionId')::uuid;
 top:=(manual_topup_record(maker,party,500,'DA-ACCOUNT','DA-REF','Denied Access Party',current_date,proof,'da-1',NULL)->>'id')::uuid;
 PERFORM manual_topup_decide(checker,top,1,'approve',NULL,NULL,true);
 INSERT INTO documents(owner_party_id,document_type,created_by) VALUES(party,'bank_proof',u_party) RETURNING id INTO doc;
 INSERT INTO document_versions(document_id,revision,original_filename,mime_type,size_bytes,sha256,storage_key,encryption_key_id,scan_status,uploaded_by)
 VALUES(doc,1,'bank.pdf','application/pdf',10,repeat('d',64),'da-bank','k','clean',u_party) RETURNING id INTO bankproof;
 INSERT INTO party_bank_accounts(party_id,bank_country_id,bank_name,account_holder_name,account_number_encrypted,account_fingerprint,account_last_four,encryption_key_id,verification_status,verified_by,verified_at,proof_document_version_id)
 VALUES(party,country,'Synthetic Bank','Denied Access Party','\x01',repeat('8',64),'3456','synthetic','verified',owner,now(),bankproof) RETURNING party_bank_accounts.id INTO bank;
 w:=(withdrawal_request(u_party,bank,300,'da-w')->>'id')::uuid;
 PERFORM withdrawal_decide(maker,w,1,'finance_approve','ok');
 PERFORM withdrawal_payout_command(maker,w,2,'claim',NULL,NULL,NULL,NULL,NULL);
 payout_proof:=(withdrawal_payout_upload_proof(maker,w,'s.pdf','application/pdf',10,repeat('c',64),'da-s','k')->>'documentVersionId')::uuid;
 PERFORM withdrawal_payout_command(maker,w,3,'sent','DA-OUT-1',current_date,payout_proof,NULL,NULL);

 -- The download itself refuses a staff user without the permission.
 BEGIN PERFORM manual_topup_proof(reviewer,top,'da-refused'); RAISE EXCEPTION 'reviewer read top-up proof'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 BEGIN PERFORM bank_account_proof(reviewer,bank,'da-refused'); RAISE EXCEPTION 'reviewer read bank proof'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 BEGIN PERFORM withdrawal_payout_proof(reviewer,w,'da-refused'); RAISE EXCEPTION 'reviewer read payout proof'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;

 -- Each refusal of a known version is recorded once, against that version.
 PERFORM manual_bank_proof_access_denied(reviewer,'topup',top,'da-denied');
 PERFORM manual_bank_proof_access_denied(reviewer,'bank_account',bank,'da-denied');
 PERFORM manual_bank_proof_access_denied(reviewer,'payout',w,'da-denied');
 SELECT count(*) INTO n FROM document_access_logs l WHERE l.request_id='da-denied' AND l.action='denied' AND l.actor_id=reviewer
  AND l.document_version_id IN (proof,bankproof,payout_proof);
 IF n<>3 THEN RAISE EXCEPTION 'denied rows %',n; END IF;

 -- An unknown id, an unknown kind, or an inactive or unknown actor writes nothing.
 PERFORM manual_bank_proof_access_denied(reviewer,'topup',gen_random_uuid(),'da-none');
 PERFORM manual_bank_proof_access_denied(reviewer,'bank_account',gen_random_uuid(),'da-none');
 PERFORM manual_bank_proof_access_denied(reviewer,'payout',gen_random_uuid(),'da-none');
 PERFORM manual_bank_proof_access_denied(reviewer,'other',top,'da-none');
 PERFORM manual_bank_proof_access_denied(reviewer,'topup',NULL,'da-none');
 PERFORM manual_bank_proof_access_denied(inactive,'topup',top,'da-none');
 PERFORM manual_bank_proof_access_denied(gen_random_uuid(),'topup',top,'da-none');
 PERFORM manual_bank_proof_access_denied(NULL,'topup',top,'da-none');
 SELECT count(*) INTO n FROM document_access_logs WHERE request_id='da-none';
 IF n<>0 THEN RAISE EXCEPTION 'rows for unknown or inactive %',n; END IF;

 -- The successful download still logs one 'download' row.
 PERFORM manual_topup_proof(checker,top,'da-ok');
 SELECT count(*) INTO n FROM document_access_logs WHERE request_id='da-ok' AND action='download' AND document_version_id=proof;
 IF n<>1 THEN RAISE EXCEPTION 'download rows %',n; END IF;

 IF NOT has_function_privilege('shehnat_api_trade','public.manual_bank_proof_access_denied(uuid,text,uuid,text)','EXECUTE') THEN RAISE EXCEPTION 'api role cannot log'; END IF;
 IF has_function_privilege('public','public.manual_bank_proof_access_denied(uuid,text,uuid,text)','EXECUTE') THEN RAISE EXCEPTION 'public can log'; END IF;
END $$;
ROLLBACK;
