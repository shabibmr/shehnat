BEGIN;
-- MB-22 (ADR 0025): after approval, one staff member claims the Withdrawal,
-- sends the money and records the bank transfer; a different one confirms it.
-- Claiming blocks rejection, so the hold cannot be freed while money is moving. Confirmation moves the held amount out of
-- the ledger (paid) or back to the Wallet (failed). Both switches must be on.
CREATE TABLE public.withdrawal_payouts(
 withdrawal_id uuid PRIMARY KEY REFERENCES public.withdrawals(id),
 claimed_by uuid NOT NULL REFERENCES public.users(id),
 claimed_at timestamptz NOT NULL DEFAULT now(),
 bank_reference text CHECK(length(btrim(bank_reference)) BETWEEN 1 AND 200),
 sent_on date,
 proof_document_version_id uuid UNIQUE REFERENCES public.document_versions(id),
 sent_by uuid REFERENCES public.users(id),
 sent_at timestamptz,
 failure_reason text CHECK(failure_reason IS NULL OR length(btrim(failure_reason)) BETWEEN 1 AND 1000),
 failed_by uuid REFERENCES public.users(id),
 failed_at timestamptz,
 confirmed_by uuid REFERENCES public.users(id),
 confirmed_at timestamptz,
 CHECK((failed_by IS NULL)=(failed_at IS NULL) AND (failed_by IS NULL)=(failure_reason IS NULL)),
 CHECK((confirmed_by IS NULL)=(confirmed_at IS NULL)),
 CHECK(num_nulls(bank_reference,sent_on,proof_document_version_id,sent_by,sent_at) IN (0,5)),
 CHECK(sent_by IS NOT NULL OR (failed_by IS NULL AND confirmed_by IS NULL)),
 -- Whoever recorded the outcome being confirmed cannot confirm it.
 CHECK(confirmed_by IS NULL OR confirmed_by<>coalesce(failed_by,sent_by))
);
CREATE UNIQUE INDEX uq_withdrawal_payout_reference ON public.withdrawal_payouts(lower(btrim(bank_reference)));
ALTER TABLE public.withdrawal_payouts ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.withdrawal_payouts FROM PUBLIC;

CREATE FUNCTION public.guard_withdrawal_payout() RETURNS trigger
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 IF TG_OP='INSERT' THEN
  IF NEW.sent_by IS NOT NULL OR NEW.failed_by IS NOT NULL OR NEW.confirmed_by IS NOT NULL THEN RAISE EXCEPTION 'payout starts as a claim' USING ERRCODE='23514'; END IF;
  RETURN NEW;
 END IF;
 -- Only a claim with no transfer recorded can be released.
 IF TG_OP='DELETE' THEN
  IF OLD.sent_by IS NOT NULL THEN RAISE EXCEPTION 'recorded transfer cannot be removed' USING ERRCODE='23514'; END IF;
  RETURN OLD;
 END IF;
 IF OLD.confirmed_by IS NOT NULL OR NEW.withdrawal_id<>OLD.withdrawal_id THEN RAISE EXCEPTION 'confirmed payout immutable' USING ERRCODE='23514'; END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER guard_withdrawal_payout BEFORE INSERT OR UPDATE OR DELETE ON public.withdrawal_payouts FOR EACH ROW EXECUTE FUNCTION public.guard_withdrawal_payout();

