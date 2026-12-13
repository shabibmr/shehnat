BEGIN;
-- MB-20/21 (ADR 0025): a bank transfer recorded by one staff member and
-- approved by a different one is the only way to credit a Wallet until a
-- payment gateway exists. Off until finance.manual_bank_enabled is set.
INSERT INTO public.system_settings(key,value,value_type,category,is_editable)
VALUES('finance.manual_bank_enabled','false','boolean','finance',false) ON CONFLICT(key) DO NOTHING;

CREATE FUNCTION public.manual_bank_enabled() RETURNS boolean
LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT coalesce((SELECT value='true'::jsonb FROM public.system_settings WHERE key='finance.manual_bank_enabled'),false) $$;

CREATE TABLE public.manual_topups(
 id uuid PRIMARY KEY DEFAULT uuidv7(),
 party_id uuid NOT NULL REFERENCES public.parties(id),
 amount_cents bigint NOT NULL CHECK(amount_cents BETWEEN 1 AND 100000000000),
 receiving_account_ref text NOT NULL REFERENCES public.sale_receiving_accounts(account_ref),
 bank_reference text NOT NULL CHECK(length(btrim(bank_reference)) BETWEEN 1 AND 200),
 payer_name text NOT NULL CHECK(length(btrim(payer_name)) BETWEEN 1 AND 200),
 received_on date NOT NULL,
 proof_document_version_id uuid NOT NULL UNIQUE REFERENCES public.document_versions(id),
 request_key text NOT NULL CHECK(length(request_key) BETWEEN 1 AND 100),
 status text NOT NULL DEFAULT 'pending' CHECK(status IN ('pending','approved','rejected')),
 version integer NOT NULL DEFAULT 1 CHECK(version>0),
 recorded_by uuid NOT NULL REFERENCES public.users(id),
 recorded_at timestamptz NOT NULL DEFAULT now(),
 decided_by uuid REFERENCES public.users(id),
 decided_at timestamptz,
 decision_reason text,
 ledger_transaction_id uuid UNIQUE REFERENCES public.ledger_transactions(id),
 UNIQUE(recorded_by,request_key),
 CHECK(decided_by IS NULL OR decided_by<>recorded_by),
 CHECK((status='pending')=(decided_by IS NULL AND decided_at IS NULL)),
 CHECK((status='approved')=(ledger_transaction_id IS NOT NULL))
);
CREATE UNIQUE INDEX uq_manual_topup_reference ON public.manual_topups(receiving_account_ref,lower(btrim(bank_reference))) WHERE status<>'rejected';
CREATE INDEX ix_manual_topup_queue ON public.manual_topups(status,id);
ALTER TABLE public.manual_topups ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.manual_topups FROM PUBLIC;

CREATE FUNCTION public.guard_manual_topup() RETURNS trigger
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 IF TG_OP='INSERT' THEN
  IF NEW.status<>'pending' THEN RAISE EXCEPTION 'manual top-up starts pending' USING ERRCODE='23514'; END IF;
  RETURN NEW;
 END IF;
 IF OLD.status<>'pending' OR NEW.status NOT IN ('approved','rejected') OR NEW.version<>OLD.version+1
  OR (to_jsonb(OLD)-'status'-'version'-'decided_by'-'decided_at'-'decision_reason'-'ledger_transaction_id')
   <>(to_jsonb(NEW)-'status'-'version'-'decided_by'-'decided_at'-'decision_reason'-'ledger_transaction_id')
 THEN RAISE EXCEPTION 'manual top-up immutable' USING ERRCODE='23514'; END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER guard_manual_topup BEFORE INSERT OR UPDATE ON public.manual_topups FOR EACH ROW EXECUTE FUNCTION public.guard_manual_topup();
CREATE TRIGGER immutable_manual_topup_delete BEFORE DELETE ON public.manual_topups FOR EACH ROW EXECUTE FUNCTION public.common_reject_mutation();

