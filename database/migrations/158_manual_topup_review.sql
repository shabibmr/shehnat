BEGIN;
-- Issue #136: a re-credited bank reference is registered, and an approver confirms the payer.
-- Claims are immutable with one row per account and reference, so a later credit of a
-- reversed reference is recorded beside the original claim.
CREATE TABLE public.external_incoming_payment_recredits(
 source_id uuid PRIMARY KEY REFERENCES public.payment_transactions(id),
 journal_id uuid NOT NULL UNIQUE REFERENCES public.ledger_transactions(id),
 account_namespace text NOT NULL,
 normalized_reference text NOT NULL,
 created_at timestamptz NOT NULL DEFAULT now(),
 FOREIGN KEY(account_namespace,normalized_reference) REFERENCES public.external_incoming_payment_claims
);
CREATE INDEX ix_incoming_recredit_reference ON public.external_incoming_payment_recredits(account_namespace,normalized_reference);
ALTER TABLE public.external_incoming_payment_recredits ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.external_incoming_payment_recredits FROM PUBLIC;
CREATE TRIGGER immutable_incoming_payment_recredit BEFORE UPDATE OR DELETE ON public.external_incoming_payment_recredits FOR EACH ROW EXECUTE FUNCTION public.common_reject_mutation();
-- Re-credits posted before this migration.
INSERT INTO public.external_incoming_payment_recredits(source_id,journal_id,account_namespace,normalized_reference)
 SELECT p.id,p.ledger_transaction_id,p.receiving_account_ref,lower(btrim(p.verified_external_reference)) FROM public.payment_transactions p
 WHERE p.provider_code='manual_bank' AND p.status='credited'
  AND NOT EXISTS(SELECT 1 FROM public.external_incoming_payment_claims c WHERE c.source_kind='wallet_topup' AND c.source_id=p.id);
CREATE OR REPLACE FUNCTION public.claim_wallet_incoming_payment() RETURNS trigger LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $claims$
BEGIN
 IF TG_OP='UPDATE' AND OLD.status='credited' THEN
 IF NEW.provider_code IS DISTINCT FROM OLD.provider_code OR NEW.provider_transaction_ref IS DISTINCT FROM OLD.provider_transaction_ref OR NEW.receiving_account_ref IS DISTINCT FROM OLD.receiving_account_ref OR NEW.verified_external_reference IS DISTINCT FROM OLD.verified_external_reference OR NEW.ledger_transaction_id IS DISTINCT FROM OLD.ledger_transaction_id OR NEW.status IS DISTINCT FROM OLD.status THEN RAISE EXCEPTION 'credited payment identity immutable'; END IF;
 RETURN NEW;
 END IF;
 IF NEW.status='credited' THEN
 IF NEW.receiving_account_ref IS NULL OR length(btrim(coalesce(NEW.verified_external_reference,''))) NOT BETWEEN 1 AND 200 OR NOT EXISTS(SELECT 1 FROM public.sale_receiving_accounts WHERE account_ref=NEW.receiving_account_ref AND is_active) THEN
 RAISE EXCEPTION 'verified common incoming payment identity required' USING ERRCODE='23514';
 END IF;
  IF NEW.provider_code='manual_bank' AND public.manual_topup_claim_released(NEW.receiving_account_ref,NEW.verified_external_reference) THEN
 INSERT INTO public.external_incoming_payment_recredits(source_id,journal_id,account_namespace,normalized_reference)
 VALUES(NEW.id,NEW.ledger_transaction_id,NEW.receiving_account_ref,lower(btrim(NEW.verified_external_reference)));
  ELSE
 INSERT INTO public.external_incoming_payment_claims VALUES(NEW.receiving_account_ref,lower(btrim(NEW.verified_external_reference)),'wallet_topup',NEW.id,NEW.ledger_transaction_id);
  END IF;
 END IF;
 RETURN NEW;
END $claims$;
-- Entries approved before this migration keep false: nobody was asked.
ALTER TABLE public.manual_topups ADD COLUMN payer_name_confirmed boolean NOT NULL DEFAULT false
 CHECK(NOT payer_name_confirmed OR status='approved');