-- 055 guard, extended with the payout states. Requests and approvals are unchanged.
CREATE OR REPLACE FUNCTION public.ledger_guard_withdrawal() RETURNS trigger
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE h public.fund_holds%ROWTYPE; p public.withdrawal_payouts%ROWTYPE;
BEGIN
 IF NEW.status NOT IN ('pending','review','approved','rejected','processing','paid','failed') OR NEW.provider_code IS NOT NULL OR NEW.provider_payout_ref IS NOT NULL THEN RAISE EXCEPTION 'external withdrawal payout disabled'; END IF;
 SELECT * INTO h FROM public.fund_holds WHERE id=NEW.fund_hold_id;
 IF h.party_id IS DISTINCT FROM NEW.party_id OR h.hold_type IS DISTINCT FROM 'withdrawal' OR h.amount_cents IS DISTINCT FROM NEW.amount_cents
  OR h.status IS DISTINCT FROM (CASE WHEN NEW.status IN ('rejected','failed') THEN 'released' WHEN NEW.status='paid' THEN 'consumed' ELSE 'held' END) THEN RAISE EXCEPTION 'withdrawal hold mismatch'; END IF;
 IF TG_OP='INSERT' THEN
  IF NEW.status<>'pending' OR NEW.finance_approved_by IS NOT NULL OR NEW.owner_approved_by IS NOT NULL THEN RAISE EXCEPTION 'invalid initial withdrawal'; END IF;
  IF NOT EXISTS(SELECT 1 FROM public.party_bank_accounts b WHERE b.id=NEW.bank_account_id AND b.party_id=NEW.party_id AND b.is_active AND b.verification_status='verified') THEN RAISE EXCEPTION 'withdrawal bank account not verified'; END IF;
  IF NOT EXISTS(SELECT 1 FROM public.parties pa JOIN public.users u ON u.id=pa.user_id WHERE pa.id=NEW.party_id AND u.id=NEW.requested_by AND u.status='active') THEN RAISE EXCEPTION 'withdrawal requester mismatch'; END IF;
 ELSE
  IF (to_jsonb(OLD)-'status'-'version'-'finance_approved_by'-'owner_approved_by'-'decision_reason') IS DISTINCT FROM (to_jsonb(NEW)-'status'-'version'-'finance_approved_by'-'owner_approved_by'-'decision_reason') OR NEW.version<>OLD.version+1 THEN RAISE EXCEPTION 'withdrawal identity immutable'; END IF;
  IF NOT ((OLD.status='pending' AND NEW.status IN ('review','approved','rejected')) OR (OLD.status='review' AND NEW.status IN ('approved','rejected'))
   OR (OLD.status='approved' AND NEW.status IN ('rejected','processing')) OR (OLD.status='processing' AND NEW.status IN ('processing','approved','paid','failed'))) THEN RAISE EXCEPTION 'invalid withdrawal transition'; END IF;
  IF OLD.finance_approved_by IS NOT NULL AND NEW.finance_approved_by IS DISTINCT FROM OLD.finance_approved_by THEN RAISE EXCEPTION 'finance decision immutable'; END IF;
  IF OLD.owner_approved_by IS NOT NULL AND NEW.owner_approved_by IS DISTINCT FROM OLD.owner_approved_by THEN RAISE EXCEPTION 'owner decision immutable'; END IF;
  IF OLD.status='processing' AND NEW.status='approved' AND EXISTS(SELECT 1 FROM public.withdrawal_payouts WHERE withdrawal_id=NEW.id)
  THEN RAISE EXCEPTION 'payout record mismatch'; END IF;
  IF NEW.status IN ('processing','paid','failed') THEN
   SELECT * INTO p FROM public.withdrawal_payouts WHERE withdrawal_id=NEW.id;
   IF NOT FOUND OR (NEW.status='paid' AND (p.confirmed_by IS NULL OR p.failed_by IS NOT NULL))
    OR (NEW.status='failed' AND (p.confirmed_by IS NULL OR p.failed_by IS NULL))
    OR (NEW.status='processing' AND p.confirmed_by IS NOT NULL) THEN RAISE EXCEPTION 'payout record mismatch'; END IF;
  END IF;
 END IF;
 IF NEW.status='approved' AND (NEW.finance_approved_by IS NULL OR (NEW.amount_cents>=1000000 AND (NEW.owner_approved_by IS NULL OR NEW.owner_approved_by=NEW.finance_approved_by))) THEN RAISE EXCEPTION 'independent approval required'; END IF;
 RETURN NEW;
END $$;

CREATE FUNCTION public.manual_payout_enabled() RETURNS boolean
LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT public.manual_bank_enabled() AND public.withdrawal_requests_enabled() $$;