-- Provider adapters stay blocked. The one exception is the record of an
-- approved manual entry, matched by identity, party, amount and journal.
CREATE OR REPLACE FUNCTION public.ledger_gate_payment() RETURNS trigger
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE ok boolean:=false;
BEGIN
 IF NEW.status='credited' THEN
  IF NEW.provider_code='manual_bank' THEN
   IF TG_TABLE_NAME='payment_requests' THEN
    SELECT EXISTS(SELECT 1 FROM public.manual_topups t WHERE 'manual_bank:'||t.id=NEW.merchant_reference
     AND t.status='approved' AND t.party_id=NEW.party_id AND t.amount_cents=NEW.amount_cents) INTO ok;
   ELSE
    SELECT EXISTS(SELECT 1 FROM public.manual_topups t JOIN public.payment_requests r ON r.merchant_reference='manual_bank:'||t.id
     WHERE r.id=NEW.payment_request_id AND t.status='approved' AND t.amount_cents=NEW.amount_cents AND NEW.fee_cents=0
     AND t.ledger_transaction_id=NEW.ledger_transaction_id AND t.receiving_account_ref=NEW.receiving_account_ref
     AND t.bank_reference=NEW.verified_external_reference) INTO ok;
   END IF;
  END IF;
  IF NOT ok THEN RAISE EXCEPTION 'payment credit adapter not enabled'; END IF;
 END IF;
 RETURN NEW;
END $$;

-- Why a party cannot be credited now, or NULL.
CREATE FUNCTION public.manual_topup_block(p_party uuid) RETURNS text
LANGUAGE plpgsql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE country uuid;
BEGIN
 SELECT p.residence_country_id INTO country FROM public.parties p JOIN public.users u ON u.id=p.user_id
 WHERE p.id=p_party AND u.status='active' AND u.account_type='customer' AND p.status='active' AND p.kyc_status='approved'
  AND EXISTS(SELECT 1 FROM public.party_roles r WHERE r.party_id=p.id AND r.role_code IN ('investor','manager') AND r.status='active');
 IF NOT FOUND THEN RETURN 'party_not_eligible'; END IF;
 IF EXISTS(SELECT 1 FROM public.party_restrictions x WHERE x.party_id=p_party AND x.restriction_type IN ('deposit_block','wallet_hold','account_suspension')
  AND x.effective_from<=now() AND (x.effective_to IS NULL OR x.effective_to>now()) AND x.released_at IS NULL) THEN RETURN 'party_restricted'; END IF;
 IF country IS NULL OR public.bank_country_blocked(country) THEN RETURN 'bank_country_restricted'; END IF;
 RETURN NULL;
END $$;

CREATE FUNCTION public.manual_topup_options(p_actor uuid) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 RETURN jsonb_build_object('enabled',public.manual_bank_enabled(),'ownerApprovalCents','1000000',
  'receivingAccounts',(SELECT coalesce(jsonb_agg(account_ref ORDER BY account_ref),'[]'::jsonb) FROM public.sale_receiving_accounts WHERE is_active));
END $$;

CREATE FUNCTION public.manual_topup_parties(p_actor uuid,p_search text) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE needle text:=lower(btrim(coalesce(p_search,'')));
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 IF length(needle) NOT BETWEEN 2 AND 100 THEN RAISE EXCEPTION 'invalid search' USING ERRCODE='22023'; END IF;
 RETURN jsonb_build_object('items',(SELECT coalesce(jsonb_agg(q.item ORDER BY q.name,q.id),'[]'::jsonb) FROM (
  SELECT p.id,p.display_name AS name,jsonb_build_object('id',p.id,'partyNumber',p.party_number,'displayName',p.display_name,
   'legalName',concat_ws(' ',p.first_name,p.middle_name,p.last_name),'blockedReason',public.manual_topup_block(p.id)) AS item
  FROM public.parties p
  WHERE EXISTS(SELECT 1 FROM public.party_roles r WHERE r.party_id=p.id AND r.role_code IN ('investor','manager') AND r.status='active')
   AND (strpos(lower(p.display_name),needle)>0 OR strpos(lower(p.party_number),needle)>0
    OR strpos(lower(concat_ws(' ',p.first_name,p.middle_name,p.last_name)),needle)>0)
  ORDER BY p.display_name,p.id LIMIT 20) q));