CREATE OR REPLACE FUNCTION public.guard_manual_topup() RETURNS trigger
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 IF TG_OP='INSERT' THEN
  IF NEW.status<>'pending' OR NEW.reversed_at IS NOT NULL THEN RAISE EXCEPTION 'manual top-up starts pending' USING ERRCODE='23514'; END IF;
  RETURN NEW;
 END IF;
 IF OLD.status='approved' THEN
  IF OLD.reversed_at IS NOT NULL OR NEW.reversed_at IS NULL OR NEW.version<>OLD.version+1
   OR (to_jsonb(OLD)-'version'-'reversed_at')<>(to_jsonb(NEW)-'version'-'reversed_at')
   OR NOT EXISTS(SELECT 1 FROM public.manual_topup_reversals r WHERE r.topup_id=NEW.id AND r.status='approved')
  THEN RAISE EXCEPTION 'manual top-up immutable' USING ERRCODE='23514'; END IF;
  RETURN NEW;
 END IF;
 IF NEW.status='approved' AND OLD.status='pending' AND NOT NEW.payer_name_confirmed
 THEN RAISE EXCEPTION 'payer_confirmation_required' USING ERRCODE='23514'; END IF;
 IF OLD.status<>'pending' OR NEW.status NOT IN ('approved','rejected') OR NEW.version<>OLD.version+1 OR NEW.reversed_at IS NOT NULL
  OR (to_jsonb(OLD)-'status'-'version'-'decided_by'-'decided_at'-'decision_reason'-'ledger_transaction_id'-'payer_name_confirmed')
   <>(to_jsonb(NEW)-'status'-'version'-'decided_by'-'decided_at'-'decision_reason'-'ledger_transaction_id'-'payer_name_confirmed')
 THEN RAISE EXCEPTION 'manual top-up immutable' USING ERRCODE='23514'; END IF;
 RETURN NEW;
END $$;
-- The form without the confirmation must not remain callable.
DROP FUNCTION public.manual_topup_decide(uuid,uuid,integer,text,text,text);
CREATE FUNCTION public.manual_topup_decide(p_actor uuid,p_id uuid,p_version integer,p_action text,p_reason text,p_request text,p_payer_confirmed boolean) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE t public.manual_topups%ROWTYPE; blocked text; wallet uuid; external uuid; journal uuid; rid uuid;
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
  IF p_payer_confirmed IS NOT TRUE THEN RAISE EXCEPTION 'payer_confirmation_required' USING ERRCODE='23514'; END IF;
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
   decision_reason=nullif(btrim(coalesce(p_reason,'')),''),ledger_transaction_id=journal,payer_name_confirmed=true WHERE id=t.id RETURNING * INTO t;
  INSERT INTO public.payment_requests(party_id,provider_code,merchant_reference,amount_cents,status)
  VALUES(t.party_id,'manual_bank','manual_bank:'||t.id,t.amount_cents,'credited') RETURNING id INTO rid;
  -- The insert claims the bank reference; a second claim fails the whole approval.
  BEGIN
   INSERT INTO public.payment_transactions(payment_request_id,provider_code,provider_transaction_ref,amount_cents,status,ledger_transaction_id,confirmed_at,receiving_account_ref,verified_external_reference)
   VALUES(rid,'manual_bank',t.id::text,t.amount_cents,'credited',journal,now(),t.receiving_account_ref,t.bank_reference);
  EXCEPTION WHEN unique_violation THEN RAISE EXCEPTION 'duplicate_bank_reference' USING ERRCODE='23505';
  END;
 END IF;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,request_id,details)
 VALUES(p_actor,'user','manual_topup.'||p_action,'manual_topup',t.id,p_request,jsonb_build_object('reason',t.decision_reason,'amountCents',t.amount_cents::text));
 RETURN jsonb_build_object('id',t.id,'status',t.status,'version',t.version,'replayed',false);