-- Same destination and party conditions that 055 applies at approval.
CREATE FUNCTION public.withdrawal_payout_block(w public.withdrawals) RETURNS text
LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT CASE
  WHEN NOT EXISTS(SELECT 1 FROM public.party_bank_accounts b WHERE b.id=w.bank_account_id AND b.party_id=w.party_id
    AND b.version=w.bank_version AND b.is_active AND b.verification_status='verified') THEN 'destination_changed'
  WHEN NOT public.bank_party_eligible(w.party_id) THEN 'party_not_eligible'
  WHEN EXISTS(SELECT 1 FROM public.party_restrictions x WHERE x.party_id=w.party_id AND x.restriction_type IN ('withdrawal_block','wallet_hold')
    AND x.effective_from<=now() AND (x.effective_to IS NULL OR x.effective_to>now()) AND x.released_at IS NULL) THEN 'party_restricted'
  WHEN EXISTS(SELECT 1 FROM public.party_bank_accounts b WHERE b.id=w.bank_account_id AND public.bank_country_blocked(b.bank_country_id)) THEN 'bank_country_restricted'
 END $$;

CREATE FUNCTION public.withdrawal_payout_upload_proof(p_actor uuid,p_id uuid,p_filename text,p_mime text,p_size bigint,p_hash text,p_storage text,p_key text) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE party uuid; did uuid; vid uuid;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 IF NOT public.manual_payout_enabled() THEN RAISE EXCEPTION 'manual payout disabled' USING ERRCODE='55000'; END IF;
 SELECT party_id INTO party FROM public.withdrawals WHERE id=p_id AND status='processing';
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF p_mime IS NULL OR p_mime NOT IN ('application/pdf','image/jpeg','image/png') OR length(coalesce(p_filename,'')) NOT BETWEEN 1 AND 200
  OR p_size IS NULL OR p_size NOT BETWEEN 1 AND 5242880 OR coalesce(p_hash,'') !~ '^[0-9a-f]{64}$'
  OR length(btrim(coalesce(p_storage,'')))=0 OR length(btrim(coalesce(p_key,'')))=0 THEN RAISE EXCEPTION 'invalid evidence metadata' USING ERRCODE='22023'; END IF;
 INSERT INTO public.documents(owner_party_id,document_type,created_by) VALUES(party,'payout_proof',p_actor) RETURNING id INTO did;
 INSERT INTO public.document_versions(document_id,revision,original_filename,mime_type,size_bytes,sha256,storage_key,encryption_key_id,scan_status,uploaded_by)
 VALUES(did,1,p_filename,p_mime,p_size,p_hash,p_storage,p_key,'clean',p_actor) RETURNING id INTO vid;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES(p_actor,'user','document.upload','document_version',vid);
 RETURN jsonb_build_object('documentVersionId',vid);
END $$;

