BEGIN;
-- Issue #136: only the owner dismisses a failure report, and bank data leaves the audit.
-- 'sent' can be recorded again, so every version is kept before the audit stops holding it.
CREATE TABLE public.withdrawal_payout_history(
 id uuid PRIMARY KEY DEFAULT uuidv7(),
 withdrawal_id uuid NOT NULL REFERENCES public.withdrawals(id),
 bank_reference text NOT NULL,
 sent_on date NOT NULL,
 proof_document_version_id uuid NOT NULL REFERENCES public.document_versions(id),
 sent_by uuid NOT NULL REFERENCES public.users(id),
 sent_at timestamptz NOT NULL
);
CREATE INDEX ix_withdrawal_payout_history ON public.withdrawal_payout_history(withdrawal_id,id);
ALTER TABLE public.withdrawal_payout_history ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.withdrawal_payout_history FROM PUBLIC;
CREATE TRIGGER immutable_withdrawal_payout_history BEFORE UPDATE OR DELETE ON public.withdrawal_payout_history FOR EACH ROW EXECUTE FUNCTION public.common_reject_mutation();
INSERT INTO public.withdrawal_payout_history(withdrawal_id,bank_reference,sent_on,proof_document_version_id,sent_by,sent_at)
 SELECT withdrawal_id,bank_reference,sent_on,proof_document_version_id,sent_by,sent_at FROM public.withdrawal_payouts WHERE sent_by IS NOT NULL;
CREATE FUNCTION public.record_withdrawal_payout_history() RETURNS trigger
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 IF NEW.sent_by IS NOT NULL AND (NEW.bank_reference,NEW.sent_on,NEW.proof_document_version_id,NEW.sent_by)
  IS DISTINCT FROM (OLD.bank_reference,OLD.sent_on,OLD.proof_document_version_id,OLD.sent_by) THEN
  INSERT INTO public.withdrawal_payout_history(withdrawal_id,bank_reference,sent_on,proof_document_version_id,sent_by,sent_at)
  VALUES(NEW.withdrawal_id,NEW.bank_reference,NEW.sent_on,NEW.proof_document_version_id,NEW.sent_by,NEW.sent_at);
 END IF;
 RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION public.record_withdrawal_payout_history() FROM PUBLIC;
CREATE TRIGGER record_withdrawal_payout_history AFTER UPDATE ON public.withdrawal_payouts FOR EACH ROW EXECUTE FUNCTION public.record_withdrawal_payout_history();
-- Gives the audit something other than the account reference to point at.
ALTER TABLE public.sale_receiving_accounts ADD COLUMN id uuid NOT NULL DEFAULT uuidv7() UNIQUE;
CREATE OR REPLACE FUNCTION public.withdrawal_payout_command(p_actor uuid,p_id uuid,p_version integer,p_action text,p_reference text,p_sent_on date,
 p_proof uuid,p_reason text,p_request text) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE w public.withdrawals%ROWTYPE; p public.withdrawal_payouts%ROWTYPE; h public.fund_holds%ROWTYPE; has_payout boolean;
 blocked text; journal uuid; external uuid; repeated boolean;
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
  -- For a report made in error. The owner may dismiss their own, so a sole owner is not stuck.
  IF NOT public.common_is_owner(p_actor) THEN RAISE EXCEPTION 'owner_required' USING ERRCODE='42501'; END IF;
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
 END IF;
 -- Bank details stay on the payout and its history; the audit identifies the Withdrawal.
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,request_id,details)
 VALUES(p_actor,'user','withdrawal.payout_'||p_action,'withdrawal',w.id,p_request,
  jsonb_strip_nulls(jsonb_build_object('version',w.version,'amountCents',w.amount_cents::text,'reason',btrim(p_reason))));
 RETURN jsonb_build_object('id',w.id,'status',w.status,'version',w.version,'replayed',false);
END $$;
CREATE OR REPLACE FUNCTION public.withdrawal_payout_detail(p_actor uuid,p_id uuid) RETURNS jsonb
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
  'canDismissFailure',on_ AND w.status='processing' AND p.failed_by IS NOT NULL AND public.common_is_owner(p_actor),
  'canConfirm',on_ AND w.status='processing' AND coalesce(p_actor<>coalesce(p.failed_by,p.sent_by),false) AND (p.failed_by IS NOT NULL OR blocked IS NULL));
END $$;
CREATE OR REPLACE FUNCTION public.operator_receiving_account(p_owner uuid,p_ref text,p_active boolean,p_reason text) RETURNS jsonb
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE ref text:=btrim(coalesce(p_ref,'')); account uuid;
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
 SELECT id INTO STRICT account FROM public.sale_receiving_accounts WHERE account_ref=ref;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details)
 VALUES(p_owner,'user',CASE WHEN p_active THEN 'receiving_account.register' ELSE 'receiving_account.deactivate' END,
  'receiving_account',account,jsonb_build_object('reason',btrim(p_reason)));
 RETURN jsonb_build_object('accountRef',ref,'active',p_active);
END $$;
COMMIT;
