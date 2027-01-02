BEGIN;
-- Local disposable bootstrap owner only; all other staff use existing audited commands.
DO $$
DECLARE owner_id uuid; u uuid; rec record;
BEGIN
 IF current_database() <> 'adm006_browser' OR current_user <> 'adm006_owner' THEN RAISE EXCEPTION 'not ADM006 disposable database'; END IF;
 INSERT INTO users(email,password_hash,account_type,status,oidc_issuer,oidc_subject)
 VALUES('owner@adm006.example.invalid','!synthetic-disabled','staff','active','https://securetoken.google.com/adm-006-local','owner') RETURNING id INTO owner_id;
 INSERT INTO user_roles(user_id,role_id) SELECT owner_id,id FROM roles WHERE code='owner';
 FOR rec IN SELECT * FROM (VALUES ('reviewer-a','reviewer'),('reviewer-b','reviewer'),('finance-a','finance'),('finance-b','finance'),('operations','operations'),('suspended','reviewer')) AS v(subject,role_code) LOOP
  u:=public.iam_provision_staff(owner_id,'https://securetoken.google.com/adm-006-local',rec.subject,rec.subject||'@adm006.example.invalid',rec.role_code,'Synthetic ADM-006 fixture');
  IF rec.subject='suspended' THEN PERFORM public.iam_set_staff_status(owner_id,u,(SELECT version FROM users WHERE id=u),'suspended','Synthetic ADM-006 fixture'); END IF;
 END LOOP;
 UPDATE approval_workflows SET status='published',published_at=now() WHERE code IN ('identity_kyc','kyc_renewal','manager_registration','listing_review') AND status='draft';
 INSERT INTO legal_documents(code,locale,revision,title,body,content_hash,created_by)
 SELECT code,'en',1,code,'Synthetic ADM006 only',encode(sha256(convert_to('Synthetic ADM006 only','UTF8')),'hex'),owner_id FROM (VALUES ('terms_of_service'),('privacy_notice')) AS v(code);
 UPDATE legal_documents SET status='published',effective_from=now(),published_by=owner_id WHERE status='draft' AND body='Synthetic ADM006 only';
 IF EXISTS (SELECT 1 FROM system_settings WHERE key IN ('finance.internal_funding_enabled','finance.treasury_funding_enabled','finance.shareholder_funding_enabled','finance.sale_proceeds_enabled','finance.overrun_funding_enabled','finance.cancellation_refunds_enabled') AND value <> 'false'::jsonb) THEN RAISE EXCEPTION 'financial gate unexpectedly open'; END IF;
END $$;
COMMIT;
