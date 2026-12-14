BEGIN;
-- Owner-approved D02. Keep historical identity and permissions; only fresh submissions can re-enter pending.
ALTER TABLE public.party_bank_accounts DROP CONSTRAINT party_bank_accounts_verification_status_check;
ALTER TABLE public.party_bank_accounts ADD CONSTRAINT party_bank_accounts_verification_status_check CHECK (verification_status IN ('pending','verified','returned','rejected'));
CREATE OR REPLACE FUNCTION public.bank_account_add_with_branch(p_actor uuid,p_country uuid,p_bank_name text,p_holder text,p_account bytea,p_iban bytea,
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
  IF b.is_active AND b.verification_status NOT IN ('returned','rejected') THEN
   IF b.verification_status='pending' AND b.proof_document_version_id=p_proof AND b.bank_country_id=p_country
    AND b.bank_name=btrim(p_bank_name) AND b.account_holder_name=btrim(p_holder) AND b.swift_code=p_swift
    AND b.bank_branch IS NOT DISTINCT FROM branch_name THEN
    RETURN jsonb_build_object('id',b.id,'status',b.verification_status,'version',b.version,'replayed',true);
   END IF;
   RAISE EXCEPTION 'bank_account_exists' USING ERRCODE='23505';
  END IF;
  -- Returned corrections and rejected new submissions require a fresh proof version.
  IF b.verification_status IN ('returned','rejected') AND b.proof_document_version_id IS NOT DISTINCT FROM p_proof
  THEN RAISE EXCEPTION 'fresh_bank_proof_required' USING ERRCODE='23514'; END IF;
  -- Keep the stable account identity and audit trail, but start a new unverified revision.
  UPDATE public.party_bank_accounts SET bank_name=btrim(p_bank_name),bank_country_id=p_country,account_holder_name=btrim(p_holder),bank_branch=branch_name,
   account_number_encrypted=p_account,iban_encrypted=p_iban,account_last_four=p_last_four,encryption_key_id=p_key_id,swift_code=p_swift,
   proof_document_version_id=p_proof,verification_status='pending',verified_by=NULL,verified_at=NULL,decision_reason=NULL,
   is_active=true,is_default=false,submitted_at=now(),updated_at=now(),version=version+1 WHERE id=b.id RETURNING * INTO b;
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
     AND e.action IN ('bank_account.add','bank_account.resubmit','bank_account.verify','bank_account.reject','bank_account.return','bank_account.remove')
     AND v.version BETWEEN 1 AND b.version
    ORDER BY v.version DESC,e.created_at DESC,e.id DESC LIMIT 21
   ) q
  ) hist WHERE b.party_id=pt AND b.is_active AND (p_after IS NULL OR b.id>p_after)
  ORDER BY b.id LIMIT 51) q;
 more:=jsonb_array_length(items)>50;
 IF more THEN items:=items-50; END IF;
 RETURN jsonb_build_object('items',items,'nextCursor',CASE WHEN more THEN items->49->>'id' ELSE NULL END);
END $$;

CREATE OR REPLACE FUNCTION public.bank_account_queue(p_actor uuid,p_status text,p_after uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE items jsonb; more boolean;
BEGIN
 PERFORM public.bank_require_staff(p_actor);
 IF p_status IS NULL OR p_status NOT IN ('pending','verified','returned','rejected') THEN RAISE EXCEPTION 'invalid status' USING ERRCODE='22023'; END IF;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.id),'[]'::jsonb) INTO items FROM
 (SELECT b.id,p.party_number AS "partyNumber",p.display_name AS "partyName",b.bank_name AS "bankName",c.name AS "bankCountry",
   b.account_last_four AS "lastFour",b.verification_status AS status,b.version,b.submitted_at AS "submittedAt"
  FROM public.party_bank_accounts b JOIN public.parties p ON p.id=b.party_id JOIN public.countries c ON c.id=b.bank_country_id
  WHERE b.is_active AND b.verification_status=p_status AND (p_after IS NULL OR b.id>p_after) ORDER BY b.id LIMIT 51) q;
 more:=jsonb_array_length(items)>50;
 IF more THEN items:=items-50; END IF;
 RETURN jsonb_build_object('items',items,'nextCursor',CASE WHEN more THEN items->49->>'id' ELSE NULL END);
