BEGIN;
-- MB-10/11/12 (ADR 0025): party bank accounts, finance verification and the
-- operator-only company receiving account. No money moves here.
ALTER TABLE public.party_bank_accounts
 ADD COLUMN proof_document_version_id uuid REFERENCES public.document_versions(id),
 ADD COLUMN decision_reason text,
 ADD COLUMN submitted_at timestamptz NOT NULL DEFAULT now();
CREATE INDEX ix_bank_account_queue ON public.party_bank_accounts(verification_status,id) WHERE is_active;

-- Parties also upload the bank statement or letter that proves an account.
CREATE OR REPLACE FUNCTION public.kyc_upload_evidence(p_actor uuid,p_type text,p_filename text,p_mime text,p_size bigint,p_hash text,p_storage text,p_key text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE pid uuid; did uuid; vid uuid;
BEGIN
 SELECT p.id INTO pid FROM public.parties p JOIN public.users u ON u.id=p.user_id WHERE u.id=p_actor AND u.status='active' AND u.account_type='customer' AND p.status='active' AND EXISTS (SELECT 1 FROM public.user_roles ur JOIN public.roles r ON r.id=ur.role_id AND r.is_active JOIN public.role_permissions rp ON rp.role_id=r.id JOIN public.permissions pm ON pm.id=rp.permission_id WHERE ur.user_id=u.id AND ur.revoked_at IS NULL AND pm.code='application.submit');
 IF NOT FOUND THEN RAISE EXCEPTION 'customer access denied' USING ERRCODE='42501'; END IF;
 IF p_type IS NULL OR p_type NOT IN ('photo_id','proof_of_address','trading_profile','listing_evidence','expense_evidence','bank_proof') OR p_mime IS NULL OR p_mime NOT IN ('application/pdf','image/jpeg','image/png') OR p_filename IS NULL OR length(p_filename) NOT BETWEEN 1 AND 200 OR p_size IS NULL OR p_size NOT BETWEEN 1 AND 5242880 OR p_hash IS NULL OR p_hash !~ '^[0-9a-f]{64}$' OR p_storage IS NULL OR length(btrim(p_storage))=0 OR p_key IS NULL OR length(btrim(p_key))=0 THEN RAISE EXCEPTION 'invalid evidence metadata' USING ERRCODE='22023'; END IF;
 IF p_type='expense_evidence' AND NOT EXISTS(SELECT 1 FROM public.party_roles WHERE party_id=pid AND role_code='manager' AND status='active') THEN RAISE EXCEPTION 'active manager required' USING ERRCODE='42501'; END IF;
 INSERT INTO public.documents(owner_party_id,document_type,created_by) VALUES(pid,p_type,p_actor) RETURNING id INTO did;
 INSERT INTO public.document_versions(document_id,revision,original_filename,mime_type,size_bytes,sha256,storage_key,encryption_key_id,scan_status,uploaded_by) VALUES(did,1,p_filename,p_mime,p_size,p_hash,p_storage,p_key,'clean',p_actor) RETURNING id INTO vid;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES(p_actor,'user','document.upload','document_version',vid);
 RETURN jsonb_build_object('documentId',did,'documentVersionId',vid,'scanStatus','clean');
END $$;

CREATE FUNCTION public.bank_country_blocked(p_country uuid) RETURNS boolean
LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT EXISTS(SELECT 1 FROM public.country_restrictions x WHERE x.country_id=p_country
  AND x.restriction_type IN ('banking','all') AND x.effective_from<=now()
  AND (x.effective_to IS NULL OR x.effective_to>now()) AND x.revoked_at IS NULL) $$;

-- Active, KYC-approved and unsuspended; applies to adding and to verifying.
CREATE FUNCTION public.bank_party_eligible(p_party uuid) RETURNS boolean
LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT EXISTS(SELECT 1 FROM public.parties p JOIN public.users u ON u.id=p.user_id
  WHERE p.id=p_party AND u.status='active' AND u.account_type='customer' AND p.status='active' AND p.kyc_status='approved'
  AND NOT EXISTS(SELECT 1 FROM public.party_restrictions x WHERE x.party_id=p.id AND x.restriction_type='account_suspension'
   AND x.effective_from<=now() AND (x.effective_to IS NULL OR x.effective_to>now()) AND x.released_at IS NULL)) $$;

CREATE FUNCTION public.bank_require_staff(p_actor uuid) RETURNS void
LANGUAGE plpgsql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 IF NOT EXISTS(SELECT 1 FROM public.users u JOIN public.user_roles ur ON ur.user_id=u.id AND ur.revoked_at IS NULL
  JOIN public.roles r ON r.id=ur.role_id AND r.is_active JOIN public.role_permissions rp ON rp.role_id=r.id
  JOIN public.permissions pm ON pm.id=rp.permission_id
  WHERE u.id=p_actor AND u.account_type='staff' AND u.status='active' AND pm.code='bank.verify')
 THEN RAISE EXCEPTION 'bank verification permission required' USING ERRCODE='42501'; END IF;
END $$;

CREATE FUNCTION public.bank_account_add(p_actor uuid,p_country uuid,p_bank_name text,p_holder text,p_account bytea,p_iban bytea,
 p_last_four text,p_fingerprint text,p_key_id text,p_swift text,p_proof uuid) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE pt uuid; b public.party_bank_accounts%ROWTYPE; action text:='bank_account.add';
BEGIN
 SELECT p.id INTO pt FROM public.parties p JOIN public.users u ON u.id=p.user_id WHERE u.id=p_actor FOR UPDATE OF p;
 IF NOT FOUND OR NOT public.bank_party_eligible(pt) THEN RAISE EXCEPTION 'eligible customer required' USING ERRCODE='42501'; END IF;
 IF length(btrim(coalesce(p_bank_name,''))) NOT BETWEEN 1 AND 200 OR length(btrim(coalesce(p_holder,''))) NOT BETWEEN 1 AND 200
  OR (p_account IS NULL AND p_iban IS NULL) OR coalesce(p_last_four,'') !~ '^[A-Z0-9]{1,4}$'
  OR coalesce(p_fingerprint,'') !~ '^[0-9a-f]{64}$' OR length(btrim(coalesce(p_key_id,'')))=0
  OR coalesce(p_swift,'') !~ '^[A-Z]{6}[A-Z0-9]{2}([A-Z0-9]{3})?$'
  OR NOT EXISTS(SELECT 1 FROM public.countries c WHERE c.id=p_country AND c.is_active)
 THEN RAISE EXCEPTION 'invalid bank account' USING ERRCODE='22023'; END IF;
 IF public.bank_country_blocked(p_country) THEN RAISE EXCEPTION 'bank_country_restricted' USING ERRCODE='23514'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.document_versions v JOIN public.documents d ON d.id=v.document_id
  WHERE v.id=p_proof AND v.scan_status='clean' AND d.owner_party_id=pt AND d.document_type='bank_proof' AND d.status='active')
 THEN RAISE EXCEPTION 'invalid_bank_proof' USING ERRCODE='23514'; END IF;
 SELECT * INTO b FROM public.party_bank_accounts WHERE party_id=pt AND account_fingerprint=p_fingerprint FOR UPDATE;
 IF FOUND THEN
  IF b.is_active AND b.verification_status<>'rejected' THEN
   IF b.verification_status='pending' AND b.proof_document_version_id=p_proof AND b.bank_country_id=p_country
    AND b.bank_name=btrim(p_bank_name) AND b.account_holder_name=btrim(p_holder) AND b.swift_code=p_swift THEN
    RETURN jsonb_build_object('id',b.id,'status',b.verification_status,'version',b.version,'replayed',true);
   END IF;
   RAISE EXCEPTION 'bank_account_exists' USING ERRCODE='23505';
  END IF;
  -- A removed or rejected account returns as a new, unverified submission.
  UPDATE public.party_bank_accounts SET bank_name=btrim(p_bank_name),bank_country_id=p_country,account_holder_name=btrim(p_holder),
   account_number_encrypted=p_account,iban_encrypted=p_iban,account_last_four=p_last_four,encryption_key_id=p_key_id,swift_code=p_swift,
   proof_document_version_id=p_proof,verification_status='pending',verified_by=NULL,verified_at=NULL,decision_reason=NULL,
   is_active=true,submitted_at=now(),updated_at=now(),version=version+1 WHERE id=b.id RETURNING * INTO b;
  action:='bank_account.resubmit';
 ELSE
  INSERT INTO public.party_bank_accounts(party_id,bank_name,bank_country_id,account_holder_name,account_number_encrypted,iban_encrypted,
   account_last_four,account_fingerprint,encryption_key_id,swift_code,verification_status,proof_document_version_id)
  VALUES(pt,btrim(p_bank_name),p_country,btrim(p_holder),p_account,p_iban,p_last_four,p_fingerprint,p_key_id,p_swift,'pending',p_proof)
  RETURNING * INTO b;
 END IF;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details)
 VALUES(p_actor,'user',action,'party_bank_account',b.id,jsonb_build_object('version',b.version));
 RETURN jsonb_build_object('id',b.id,'status',b.verification_status,'version',b.version,'replayed',false);