END $$;

-- The proof belongs to the party's records but only staff can read it.
CREATE FUNCTION public.manual_topup_upload_proof(p_actor uuid,p_party uuid,p_filename text,p_mime text,p_size bigint,p_hash text,p_storage text,p_key text) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE did uuid; vid uuid;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 IF NOT public.manual_bank_enabled() THEN RAISE EXCEPTION 'manual bank disabled' USING ERRCODE='55000'; END IF;
 IF public.manual_topup_block(p_party) IS NOT NULL THEN RAISE EXCEPTION '%',public.manual_topup_block(p_party) USING ERRCODE='23514'; END IF;
 IF p_mime IS NULL OR p_mime NOT IN ('application/pdf','image/jpeg','image/png') OR length(coalesce(p_filename,'')) NOT BETWEEN 1 AND 200
  OR p_size IS NULL OR p_size NOT BETWEEN 1 AND 5242880 OR coalesce(p_hash,'') !~ '^[0-9a-f]{64}$'
  OR length(btrim(coalesce(p_storage,'')))=0 OR length(btrim(coalesce(p_key,'')))=0 THEN RAISE EXCEPTION 'invalid evidence metadata' USING ERRCODE='22023'; END IF;
 INSERT INTO public.documents(owner_party_id,document_type,created_by) VALUES(p_party,'topup_proof',p_actor) RETURNING id INTO did;
 INSERT INTO public.document_versions(document_id,revision,original_filename,mime_type,size_bytes,sha256,storage_key,encryption_key_id,scan_status,uploaded_by)
 VALUES(did,1,p_filename,p_mime,p_size,p_hash,p_storage,p_key,'clean',p_actor) RETURNING id INTO vid;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES(p_actor,'user','document.upload','document_version',vid);
 RETURN jsonb_build_object('documentVersionId',vid);
END $$;

CREATE FUNCTION public.manual_topup_record(p_actor uuid,p_party uuid,p_amount bigint,p_account text,p_reference text,p_payer text,
 p_received date,p_proof uuid,p_key text,p_request text) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE t public.manual_topups%ROWTYPE; blocked text;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 PERFORM pg_advisory_xact_lock(hashtextextended('manual-topup:'||p_actor||':'||coalesce(p_key,''),0));
 SELECT * INTO t FROM public.manual_topups WHERE recorded_by=p_actor AND request_key=p_key;
 IF FOUND THEN
  IF t.party_id IS DISTINCT FROM p_party OR t.amount_cents IS DISTINCT FROM p_amount OR t.receiving_account_ref IS DISTINCT FROM p_account
   OR t.bank_reference IS DISTINCT FROM btrim(p_reference) OR t.payer_name IS DISTINCT FROM btrim(p_payer)
   OR t.received_on IS DISTINCT FROM p_received OR t.proof_document_version_id IS DISTINCT FROM p_proof
  THEN RAISE EXCEPTION 'idempotency conflict' USING ERRCODE='40001'; END IF;
  RETURN jsonb_build_object('id',t.id,'status',t.status,'version',t.version,'replayed',true);
 END IF;
 IF NOT public.manual_bank_enabled() THEN RAISE EXCEPTION 'manual bank disabled' USING ERRCODE='55000'; END IF;
 IF p_key IS NULL OR length(p_key) NOT BETWEEN 1 AND 100 OR p_amount IS NULL OR p_amount NOT BETWEEN 1 AND 100000000000
  OR length(btrim(coalesce(p_reference,''))) NOT BETWEEN 1 AND 200 OR length(btrim(coalesce(p_payer,''))) NOT BETWEEN 1 AND 200
  OR p_received IS NULL OR p_received>(now() AT TIME ZONE 'Asia/Dubai')::date THEN RAISE EXCEPTION 'invalid top-up' USING ERRCODE='22023'; END IF;
 blocked:=public.manual_topup_block(p_party);
 IF blocked IS NOT NULL THEN RAISE EXCEPTION '%',blocked USING ERRCODE='23514'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.sale_receiving_accounts WHERE account_ref=p_account AND is_active)
 THEN RAISE EXCEPTION 'invalid_receiving_account' USING ERRCODE='23514'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.document_versions v JOIN public.documents d ON d.id=v.document_id
  WHERE v.id=p_proof AND d.owner_party_id=p_party AND d.document_type='topup_proof' AND d.status='active' AND v.scan_status='clean'
   AND v.uploaded_by=p_actor) OR EXISTS(SELECT 1 FROM public.manual_topups WHERE proof_document_version_id=p_proof)
 THEN RAISE EXCEPTION 'invalid_topup_proof' USING ERRCODE='23514'; END IF;
 IF EXISTS(SELECT 1 FROM public.external_incoming_payment_claims WHERE account_namespace=p_account AND normalized_reference=lower(btrim(p_reference)))
 THEN RAISE EXCEPTION 'duplicate_bank_reference' USING ERRCODE='23505'; END IF;
 BEGIN
  INSERT INTO public.manual_topups(party_id,amount_cents,receiving_account_ref,bank_reference,payer_name,received_on,proof_document_version_id,request_key,recorded_by)
  VALUES(p_party,p_amount,p_account,btrim(p_reference),btrim(p_payer),p_received,p_proof,p_key,p_actor) RETURNING * INTO t;
 EXCEPTION WHEN unique_violation THEN RAISE EXCEPTION 'duplicate_bank_reference' USING ERRCODE='23505';
 END;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,request_id,details)
 VALUES(p_actor,'user','manual_topup.record','manual_topup',t.id,p_request,jsonb_build_object('amountCents',t.amount_cents::text));
 RETURN jsonb_build_object('id',t.id,'status',t.status,'version',t.version,'replayed',false);