CREATE FUNCTION public.withdrawal_payout_command(p_actor uuid,p_id uuid,p_version integer,p_action text,p_reference text,p_sent_on date,
 p_proof uuid,p_reason text,p_request text) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE w public.withdrawals%ROWTYPE; p public.withdrawal_payouts%ROWTYPE; h public.fund_holds%ROWTYPE; has_payout boolean;
 blocked text; journal uuid; external uuid; recipient uuid; repeated boolean;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 IF p_action IS NULL OR p_action NOT IN ('claim','release','sent','failed','dismiss_failure','confirm') OR p_version IS NULL OR p_version<1
 THEN RAISE EXCEPTION 'invalid payout command' USING ERRCODE='22023'; END IF;
 SELECT * INTO w FROM public.withdrawals WHERE id=p_id FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 SELECT * INTO p FROM public.withdrawal_payouts WHERE withdrawal_id=w.id FOR UPDATE;
 has_payout:=FOUND;
 -- A repeat of the command this person already completed changes nothing.
 repeated:=has_payout AND w.version=p_version+1 AND coalesce(CASE p_action
   WHEN 'claim' THEN p.claimed_by=p_actor AND p.sent_by IS NULL
   WHEN 'sent' THEN p.sent_by=p_actor AND p.bank_reference=btrim(p_reference) AND p.sent_on=p_sent_on AND p.proof_document_version_id=p_proof
   WHEN 'failed' THEN p.failed_by=p_actor AND p.failure_reason=btrim(p_reason)
   WHEN 'confirm' THEN p.confirmed_by=p_actor END,false);
 IF repeated THEN RETURN jsonb_build_object('id',w.id,'status',w.status,'version',w.version,'replayed',true); END IF;
 IF NOT public.manual_payout_enabled() THEN RAISE EXCEPTION 'manual payout disabled' USING ERRCODE='55000'; END IF;
 IF w.version<>p_version THEN RAISE EXCEPTION 'stale withdrawal' USING ERRCODE='40001'; END IF;
 IF NOT coalesce(CASE p_action
   WHEN 'claim' THEN w.status='approved'
   WHEN 'release' THEN w.status='processing' AND p.sent_by IS NULL
   WHEN 'sent' THEN w.status='processing' AND p.failed_by IS NULL
   WHEN 'failed' THEN w.status='processing' AND p.sent_by IS NOT NULL AND p.failed_by IS NULL
   WHEN 'dismiss_failure' THEN w.status='processing' AND p.failed_by IS NOT NULL
   WHEN 'confirm' THEN w.status='processing' AND p.sent_by IS NOT NULL END,false)
 THEN RAISE EXCEPTION 'invalid withdrawal state' USING ERRCODE='40001'; END IF;

 IF p_action='claim' THEN
  blocked:=public.withdrawal_payout_block(w);
  IF blocked IS NOT NULL THEN RAISE EXCEPTION '%',blocked USING ERRCODE='23514'; END IF;
  INSERT INTO public.withdrawal_payouts(withdrawal_id,claimed_by) VALUES(w.id,p_actor);
  UPDATE public.withdrawals SET status='processing',version=version+1 WHERE id=w.id RETURNING * INTO w;
 ELSIF p_action='release' THEN
  IF p_actor<>p.claimed_by AND NOT public.common_is_owner(p_actor) THEN RAISE EXCEPTION 'payout_claimed_by_another' USING ERRCODE='42501'; END IF;
  IF length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 THEN RAISE EXCEPTION 'reason required' USING ERRCODE='22023'; END IF;
  DELETE FROM public.withdrawal_payouts WHERE withdrawal_id=w.id;
  UPDATE public.withdrawals SET status='approved',version=version+1 WHERE id=w.id RETURNING * INTO w;
 ELSIF p_action='sent' THEN
  -- Recording what already left the bank is never refused for eligibility;
  -- confirming it as paid still is.
  IF p_actor<>p.claimed_by THEN RAISE EXCEPTION 'payout_claimed_by_another' USING ERRCODE='42501'; END IF;
  IF length(btrim(coalesce(p_reference,''))) NOT BETWEEN 1 AND 200 OR p_sent_on IS NULL OR p_sent_on>(now() AT TIME ZONE 'Asia/Dubai')::date
  THEN RAISE EXCEPTION 'invalid payout' USING ERRCODE='22023'; END IF;
  IF NOT EXISTS(SELECT 1 FROM public.document_versions v JOIN public.documents d ON d.id=v.document_id
   WHERE v.id=p_proof AND d.owner_party_id=w.party_id AND d.document_type='payout_proof' AND d.status='active' AND v.scan_status='clean'
    AND (v.uploaded_by=p_actor OR v.id=p.proof_document_version_id))
   OR EXISTS(SELECT 1 FROM public.withdrawal_payouts x WHERE x.proof_document_version_id=p_proof AND x.withdrawal_id<>w.id)
  THEN RAISE EXCEPTION 'invalid_payout_proof' USING ERRCODE='23514'; END IF;
  BEGIN
   UPDATE public.withdrawal_payouts SET bank_reference=btrim(p_reference),sent_on=p_sent_on,
    proof_document_version_id=p_proof,sent_by=p_actor,sent_at=now() WHERE withdrawal_id=w.id;
  EXCEPTION WHEN unique_violation THEN RAISE EXCEPTION 'duplicate_bank_reference' USING ERRCODE='23505';
  END;
  UPDATE public.withdrawals SET version=version+1 WHERE id=w.id RETURNING * INTO w;
 ELSIF p_action='failed' THEN
  IF length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 THEN RAISE EXCEPTION 'reason required' USING ERRCODE='22023'; END IF;
  UPDATE public.withdrawal_payouts SET failure_reason=btrim(p_reason),failed_by=p_actor,failed_at=now() WHERE withdrawal_id=w.id;
  UPDATE public.withdrawals SET version=version+1 WHERE id=w.id RETURNING * INTO w;
 ELSIF p_action='dismiss_failure' THEN
  IF p.failed_by=p_actor THEN RAISE EXCEPTION 'independent_approval_required' USING ERRCODE='42501'; END IF;
  IF length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 THEN RAISE EXCEPTION 'reason required' USING ERRCODE='22023'; END IF;
  UPDATE public.withdrawal_payouts SET failure_reason=NULL,failed_by=NULL,failed_at=NULL WHERE withdrawal_id=w.id;
  UPDATE public.withdrawals SET version=version+1 WHERE id=w.id RETURNING * INTO w;
 ELSE
  IF p_actor=coalesce(p.failed_by,p.sent_by) THEN RAISE EXCEPTION 'independent_approval_required' USING ERRCODE='42501'; END IF;
  SELECT * INTO h FROM public.fund_holds WHERE id=w.fund_hold_id FOR UPDATE;
  IF p.failed_by IS NULL THEN
   blocked:=public.withdrawal_payout_block(w);
   IF blocked IS NOT NULL THEN RAISE EXCEPTION '%',blocked USING ERRCODE='23514'; END IF;
   SELECT id INTO STRICT external FROM public.ledger_accounts WHERE code='external:clearing' AND kind='external';
   journal:=public.ledger_post('withdrawal_payout','withdrawal-payout:'||w.id,jsonb_build_array(
    jsonb_build_object('account_id',h.hold_account_id,'amount_cents',(-h.amount_cents)::text),
    jsonb_build_object('account_id',external,'amount_cents',h.amount_cents::text)),w.id::text,NULL,p_actor);
  ELSE
   journal:=public.ledger_post('withdrawal_release','withdrawal-release:'||w.id,jsonb_build_array(
    jsonb_build_object('account_id',h.hold_account_id,'amount_cents',(-h.amount_cents)::text),
    jsonb_build_object('account_id',h.wallet_account_id,'amount_cents',h.amount_cents::text)),w.id::text,p.failure_reason,p_actor,h.hold_transaction_id);
  END IF;
  UPDATE public.fund_holds SET status=CASE WHEN p.failed_by IS NULL THEN 'consumed' ELSE 'released' END,resolution_transaction_id=journal,resolved_at=now() WHERE id=h.id;
  UPDATE public.withdrawal_payouts SET confirmed_by=p_actor,confirmed_at=now() WHERE withdrawal_id=w.id;
  UPDATE public.withdrawals SET status=CASE WHEN p.failed_by IS NULL THEN 'paid' ELSE 'failed' END,version=version+1 WHERE id=w.id RETURNING * INTO w;
  SELECT user_id INTO recipient FROM public.parties WHERE id=w.party_id;
  INSERT INTO public.notifications(recipient_user_id,channel,template_code,payload,dedupe_key,status,delivered_at)
  VALUES(recipient,'in_app','withdrawal.'||w.status,jsonb_build_object('entityId',w.id),'withdrawal-payout:'||w.id,'delivered',now());
 END IF;
 -- The audit keeps every version of the sent details and any failure report.
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,request_id,details)
 VALUES(p_actor,'user','withdrawal.payout_'||p_action,'withdrawal',w.id,p_request,
  jsonb_strip_nulls(jsonb_build_object('version',w.version,'bankReference',btrim(p_reference),'sentOn',p_sent_on,'reason',btrim(p_reason))));
 RETURN jsonb_build_object('id',w.id,'status',w.status,'version',w.version,'replayed',false);