END $$;

CREATE FUNCTION public.bank_account_list(p_actor uuid,p_after uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE pt uuid; items jsonb; more boolean;
BEGIN
 SELECT p.id INTO pt FROM public.parties p JOIN public.users u ON u.id=p.user_id
 WHERE u.id=p_actor AND u.status='active' AND u.account_type='customer';
 IF NOT FOUND THEN RAISE EXCEPTION 'customer required' USING ERRCODE='42501'; END IF;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.id),'[]'::jsonb) INTO items FROM
 (SELECT b.id,b.bank_name AS "bankName",b.bank_country_id AS "bankCountryId",b.account_holder_name AS "accountHolderName",
   b.swift_code AS "swiftCode",b.account_last_four AS "lastFour",b.verification_status AS status,b.version,
   b.decision_reason AS "decisionReason",b.submitted_at AS "submittedAt"
  FROM public.party_bank_accounts b WHERE b.party_id=pt AND b.is_active AND (p_after IS NULL OR b.id>p_after)
  ORDER BY b.id LIMIT 51) q;
 more:=jsonb_array_length(items)>50;
 IF more THEN items:=items-50; END IF;
 RETURN jsonb_build_object('items',items,'nextCursor',CASE WHEN more THEN items->49->>'id' ELSE NULL END);