END $$;

CREATE FUNCTION public.manual_topup_decide(p_actor uuid,p_id uuid,p_version integer,p_action text,p_reason text,p_request text) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE t public.manual_topups%ROWTYPE; blocked text; wallet uuid; external uuid; journal uuid; rid uuid; recipient uuid;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 IF p_action IS NULL OR p_action NOT IN ('approve','reject') OR p_version IS NULL OR p_version<1
  OR length(coalesce(p_reason,''))>1000 OR (p_action='reject' AND length(btrim(coalesce(p_reason,'')))=0)
 THEN RAISE EXCEPTION 'invalid decision' USING ERRCODE='22023'; END IF;
 SELECT * INTO t FROM public.manual_topups WHERE id=p_id FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF t.recorded_by=p_actor THEN RAISE EXCEPTION 'independent_approval_required' USING ERRCODE='42501'; END IF;
 -- A repeat of the decision this person already made changes nothing.
 IF t.status<>'pending' THEN
  IF t.decided_by=p_actor AND t.status=(CASE p_action WHEN 'approve' THEN 'approved' ELSE 'rejected' END) AND t.version=p_version+1
  THEN RETURN jsonb_build_object('id',t.id,'status',t.status,'version',t.version,'replayed',true); END IF;
  RAISE EXCEPTION 'stale top-up' USING ERRCODE='40001';
 END IF;
 IF NOT public.manual_bank_enabled() THEN RAISE EXCEPTION 'manual bank disabled' USING ERRCODE='55000'; END IF;
 IF t.version<>p_version THEN RAISE EXCEPTION 'stale top-up' USING ERRCODE='40001'; END IF;
 IF p_action='reject' THEN
  UPDATE public.manual_topups SET status='rejected',version=version+1,decided_by=p_actor,decided_at=now(),decision_reason=btrim(p_reason)
  WHERE id=t.id RETURNING * INTO t;
 ELSE
  IF t.amount_cents>=1000000 AND NOT public.common_is_owner(p_actor) THEN RAISE EXCEPTION 'owner_approval_required' USING ERRCODE='42501'; END IF;
  PERFORM 1 FROM public.parties WHERE id=t.party_id FOR UPDATE;
  blocked:=public.manual_topup_block(t.party_id);
  IF blocked IS NOT NULL THEN RAISE EXCEPTION '%',blocked USING ERRCODE='23514'; END IF;
  PERFORM 1 FROM public.sale_receiving_accounts WHERE account_ref=t.receiving_account_ref AND is_active FOR SHARE;
  IF NOT FOUND THEN RAISE EXCEPTION 'invalid_receiving_account' USING ERRCODE='23514'; END IF;
  -- A shipment receipt already held for reconciliation must not also become Wallet money.
  IF EXISTS(SELECT 1 FROM public.sale_payment_exception_verifications v JOIN public.shipment_receipt_requests e ON e.id=v.request_id
   WHERE e.receiving_account_ref=t.receiving_account_ref AND lower(btrim(e.external_reference))=lower(t.bank_reference))
  THEN RAISE EXCEPTION 'duplicate_bank_reference' USING ERRCODE='23505'; END IF;
  wallet:=public.ensure_party_wallet(t.party_id);
  SELECT id INTO STRICT external FROM public.ledger_accounts WHERE code='external:clearing' AND kind='external';
  journal:=public.ledger_post('wallet_topup','manual-topup:'||t.id,jsonb_build_array(
   jsonb_build_object('account_id',external,'amount_cents',(-t.amount_cents)::text),
   jsonb_build_object('account_id',wallet,'amount_cents',t.amount_cents::text)),t.id::text,NULL,p_actor);
  UPDATE public.manual_topups SET status='approved',version=version+1,decided_by=p_actor,decided_at=now(),
   decision_reason=nullif(btrim(coalesce(p_reason,'')),''),ledger_transaction_id=journal WHERE id=t.id RETURNING * INTO t;
  INSERT INTO public.payment_requests(party_id,provider_code,merchant_reference,amount_cents,status)
  VALUES(t.party_id,'manual_bank','manual_bank:'||t.id,t.amount_cents,'credited') RETURNING id INTO rid;
  -- The insert claims the bank reference; a second claim fails the whole approval.
  BEGIN
   INSERT INTO public.payment_transactions(payment_request_id,provider_code,provider_transaction_ref,amount_cents,status,ledger_transaction_id,confirmed_at,receiving_account_ref,verified_external_reference)
   VALUES(rid,'manual_bank',t.id::text,t.amount_cents,'credited',journal,now(),t.receiving_account_ref,t.bank_reference);
  EXCEPTION WHEN unique_violation THEN RAISE EXCEPTION 'duplicate_bank_reference' USING ERRCODE='23505';
  END;
  SELECT user_id INTO recipient FROM public.parties WHERE id=t.party_id;
  INSERT INTO public.notifications(recipient_user_id,channel,template_code,payload,dedupe_key,status,delivered_at)
  VALUES(recipient,'in_app','wallet.topup_credited',jsonb_build_object('entityId',t.id),'manual-topup:'||t.id,'delivered',now());
 END IF;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,request_id,details)
 VALUES(p_actor,'user','manual_topup.'||p_action,'manual_topup',t.id,p_request,jsonb_build_object('reason',t.decision_reason,'amountCents',t.amount_cents::text));
 RETURN jsonb_build_object('id',t.id,'status',t.status,'version',t.version,'replayed',false);
