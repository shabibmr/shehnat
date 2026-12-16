BEGIN;
-- B04-03/05: optional descriptive branch, and submitted IBAN jurisdiction check.
-- Existing records retain null branch; no verification or financial command is changed.
ALTER TABLE public.party_bank_accounts ADD COLUMN bank_branch varchar(200);
CREATE FUNCTION public.bank_account_add_with_branch(p_actor uuid,p_country uuid,p_bank_name text,p_holder text,p_account bytea,p_iban bytea,
 p_last_four text,p_fingerprint text,p_key_id text,p_swift text,p_proof uuid,p_branch text,p_iban_country text) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE pt uuid; b public.party_bank_accounts%ROWTYPE; action text:='bank_account.add'; branch_name text:=nullif(btrim(p_branch),'');
BEGIN
 SELECT p.id INTO pt FROM public.parties p JOIN public.users u ON u.id=p.user_id WHERE u.id=p_actor FOR UPDATE OF p;
 IF NOT FOUND OR NOT public.bank_party_eligible(pt) THEN RAISE EXCEPTION 'eligible customer required' USING ERRCODE='42501'; END IF;
 IF length(btrim(coalesce(p_bank_name,''))) NOT BETWEEN 1 AND 200 OR length(btrim(coalesce(p_holder,''))) NOT BETWEEN 1 AND 200
  OR (p_account IS NULL AND p_iban IS NULL) OR coalesce(p_last_four,'') !~ '^[A-Z0-9]{1,4}$'
  OR coalesce(p_fingerprint,'') !~ '^[0-9a-f]{64}$' OR length(btrim(coalesce(p_key_id,'')))=0
  OR coalesce(p_swift,'') !~ '^[A-Z]{6}[A-Z0-9]{2}([A-Z0-9]{3})?$'
  OR NOT EXISTS(SELECT 1 FROM public.countries c WHERE c.id=p_country AND c.is_active)
 THEN RAISE EXCEPTION 'invalid bank account' USING ERRCODE='22023'; END IF;
 IF branch_name IS NOT NULL AND (length(branch_name)>200 OR branch_name ~ '[[:cntrl:]]')
 THEN RAISE EXCEPTION 'invalid bank branch' USING ERRCODE='22023'; END IF;
 IF p_iban_country IS NOT NULL AND (p_iban IS NULL OR NOT EXISTS(
  SELECT 1 FROM public.countries c WHERE c.id=p_country AND c.iso2=p_iban_country AND c.is_active))
 THEN RAISE EXCEPTION 'iban_country_mismatch' USING ERRCODE='23514'; END IF;
 IF public.bank_country_blocked(p_country) THEN RAISE EXCEPTION 'bank_country_restricted' USING ERRCODE='23514'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.document_versions v JOIN public.documents d ON d.id=v.document_id
  WHERE v.id=p_proof AND v.scan_status='clean' AND d.owner_party_id=pt AND d.document_type='bank_proof' AND d.status='active')
 THEN RAISE EXCEPTION 'invalid_bank_proof' USING ERRCODE='23514'; END IF;
 SELECT * INTO b FROM public.party_bank_accounts WHERE party_id=pt AND account_fingerprint=p_fingerprint FOR UPDATE;
 IF FOUND THEN
  IF b.is_active AND b.verification_status<>'rejected' THEN
   IF b.verification_status='pending' AND b.proof_document_version_id=p_proof AND b.bank_country_id=p_country
    AND b.bank_name=btrim(p_bank_name) AND b.account_holder_name=btrim(p_holder) AND b.swift_code=p_swift
    AND b.bank_branch IS NOT DISTINCT FROM branch_name THEN
    RETURN jsonb_build_object('id',b.id,'status',b.verification_status,'version',b.version,'replayed',true);
   END IF;
   RAISE EXCEPTION 'bank_account_exists' USING ERRCODE='23505';
  END IF;
  -- A removed or rejected account returns as a new, unverified submission.
  UPDATE public.party_bank_accounts SET bank_name=btrim(p_bank_name),bank_country_id=p_country,account_holder_name=btrim(p_holder),bank_branch=branch_name,
   account_number_encrypted=p_account,iban_encrypted=p_iban,account_last_four=p_last_four,encryption_key_id=p_key_id,swift_code=p_swift,
   proof_document_version_id=p_proof,verification_status='pending',verified_by=NULL,verified_at=NULL,decision_reason=NULL,
   is_active=true,submitted_at=now(),updated_at=now(),version=version+1 WHERE id=b.id RETURNING * INTO b;
  action:='bank_account.resubmit';
 ELSE
  INSERT INTO public.party_bank_accounts(party_id,bank_name,bank_country_id,account_holder_name,account_number_encrypted,iban_encrypted,
   account_last_four,account_fingerprint,encryption_key_id,swift_code,verification_status,proof_document_version_id,bank_branch)
  VALUES(pt,btrim(p_bank_name),p_country,btrim(p_holder),p_account,p_iban,p_last_four,p_fingerprint,p_key_id,p_swift,'pending',p_proof,branch_name)
  RETURNING * INTO b;
 END IF;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details)
 VALUES(p_actor,'user',action,'party_bank_account',b.id,jsonb_build_object('version',b.version));
 RETURN jsonb_build_object('id',b.id,'status',b.verification_status,'version',b.version,'replayed',false);