END $$;

CREATE FUNCTION public.bank_account_remove(p_actor uuid,p_id uuid,p_version integer) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE pt uuid; b public.party_bank_accounts%ROWTYPE;
BEGIN
 SELECT p.id INTO pt FROM public.parties p JOIN public.users u ON u.id=p.user_id
 WHERE u.id=p_actor AND u.status='active' AND u.account_type='customer' FOR UPDATE OF p;
 IF NOT FOUND THEN RAISE EXCEPTION 'customer required' USING ERRCODE='42501'; END IF;
 SELECT * INTO b FROM public.party_bank_accounts WHERE id=p_id AND party_id=pt AND is_active FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF p_version IS DISTINCT FROM b.version THEN RAISE EXCEPTION 'stale_bank_account' USING ERRCODE='40001'; END IF;
 IF EXISTS(SELECT 1 FROM public.withdrawals w WHERE w.bank_account_id=b.id AND w.status IN ('pending','review','approved','processing'))
 THEN RAISE EXCEPTION 'withdrawal_open' USING ERRCODE='55006'; END IF;
 UPDATE public.party_bank_accounts SET is_active=false,is_default=false,updated_at=now(),version=version+1 WHERE id=b.id RETURNING * INTO b;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details)
 VALUES(p_actor,'user','bank_account.remove','party_bank_account',b.id,jsonb_build_object('version',b.version));
 RETURN jsonb_build_object('id',b.id,'version',b.version,'removed',true);
END $$;