END $$;

CREATE FUNCTION public.manual_topup_item(t public.manual_topups) RETURNS jsonb
LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT jsonb_build_object('id',t.id,'partyNumber',p.party_number,'partyName',p.display_name,
  'amountCents',t.amount_cents::text,'receivingAccountRef',t.receiving_account_ref,'bankReference',t.bank_reference,
  'receivedOn',t.received_on,'status',t.status,'version',t.version,'recordedBy',t.recorded_by,'recordedAt',t.recorded_at)
 FROM public.parties p WHERE p.id=t.party_id $$;

CREATE FUNCTION public.manual_topup_list(p_actor uuid,p_status text,p_after uuid) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE items jsonb;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 IF p_status IS NULL OR p_status NOT IN ('pending','approved','rejected') THEN RAISE EXCEPTION 'invalid filter' USING ERRCODE='22023'; END IF;
 SELECT coalesce(jsonb_agg(public.manual_topup_item(q.t) ORDER BY (q.t).id),'[]'::jsonb) INTO items
 FROM (SELECT t FROM public.manual_topups t WHERE t.status=p_status AND (p_after IS NULL OR t.id>p_after) ORDER BY t.id LIMIT 51) q;
 RETURN jsonb_build_object('items',CASE WHEN jsonb_array_length(items)>50 THEN items-50 ELSE items END,
  'nextCursor',CASE WHEN jsonb_array_length(items)>50 THEN items->49->>'id' END);