END $$;

CREATE FUNCTION public.withdrawal_payout_detail(p_actor uuid,p_id uuid) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE w public.withdrawals%ROWTYPE; p public.withdrawal_payouts%ROWTYPE; party public.parties%ROWTYPE; on_ boolean; blocked text; mime text;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 SELECT * INTO w FROM public.withdrawals WHERE id=p_id;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 SELECT * INTO p FROM public.withdrawal_payouts WHERE withdrawal_id=w.id;
 SELECT * INTO party FROM public.parties WHERE id=w.party_id;
 SELECT mime_type INTO mime FROM public.document_versions WHERE id=p.proof_document_version_id;
 on_:=public.manual_payout_enabled();
 IF w.status IN ('approved','processing') THEN blocked:=public.withdrawal_payout_block(w); END IF;
 RETURN jsonb_build_object('id',w.id,'status',w.status,'version',w.version,'amountCents',w.amount_cents::text,'enabled',on_,
  'partyNumber',party.party_number,'partyName',party.display_name,'partyLegalName',concat_ws(' ',party.first_name,party.middle_name,party.last_name),
  'bankAccountId',w.bank_account_id,'bankName',w.bank_name_snapshot,'lastFour',w.bank_last_four_snapshot,'blockedReason',blocked,
  'bankReference',p.bank_reference,'sentOn',p.sent_on,'sentAt',p.sent_at,'sentByYou',coalesce(p.sent_by=p_actor,false),'claimedAt',p.claimed_at,'claimedByYou',coalesce(p.claimed_by=p_actor,false),'proofMimeType',mime,
  'failureReason',p.failure_reason,'failedByYou',coalesce(p.failed_by=p_actor,false),'confirmedAt',p.confirmed_at,
  'canClaim',on_ AND w.status='approved' AND blocked IS NULL,
  'canRelease',on_ AND w.status='processing' AND p.sent_by IS NULL AND coalesce(p.claimed_by=p_actor OR public.common_is_owner(p_actor),false),
  'canRecordSent',on_ AND w.status='processing' AND p.failed_by IS NULL AND coalesce(p.claimed_by=p_actor,false),
  'canRecordFailure',on_ AND w.status='processing' AND p.sent_by IS NOT NULL AND p.failed_by IS NULL,
  'canDismissFailure',on_ AND w.status='processing' AND coalesce(p.failed_by<>p_actor,false),
  'canConfirm',on_ AND w.status='processing' AND coalesce(p_actor<>coalesce(p.failed_by,p.sent_by),false) AND (p.failed_by IS NOT NULL OR blocked IS NULL));