END $$;


-- Retain the original SQL interface for existing callers; the HTTP contract uses the extended function.
CREATE OR REPLACE FUNCTION public.bank_account_add(p_actor uuid,p_country uuid,p_bank_name text,p_holder text,p_account bytea,p_iban bytea,
 p_last_four text,p_fingerprint text,p_key_id text,p_swift text,p_proof uuid) RETURNS jsonb
LANGUAGE sql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT public.bank_account_add_with_branch(p_actor,p_country,p_bank_name,p_holder,p_account,p_iban,
 p_last_four,p_fingerprint,p_key_id,p_swift,p_proof,NULL,NULL)
$$;
CREATE OR REPLACE FUNCTION public.bank_account_list(p_actor uuid,p_after uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE pt uuid; items jsonb; more boolean;
BEGIN
 SELECT p.id INTO pt FROM public.parties p JOIN public.users u ON u.id=p.user_id
 WHERE u.id=p_actor AND u.status='active' AND u.account_type='customer';
 IF NOT FOUND THEN RAISE EXCEPTION 'customer required' USING ERRCODE='42501'; END IF;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.id),'[]'::jsonb) INTO items FROM
 (SELECT b.id,b.bank_name AS "bankName",b.bank_branch AS "bankBranch",b.bank_country_id AS "bankCountryId",b.account_holder_name AS "accountHolderName",
   b.swift_code AS "swiftCode",b.account_last_four AS "lastFour",b.verification_status AS status,b.version,b.is_default AS "isDefault",
   b.decision_reason AS "decisionReason",b.submitted_at AS "submittedAt",
   CASE WHEN jsonb_array_length(hist.events)>20 THEN hist.events-20 ELSE hist.events END AS "verificationHistory",
   jsonb_array_length(hist.events)>20 AS "verificationHistoryHasMore"
  FROM public.party_bank_accounts b
  CROSS JOIN LATERAL (
   SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.version DESC,q."recordedAt" DESC,q.event),'[]'::jsonb) AS events
   FROM (
    SELECT e.action AS event,e.created_at AS "recordedAt",v.version
    FROM public.audit_logs e
    CROSS JOIN LATERAL (SELECT CASE WHEN jsonb_typeof(e.details->'version')='number'
     AND (e.details->>'version') ~ '^[1-9][0-9]{0,9}$'
     THEN (e.details->>'version')::bigint END AS version) v
    WHERE e.entity_type='party_bank_account' AND e.entity_id=b.id
     AND e.action IN ('bank_account.add','bank_account.resubmit','bank_account.verify','bank_account.reject','bank_account.remove')
     AND v.version BETWEEN 1 AND b.version
    ORDER BY v.version DESC,e.created_at DESC,e.id DESC LIMIT 21
   ) q
  ) hist WHERE b.party_id=pt AND b.is_active AND (p_after IS NULL OR b.id>p_after)
  ORDER BY b.id LIMIT 51) q;
 more:=jsonb_array_length(items)>50;
 IF more THEN items:=items-50; END IF;
 RETURN jsonb_build_object('items',items,'nextCursor',CASE WHEN more THEN items->49->>'id' ELSE NULL END);
END $$;

CREATE OR REPLACE FUNCTION public.bank_account_detail(p_actor uuid,p_id uuid,p_request text) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE result jsonb;
BEGIN
 PERFORM public.bank_require_staff(p_actor);
 SELECT jsonb_build_object('id',b.id,'partyNumber',p.party_number,'partyName',p.display_name,
  'partyLegalName',concat_ws(' ',p.first_name,p.middle_name,p.last_name),
  'bankName',b.bank_name,'bankBranch',b.bank_branch,'bankCountry',c.name,'accountHolderName',b.account_holder_name,'swiftCode',b.swift_code,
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


REVOKE ALL ON FUNCTION public.bank_account_add_with_branch(uuid,uuid,text,text,bytea,bytea,text,text,text,text,uuid,text,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.bank_account_add_with_branch(uuid,uuid,text,text,bytea,bytea,text,text,text,text,uuid,text,text) TO shehnat_api_trade;
COMMIT;