END $$;

CREATE OR REPLACE FUNCTION public.bank_account_decide(p_actor uuid,p_id uuid,p_version integer,p_action text,p_reason text) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE b public.party_bank_accounts%ROWTYPE; pt uuid;
BEGIN
 PERFORM public.bank_require_staff(p_actor);
 IF p_action IS NULL OR p_action NOT IN ('verify','reject','return') OR p_version IS NULL OR p_version<1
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
  IF NOT EXISTS(SELECT 1 FROM public.document_versions v JOIN public.documents d ON d.id=v.document_id WHERE v.id=b.proof_document_version_id AND v.scan_status='clean' AND d.owner_party_id=b.party_id AND d.document_type='bank_proof' AND d.status='active')
  THEN RAISE EXCEPTION 'invalid_bank_proof' USING ERRCODE='23514'; END IF;
 END IF;
 UPDATE public.party_bank_accounts SET
  verification_status=CASE p_action WHEN 'verify' THEN 'verified' WHEN 'return' THEN 'returned' ELSE 'rejected' END,
  verified_by=CASE WHEN p_action='verify' THEN p_actor END,verified_at=CASE WHEN p_action='verify' THEN now() END,
  decision_reason=btrim(p_reason),is_default=false,updated_at=now(),version=version+1 WHERE id=p_id RETURNING * INTO b;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details)
 VALUES(p_actor,'user','bank_account.'||p_action,'party_bank_account',b.id,jsonb_build_object('reason',btrim(p_reason),'version',b.version));
 RETURN jsonb_build_object('id',b.id,'status',b.verification_status,'version',b.version);
END $$;

CREATE OR REPLACE FUNCTION public.investor_bank_history(p_actor uuid,p_before uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE pt uuid; boundary timestamptz; items jsonb; more boolean;
BEGIN
 SELECT p.id INTO pt FROM public.parties p JOIN public.users u ON u.id=p.user_id
 WHERE u.id=p_actor AND u.status='active' AND u.account_type='customer';
 IF NOT FOUND THEN RAISE EXCEPTION 'customer required' USING ERRCODE='42501'; END IF;
 IF p_before IS NOT NULL THEN
  SELECT e.created_at INTO boundary FROM public.audit_logs e JOIN public.party_bank_accounts b ON b.id=e.entity_id
  WHERE e.id=p_before AND b.party_id=pt AND e.entity_type='party_bank_account'
   AND e.action IN ('bank_account.add','bank_account.resubmit','bank_account.verify','bank_account.reject','bank_account.return','bank_account.remove')
   AND CASE WHEN jsonb_typeof(e.details->'version')='number' AND (e.details->>'version') ~ '^[1-9][0-9]{0,9}$'
    THEN (e.details->>'version')::bigint BETWEEN 1 AND b.version ELSE false END;
  IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 END IF;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q."recordedAt" DESC,q.id DESC),'[]'::jsonb) INTO items
 FROM (
  SELECT e.id,b.id AS "accountId",b.bank_name AS "currentBankName",b.account_last_four AS "currentLastFour",
   b.is_active AS "currentlyActive",e.action AS event,e.created_at AS "recordedAt",v.version
  FROM public.party_bank_accounts b JOIN public.audit_logs e ON e.entity_id=b.id AND e.entity_type='party_bank_account'
  CROSS JOIN LATERAL (SELECT CASE WHEN jsonb_typeof(e.details->'version')='number'
    AND (e.details->>'version') ~ '^[1-9][0-9]{0,9}$' THEN (e.details->>'version')::bigint END AS version) v
  WHERE b.party_id=pt AND e.action IN ('bank_account.add','bank_account.resubmit','bank_account.verify','bank_account.reject','bank_account.return','bank_account.remove')
   AND v.version BETWEEN 1 AND b.version
   AND (p_before IS NULL OR (e.created_at,e.id)<(boundary,p_before))
  ORDER BY e.created_at DESC,e.id DESC LIMIT 51
 ) q;
 more:=jsonb_array_length(items)>50;
 IF more THEN items:=items-50; END IF;
 RETURN jsonb_build_object('items',items,'nextCursor',CASE WHEN more THEN items->49->>'id' ELSE NULL END);
END $$;

COMMIT;