END $$;

CREATE FUNCTION public.manual_topup_detail(p_actor uuid,p_id uuid) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE result jsonb;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 SELECT public.manual_topup_item(t)||jsonb_build_object(
   'partyLegalName',concat_ws(' ',p.first_name,p.middle_name,p.last_name),'payerName',t.payer_name,
   'proofMimeType',v.mime_type,'decidedAt',t.decided_at,'decisionReason',t.decision_reason,
   'recordedByYou',t.recorded_by=p_actor,
   'ownerApprovalRequired',t.amount_cents>=1000000,
   'canDecide',t.status='pending' AND t.recorded_by<>p_actor AND public.manual_bank_enabled(),
   'canApprove',t.status='pending' AND t.recorded_by<>p_actor AND public.manual_bank_enabled()
     AND (t.amount_cents<1000000 OR public.common_is_owner(p_actor)) AND public.manual_topup_block(t.party_id) IS NULL,
   'blockedReason',CASE WHEN t.status='pending' THEN public.manual_topup_block(t.party_id) END)
 INTO result FROM public.manual_topups t JOIN public.parties p ON p.id=t.party_id
 JOIN public.document_versions v ON v.id=t.proof_document_version_id WHERE t.id=p_id;
 IF result IS NULL THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 RETURN result;
END $$;

CREATE FUNCTION public.manual_topup_proof(p_actor uuid,p_id uuid,p_request text) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE result jsonb;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 SELECT jsonb_build_object('storage_key',v.storage_key,'encryption_key_id',v.encryption_key_id,'sha256',v.sha256,
   'mime_type',v.mime_type,'size_bytes',v.size_bytes::text)
 INTO result FROM public.manual_topups t JOIN public.document_versions v ON v.id=t.proof_document_version_id WHERE t.id=p_id;
 IF result IS NULL THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,request_id)
 VALUES(p_actor,'user','manual_topup.proof_download','manual_topup',p_id,p_request);
 RETURN result;
END $$;

REVOKE ALL ON FUNCTION public.manual_bank_enabled(),public.guard_manual_topup(),public.ledger_gate_payment(),public.manual_topup_block(uuid),
 public.manual_topup_options(uuid),public.manual_topup_parties(uuid,text),
 public.manual_topup_upload_proof(uuid,uuid,text,text,bigint,text,text,text),
 public.manual_topup_record(uuid,uuid,bigint,text,text,text,date,uuid,text,text),
 public.manual_topup_decide(uuid,uuid,integer,text,text,text),public.manual_topup_item(public.manual_topups),
 public.manual_topup_list(uuid,text,uuid),public.manual_topup_detail(uuid,uuid),public.manual_topup_proof(uuid,uuid,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.manual_topup_options(uuid),public.manual_topup_parties(uuid,text),
 public.manual_topup_upload_proof(uuid,uuid,text,text,bigint,text,text,text),
 public.manual_topup_record(uuid,uuid,bigint,text,text,text,date,uuid,text,text),
 public.manual_topup_decide(uuid,uuid,integer,text,text,text),public.manual_topup_list(uuid,text,uuid),
 public.manual_topup_detail(uuid,uuid),public.manual_topup_proof(uuid,uuid,text) TO shehnat_api_trade;
COMMIT;