END $$;
CREATE OR REPLACE FUNCTION public.manual_topup_detail(p_actor uuid,p_id uuid) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE result jsonb;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 SELECT public.manual_topup_item(t)||jsonb_build_object(
   'partyLegalName',concat_ws(' ',p.first_name,p.middle_name,p.last_name),'payerName',t.payer_name,'payerNameConfirmed',t.payer_name_confirmed,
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
CREATE OR REPLACE FUNCTION public.manual_topup_reversal_decide(p_actor uuid,p_id uuid,p_version integer,p_action text,p_reason text,p_request text) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE r public.manual_topup_reversals%ROWTYPE; t public.manual_topups%ROWTYPE; wallet uuid; external uuid; journal uuid;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 IF p_action IS NULL OR p_action NOT IN ('approve','reject') OR p_version IS NULL OR p_version<1
  OR length(coalesce(p_reason,''))>1000 OR (p_action='reject' AND length(btrim(coalesce(p_reason,'')))=0)
 THEN RAISE EXCEPTION 'invalid decision' USING ERRCODE='22023'; END IF;
 SELECT * INTO r FROM public.manual_topup_reversals WHERE id=p_id FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF r.requested_by=p_actor THEN RAISE EXCEPTION 'independent_approval_required' USING ERRCODE='42501'; END IF;
 IF r.status<>'pending' THEN
  IF r.decided_by=p_actor AND r.status=(CASE p_action WHEN 'approve' THEN 'approved' ELSE 'rejected' END) AND r.version=p_version+1
  THEN RETURN jsonb_build_object('id',r.id,'status',r.status,'version',r.version,'replayed',true); END IF;
  RAISE EXCEPTION 'stale reversal' USING ERRCODE='40001';
 END IF;
 IF NOT public.manual_bank_enabled() THEN RAISE EXCEPTION 'manual bank disabled' USING ERRCODE='55000'; END IF;
 IF r.version<>p_version THEN RAISE EXCEPTION 'stale reversal' USING ERRCODE='40001'; END IF;
 SELECT * INTO t FROM public.manual_topups WHERE id=r.topup_id FOR UPDATE;
 IF p_action='reject' THEN
  UPDATE public.manual_topup_reversals SET status='rejected',version=version+1,decided_by=p_actor,decided_at=now(),decision_reason=btrim(p_reason)
  WHERE id=r.id RETURNING * INTO r;
 ELSE
  IF t.amount_cents>=1000000 AND NOT public.common_is_owner(p_actor) THEN RAISE EXCEPTION 'owner_approval_required' USING ERRCODE='42501'; END IF;
  wallet:=public.ensure_party_wallet(t.party_id);
  PERFORM 1 FROM public.ledger_accounts WHERE id=wallet FOR UPDATE;
  -- Money already spent or held is not recovered by anyone: a Wallet never goes negative.
  -- The reversal stays pending and the reversal list marks it for the owner.
  IF public.manual_topup_wallet_balance(t.party_id)<t.amount_cents THEN RAISE EXCEPTION 'insufficient_wallet_funds' USING ERRCODE='23514'; END IF;
  SELECT id INTO STRICT external FROM public.ledger_accounts WHERE code='external:clearing' AND kind='external';
  journal:=public.ledger_post('wallet_topup_reversal','manual-topup-reversal:'||r.id,jsonb_build_array(
   jsonb_build_object('account_id',wallet,'amount_cents',(-t.amount_cents)::text),
   jsonb_build_object('account_id',external,'amount_cents',t.amount_cents::text)),t.id::text,r.reason,p_actor,t.ledger_transaction_id);
  UPDATE public.manual_topup_reversals SET status='approved',version=version+1,decided_by=p_actor,decided_at=now(),
   decision_reason=nullif(btrim(coalesce(p_reason,'')),''),ledger_transaction_id=journal WHERE id=r.id RETURNING * INTO r;
  UPDATE public.manual_topups SET reversed_at=now(),version=version+1 WHERE id=t.id;
 END IF;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,request_id,details)
 VALUES(p_actor,'user','manual_topup.reversal_'||p_action,'manual_topup',t.id,p_request,jsonb_build_object('reason',r.decision_reason,'amountCents',t.amount_cents::text));
 RETURN jsonb_build_object('id',r.id,'status',r.status,'version',r.version,'replayed',false);
END $$;
CREATE OR REPLACE FUNCTION public.manual_topup_reversal_list(p_actor uuid) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 RETURN jsonb_build_object('items',(SELECT coalesce(jsonb_agg(q.item ORDER BY q.id),'[]'::jsonb) FROM (
  SELECT r.id,jsonb_build_object('id',r.id,'topupId',t.id,'partyName',p.display_name,'partyNumber',p.party_number,
   'amountCents',t.amount_cents::text,'bankReference',t.bank_reference,'requestedByYou',r.requested_by=p_actor,
   'insufficientFunds',public.manual_topup_wallet_balance(t.party_id)<t.amount_cents) AS item
  FROM public.manual_topup_reversals r JOIN public.manual_topups t ON t.id=r.topup_id JOIN public.parties p ON p.id=t.party_id
  WHERE r.status='pending' ORDER BY r.id LIMIT 100) q));
END $$;
REVOKE ALL ON FUNCTION public.manual_topup_decide(uuid,uuid,integer,text,text,text,boolean) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.manual_topup_decide(uuid,uuid,integer,text,text,text,boolean) TO shehnat_api_trade;
COMMIT;