CREATE FUNCTION public.bank_account_queue(p_actor uuid,p_status text,p_after uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE items jsonb; more boolean;
BEGIN
 PERFORM public.bank_require_staff(p_actor);
 IF p_status IS NULL OR p_status NOT IN ('pending','verified','rejected') THEN RAISE EXCEPTION 'invalid status' USING ERRCODE='22023'; END IF;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.id),'[]'::jsonb) INTO items FROM
 (SELECT b.id,p.party_number AS "partyNumber",p.display_name AS "partyName",b.bank_name AS "bankName",c.name AS "bankCountry",
   b.account_last_four AS "lastFour",b.verification_status AS status,b.version,b.submitted_at AS "submittedAt"
  FROM public.party_bank_accounts b JOIN public.parties p ON p.id=b.party_id JOIN public.countries c ON c.id=b.bank_country_id
  WHERE b.is_active AND b.verification_status=p_status AND (p_after IS NULL OR b.id>p_after) ORDER BY b.id LIMIT 51) q;
 more:=jsonb_array_length(items)>50;
 IF more THEN items:=items-50; END IF;
 RETURN jsonb_build_object('items',items,'nextCursor',CASE WHEN more THEN items->49->>'id' ELSE NULL END);
END $$;

-- One account at a time, audited: finance compares the number with the proof.
CREATE FUNCTION public.bank_account_detail(p_actor uuid,p_id uuid,p_request text) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE result jsonb;
BEGIN
 PERFORM public.bank_require_staff(p_actor);
 SELECT jsonb_build_object('id',b.id,'partyNumber',p.party_number,'partyName',p.display_name,
  'partyLegalName',concat_ws(' ',p.first_name,p.middle_name,p.last_name),
  'bankName',b.bank_name,'bankCountry',c.name,'accountHolderName',b.account_holder_name,'swiftCode',b.swift_code,
  'lastFour',b.account_last_four,'status',b.verification_status,'version',b.version,'isActive',b.is_active,
  'decisionReason',b.decision_reason,'submittedAt',b.submitted_at,
  'accountCiphertext',encode(b.account_number_encrypted,'base64'),'ibanCiphertext',encode(b.iban_encrypted,'base64'),
  'keyId',b.encryption_key_id,'proofMimeType',(SELECT v.mime_type FROM public.document_versions v WHERE v.id=b.proof_document_version_id))
 INTO result FROM public.party_bank_accounts b JOIN public.parties p ON p.id=b.party_id JOIN public.countries c ON c.id=b.bank_country_id
 WHERE b.id=p_id;
 IF result IS NULL THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,request_id)
 VALUES(p_actor,'user','bank_account.view','party_bank_account',p_id,p_request);
 RETURN result;
END $$;

CREATE FUNCTION public.bank_account_proof(p_actor uuid,p_id uuid,p_request text) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE result jsonb;
BEGIN
 PERFORM public.bank_require_staff(p_actor);
 SELECT jsonb_build_object('storage_key',v.storage_key,'encryption_key_id',v.encryption_key_id,'sha256',v.sha256,
  'mime_type',v.mime_type,'size_bytes',v.size_bytes::text)
 INTO result FROM public.party_bank_accounts b JOIN public.document_versions v ON v.id=b.proof_document_version_id
 JOIN public.documents d ON d.id=v.document_id AND d.owner_party_id=b.party_id AND d.status='active'
 WHERE b.id=p_id AND v.scan_status='clean';
 IF result IS NULL THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,request_id)
 VALUES(p_actor,'user','bank_account.proof_download','party_bank_account',p_id,p_request);
 RETURN result;
END $$;

