-- Party bank accounts: eligibility, proof ownership, verification, removal and audit.
BEGIN;
DO $$
DECLARE u uuid; pid uuid; other uuid; staff uuid; reviewer uuid; r jsonb; proof uuid; foreign_proof uuid; acct uuid; ctry uuid; w uuid;
BEGIN
 r:=public.iam_register_customer('https://smoke.invalid/','bank-party','bank-party@example.invalid','Smoke','Smoke');
 u:=(r->>'userId')::uuid; pid:=(r->>'partyId')::uuid;
 other:=(public.iam_register_customer('https://smoke.invalid/','bank-other','bank-other@example.invalid','Other','Other')->>'userId')::uuid;
 INSERT INTO public.users(oidc_issuer,oidc_subject,email,password_hash,status,account_type) VALUES('https://smoke.invalid/','bank-fin','bank-fin@example.invalid','synthetic','active','staff') RETURNING id INTO staff;
 INSERT INTO public.user_roles(user_id,role_id) SELECT staff,id FROM public.roles WHERE code='finance';
 INSERT INTO public.users(oidc_issuer,oidc_subject,email,password_hash,status,account_type) VALUES('https://smoke.invalid/','bank-rev','bank-rev@example.invalid','synthetic','active','staff') RETURNING id INTO reviewer;
 INSERT INTO public.user_roles(user_id,role_id) SELECT reviewer,id FROM public.roles WHERE code='reviewer';
 SELECT id INTO ctry FROM public.countries WHERE is_active ORDER BY iso2 LIMIT 1;
 proof:=(public.kyc_upload_evidence(u,'bank_proof','s.pdf','application/pdf',10,repeat('a',64),'bank-k1','key')->>'documentVersionId')::uuid;
 foreign_proof:=(public.kyc_upload_evidence(other,'bank_proof','s.pdf','application/pdf',10,repeat('a',64),'bank-k2','key')->>'documentVersionId')::uuid;

 BEGIN
  PERFORM public.bank_account_add(u,ctry,'Bank','Holder','\x01'::bytea,NULL,'1234',repeat('b',64),'key','ABCDAEAA',proof);
  RAISE EXCEPTION 'unapproved party added an account';
 EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 UPDATE public.parties SET kyc_status='approved',kyc_verified_at=now(),date_of_birth='1990-01-01',nationality_id=(SELECT id FROM public.countries ORDER BY iso2 LIMIT 1),residence_country_id=(SELECT id FROM public.countries ORDER BY iso2 LIMIT 1) WHERE user_id IN (u,other);
 BEGIN
  PERFORM public.bank_account_add(u,ctry,'Bank','Holder','\x01'::bytea,NULL,'1234',repeat('b',64),'key','ABCDAEAA',foreign_proof);
  RAISE EXCEPTION 'foreign proof accepted';
 EXCEPTION WHEN check_violation THEN NULL; END;
 r:=public.bank_account_add(u,ctry,'Bank','Holder','\x01'::bytea,NULL,'1234',repeat('b',64),'key','ABCDAEAA',proof);
 acct:=(r->>'id')::uuid;
 IF r->>'status'<>'pending' THEN RAISE EXCEPTION 'not pending'; END IF;
 IF NOT (public.bank_account_add(u,ctry,'Bank','Holder','\x01'::bytea,NULL,'1234',repeat('b',64),'key','ABCDAEAA',proof)->>'replayed')::boolean THEN RAISE EXCEPTION 'retry not replayed'; END IF;
 IF public.bank_account_list(u,NULL)::text ~* 'ciphertext|fingerprint' THEN RAISE EXCEPTION 'party list leaks number data'; END IF;
 IF jsonb_array_length(public.bank_account_list(other,NULL)->'items')<>0 THEN RAISE EXCEPTION 'foreign account listed'; END IF;
 BEGIN
  PERFORM public.bank_account_remove(other,acct,1);
  RAISE EXCEPTION 'foreign account removed';
 EXCEPTION WHEN no_data_found THEN NULL; END;
 BEGIN
  PERFORM public.bank_account_queue(reviewer,'pending',NULL);
  RAISE EXCEPTION 'reviewer read the queue';
 EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 BEGIN
  PERFORM public.bank_account_decide(u,acct,1,'verify','self');
  RAISE EXCEPTION 'customer verified own account';
 EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 BEGIN
  PERFORM public.bank_account_decide(staff,acct,2,'verify','stale');
  RAISE EXCEPTION 'stale decision accepted';
 EXCEPTION WHEN serialization_failure THEN NULL; END;
 PERFORM public.bank_account_detail(staff,acct,'req');
 PERFORM public.bank_account_proof(staff,acct,'req');
 r:=public.bank_account_decide(staff,acct,1,'verify','matches statement');
 IF r->>'status'<>'verified' OR (r->>'version')::int<>2 THEN RAISE EXCEPTION 'verify failed'; END IF;
 IF jsonb_array_length(public.investor_withdrawal_options(u)->'banks')<>1 THEN RAISE EXCEPTION 'verified account not offered for withdrawal'; END IF;

 r:=public.bank_account_remove(u,acct,2);
 IF jsonb_array_length(public.investor_withdrawal_options(u)->'banks')<>0 THEN RAISE EXCEPTION 'removed account still offered'; END IF;
 r:=public.bank_account_add(u,ctry,'Bank','Holder','\x01'::bytea,NULL,'1234',repeat('b',64),'key','ABCDAEAA',proof);
 IF (r->>'id')::uuid<>acct OR r->>'status'<>'pending' OR (r->>'version')::int<>4 THEN RAISE EXCEPTION 'resubmission kept verification'; END IF;

 INSERT INTO public.country_restrictions(country_id,restriction_type,effective_from,reason,created_by) VALUES(ctry,'banking',now()-interval '1 minute','smoke',staff);
 BEGIN
  PERFORM public.bank_account_decide(staff,acct,4,'verify','restricted');
  RAISE EXCEPTION 'restricted country verified';
 EXCEPTION WHEN check_violation THEN NULL; END;
 BEGIN
  PERFORM public.bank_account_add(u,ctry,'Bank','Holder','\x02'::bytea,NULL,'9999',repeat('c',64),'key','ABCDAEAA',proof);
  RAISE EXCEPTION 'restricted country added';
 EXCEPTION WHEN check_violation THEN NULL; END;
 IF public.bank_account_decide(staff,acct,4,'reject','restricted country')->>'status'<>'rejected' THEN RAISE EXCEPTION 'reject failed'; END IF;

 BEGIN
  PERFORM public.operator_receiving_account(staff,'SMOKE-REF',true,'not owner');
  RAISE EXCEPTION 'finance registered a receiving account';
 EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 INSERT INTO public.user_roles(user_id,role_id) SELECT staff,id FROM public.roles WHERE code='owner';
 PERFORM public.operator_receiving_account(staff,'SMOKE-REF',true,'smoke');
 PERFORM public.operator_receiving_account(staff,'SMOKE-REF',false,'smoke');
 IF (SELECT is_active FROM public.sale_receiving_accounts WHERE account_ref='SMOKE-REF') THEN RAISE EXCEPTION 'deactivate failed'; END IF;

 IF has_function_privilege('shehnat_api_trade','public.operator_receiving_account(uuid,text,boolean,text)','EXECUTE')
  OR has_table_privilege('shehnat_api_trade','public.party_bank_accounts','INSERT,UPDATE,DELETE')
 THEN RAISE EXCEPTION 'runtime has operator or direct bank write'; END IF;
 IF (SELECT count(*) FROM public.audit_logs WHERE entity_id=acct AND action LIKE 'bank_account.%')<7 THEN RAISE EXCEPTION 'audit incomplete'; END IF;
END $$;
ROLLBACK;