END $$;

CREATE FUNCTION public.withdrawal_payout_proof(p_actor uuid,p_id uuid,p_request text) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE result jsonb;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 SELECT jsonb_build_object('storage_key',v.storage_key,'encryption_key_id',v.encryption_key_id,'sha256',v.sha256,
   'mime_type',v.mime_type,'size_bytes',v.size_bytes::text)
 INTO result FROM public.withdrawal_payouts p JOIN public.document_versions v ON v.id=p.proof_document_version_id WHERE p.withdrawal_id=p_id;
 IF result IS NULL THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,request_id)
 VALUES(p_actor,'user','withdrawal.proof_download','withdrawal',p_id,p_request);
 RETURN result;
END $$;

REVOKE ALL ON FUNCTION public.guard_withdrawal_payout(),public.manual_payout_enabled(),public.withdrawal_payout_block(public.withdrawals),
 public.withdrawal_payout_upload_proof(uuid,uuid,text,text,bigint,text,text,text),
 public.withdrawal_payout_command(uuid,uuid,integer,text,text,date,uuid,text,text),
 public.withdrawal_payout_detail(uuid,uuid),public.withdrawal_payout_proof(uuid,uuid,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.withdrawal_payout_upload_proof(uuid,uuid,text,text,bigint,text,text,text),
 public.withdrawal_payout_command(uuid,uuid,integer,text,text,date,uuid,text,text),
 public.withdrawal_payout_detail(uuid,uuid),public.withdrawal_payout_proof(uuid,uuid,text) TO shehnat_api_trade;
COMMIT;