CREATE FUNCTION public.bank_account_decide(p_actor uuid,p_id uuid,p_version integer,p_action text,p_reason text) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE b public.party_bank_accounts%ROWTYPE; pt uuid;
BEGIN
 PERFORM public.bank_require_staff(p_actor);
 IF p_action IS NULL OR p_action NOT IN ('verify','reject') OR p_version IS NULL OR p_version<1
  OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 THEN RAISE EXCEPTION 'invalid decision' USING ERRCODE='22023'; END IF;
 -- Same lock order as the party commands: party, then account.
 SELECT party_id INTO pt FROM public.party_bank_accounts WHERE id=p_id;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 PERFORM 1 FROM public.parties WHERE id=pt FOR UPDATE;
 SELECT * INTO b FROM public.party_bank_accounts WHERE id=p_id FOR UPDATE;
 IF NOT b.is_active OR b.verification_status<>'pending' OR b.version<>p_version
 THEN RAISE EXCEPTION 'stale_bank_account' USING ERRCODE='40001'; END IF;
 IF p_action='verify' THEN
  IF NOT public.bank_party_eligible(b.party_id) THEN RAISE EXCEPTION 'party_not_eligible' USING ERRCODE='23514'; END IF;
  IF public.bank_country_blocked(b.bank_country_id) THEN RAISE EXCEPTION 'bank_country_restricted' USING ERRCODE='23514'; END IF;
  IF NOT EXISTS(SELECT 1 FROM public.document_versions v WHERE v.id=b.proof_document_version_id AND v.scan_status='clean')
  THEN RAISE EXCEPTION 'invalid_bank_proof' USING ERRCODE='23514'; END IF;
 END IF;
 UPDATE public.party_bank_accounts SET
  verification_status=CASE WHEN p_action='verify' THEN 'verified' ELSE 'rejected' END,
  verified_by=CASE WHEN p_action='verify' THEN p_actor END,verified_at=CASE WHEN p_action='verify' THEN now() END,
  decision_reason=btrim(p_reason),updated_at=now(),version=version+1 WHERE id=p_id RETURNING * INTO b;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details)
 VALUES(p_actor,'user','bank_account.'||p_action,'party_bank_account',b.id,jsonb_build_object('reason',btrim(p_reason),'version',b.version));
 RETURN jsonb_build_object('id',b.id,'status',b.verification_status,'version',b.version);
END $$;

-- Company receiving account: run from an operator connection only, never by the API.
CREATE FUNCTION public.operator_receiving_account(p_owner uuid,p_ref text,p_active boolean,p_reason text) RETURNS jsonb
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE ref text:=btrim(coalesce(p_ref,''));
BEGIN
 IF NOT public.common_is_owner(p_owner) THEN RAISE EXCEPTION 'active owner required' USING ERRCODE='42501'; END IF;
 IF length(ref) NOT BETWEEN 1 AND 200 OR p_active IS NULL OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000
 THEN RAISE EXCEPTION 'invalid receiving account' USING ERRCODE='22023'; END IF;
 IF p_active THEN
  INSERT INTO public.sale_receiving_accounts(account_ref,is_active) VALUES(ref,true)
  ON CONFLICT(account_ref) DO UPDATE SET is_active=true;
 ELSE
  UPDATE public.sale_receiving_accounts SET is_active=false WHERE account_ref=ref;
  IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 END IF;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,details)
 VALUES(p_owner,'user',CASE WHEN p_active THEN 'receiving_account.register' ELSE 'receiving_account.deactivate' END,
  'receiving_account',jsonb_build_object('accountRef',ref,'reason',btrim(p_reason)));
 RETURN jsonb_build_object('accountRef',ref,'active',p_active);
END $$;

REVOKE ALL ON FUNCTION public.bank_country_blocked(uuid),public.bank_party_eligible(uuid),public.bank_require_staff(uuid),
 public.bank_account_add(uuid,uuid,text,text,bytea,bytea,text,text,text,text,uuid),public.bank_account_list(uuid,uuid),
 public.bank_account_remove(uuid,uuid,integer),public.bank_account_queue(uuid,text,uuid),public.bank_account_detail(uuid,uuid,text),
 public.bank_account_proof(uuid,uuid,text),public.bank_account_decide(uuid,uuid,integer,text,text),
 public.operator_receiving_account(uuid,text,boolean,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.bank_account_add(uuid,uuid,text,text,bytea,bytea,text,text,text,text,uuid),public.bank_account_list(uuid,uuid),
 public.bank_account_remove(uuid,uuid,integer),public.bank_account_queue(uuid,text,uuid),public.bank_account_detail(uuid,uuid,text),
 public.bank_account_proof(uuid,uuid,text),public.bank_account_decide(uuid,uuid,integer,text,text) TO shehnat_api_trade;
COMMIT;
