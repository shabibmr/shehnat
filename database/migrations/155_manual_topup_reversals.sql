BEGIN;
-- MB-23 (ADR 0025): a posted Top-up is never edited. One staff member asks for
-- its reversal and a different one approves. The bank reference stays claimed
-- but may be recorded again, so a wrong credit can be redone correctly.
ALTER TABLE public.manual_topups ADD COLUMN reversed_at timestamptz CHECK(reversed_at IS NULL OR status='approved');
DROP INDEX public.uq_manual_topup_reference;
CREATE UNIQUE INDEX uq_manual_topup_reference ON public.manual_topups(receiving_account_ref,lower(btrim(bank_reference))) WHERE status<>'rejected' AND reversed_at IS NULL;

CREATE TABLE public.manual_topup_reversals(
 id uuid PRIMARY KEY DEFAULT uuidv7(),
 topup_id uuid NOT NULL REFERENCES public.manual_topups(id),
 reason text NOT NULL CHECK(length(btrim(reason)) BETWEEN 1 AND 1000),
 status text NOT NULL DEFAULT 'pending' CHECK(status IN ('pending','approved','rejected')),
 version integer NOT NULL DEFAULT 1 CHECK(version>0),
 requested_by uuid NOT NULL REFERENCES public.users(id),
 requested_at timestamptz NOT NULL DEFAULT now(),
 decided_by uuid REFERENCES public.users(id),
 decided_at timestamptz,
 decision_reason text,
 ledger_transaction_id uuid UNIQUE REFERENCES public.ledger_transactions(id),
 CHECK(decided_by IS NULL OR decided_by<>requested_by),
 CHECK((status='pending')=(decided_by IS NULL AND decided_at IS NULL)),
 CHECK((status='approved')=(ledger_transaction_id IS NOT NULL))
);
CREATE UNIQUE INDEX uq_manual_topup_reversal_open ON public.manual_topup_reversals(topup_id) WHERE status<>'rejected';
ALTER TABLE public.manual_topup_reversals ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.manual_topup_reversals FROM PUBLIC;

CREATE FUNCTION public.guard_manual_topup_reversal() RETURNS trigger
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 IF TG_OP='INSERT' THEN
  IF NEW.status<>'pending' THEN RAISE EXCEPTION 'reversal starts pending' USING ERRCODE='23514'; END IF;
  RETURN NEW;
 END IF;
 IF OLD.status<>'pending' OR NEW.status NOT IN ('approved','rejected') OR NEW.version<>OLD.version+1
  OR (NEW.topup_id,NEW.reason,NEW.requested_by,NEW.requested_at) IS DISTINCT FROM (OLD.topup_id,OLD.reason,OLD.requested_by,OLD.requested_at)
 THEN RAISE EXCEPTION 'manual top-up reversal immutable' USING ERRCODE='23514'; END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER guard_manual_topup_reversal BEFORE INSERT OR UPDATE ON public.manual_topup_reversals FOR EACH ROW EXECUTE FUNCTION public.guard_manual_topup_reversal();
CREATE TRIGGER immutable_manual_topup_reversal_delete BEFORE DELETE ON public.manual_topup_reversals FOR EACH ROW EXECUTE FUNCTION public.common_reject_mutation();

-- 153 guard, plus the single change allowed after approval: marking it reversed.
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
 IF OLD.status<>'pending' OR NEW.status NOT IN ('approved','rejected') OR NEW.version<>OLD.version+1 OR NEW.reversed_at IS NOT NULL
  OR (to_jsonb(OLD)-'status'-'version'-'decided_by'-'decided_at'-'decision_reason'-'ledger_transaction_id')
   <>(to_jsonb(NEW)-'status'-'version'-'decided_by'-'decided_at'-'decision_reason'-'ledger_transaction_id')
 THEN RAISE EXCEPTION 'manual top-up immutable' USING ERRCODE='23514'; END IF;
 RETURN NEW;
END $$;

-- A claim left by reversed Top-ups only does not block recording the transfer again.
CREATE FUNCTION public.manual_topup_claim_released(p_account text,p_reference text) RETURNS boolean
LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT EXISTS(SELECT 1 FROM public.external_incoming_payment_claims c
  JOIN public.payment_transactions pt ON pt.id=c.source_id AND pt.provider_code='manual_bank'
  JOIN public.manual_topups t ON t.id::text=pt.provider_transaction_ref
  WHERE c.account_namespace=p_account AND c.normalized_reference=lower(btrim(p_reference))
   AND c.source_kind='wallet_topup' AND t.reversed_at IS NOT NULL) $$;
CREATE FUNCTION public.manual_topup_reference_taken(p_account text,p_reference text) RETURNS boolean
LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT EXISTS(SELECT 1 FROM public.external_incoming_payment_claims c
   WHERE c.account_namespace=p_account AND c.normalized_reference=lower(btrim(p_reference)))
  AND NOT public.manual_topup_claim_released(p_account,p_reference) $$;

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
  IF NOT (NEW.provider_code='manual_bank' AND public.manual_topup_claim_released(NEW.receiving_account_ref,NEW.verified_external_reference)) THEN
 INSERT INTO public.external_incoming_payment_claims VALUES(NEW.receiving_account_ref,lower(btrim(NEW.verified_external_reference)),'wallet_topup',NEW.id,NEW.ledger_transaction_id);
  END IF;
 END IF;
 RETURN NEW;
END $claims$;

CREATE OR REPLACE FUNCTION public.manual_topup_item(t public.manual_topups) RETURNS jsonb
LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT jsonb_build_object('id',t.id,'partyNumber',p.party_number,'partyName',p.display_name,
  'amountCents',t.amount_cents::text,'receivingAccountRef',t.receiving_account_ref,'bankReference',t.bank_reference,
  'receivedOn',t.received_on,'status',t.status,'version',t.version,'recordedBy',t.recorded_by,'recordedAt',t.recorded_at,'reversed',t.reversed_at IS NOT NULL)
 FROM public.parties p WHERE p.id=t.party_id $$;

CREATE OR REPLACE FUNCTION public.manual_topup_record(p_actor uuid,p_party uuid,p_amount bigint,p_account text,p_reference text,p_payer text,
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
 IF public.manual_topup_reference_taken(p_account,p_reference)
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

CREATE FUNCTION public.manual_topup_reversal_request(p_actor uuid,p_topup uuid,p_reason text,p_request text) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE t public.manual_topups%ROWTYPE; r public.manual_topup_reversals%ROWTYPE;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 IF length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 THEN RAISE EXCEPTION 'reason required' USING ERRCODE='22023'; END IF;
 SELECT * INTO t FROM public.manual_topups WHERE id=p_topup FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 SELECT * INTO r FROM public.manual_topup_reversals WHERE topup_id=t.id AND status<>'rejected';
 IF FOUND THEN
  IF r.status='pending' AND r.requested_by=p_actor AND r.reason=btrim(p_reason)
  THEN RETURN jsonb_build_object('id',r.id,'status',r.status,'version',r.version,'replayed',true); END IF;
  RAISE EXCEPTION 'topup_not_reversible' USING ERRCODE='23514';
 END IF;
 IF NOT public.manual_bank_enabled() THEN RAISE EXCEPTION 'manual bank disabled' USING ERRCODE='55000'; END IF;
 IF t.status<>'approved' THEN RAISE EXCEPTION 'topup_not_reversible' USING ERRCODE='23514'; END IF;
 INSERT INTO public.manual_topup_reversals(topup_id,reason,requested_by) VALUES(t.id,btrim(p_reason),p_actor) RETURNING * INTO r;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,request_id,details)
 VALUES(p_actor,'user','manual_topup.reversal_request','manual_topup',t.id,p_request,jsonb_build_object('reason',r.reason,'amountCents',t.amount_cents::text));
 RETURN jsonb_build_object('id',r.id,'status',r.status,'version',r.version,'replayed',false);
END $$;

CREATE FUNCTION public.manual_topup_wallet_balance(p_party uuid) RETURNS numeric
LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT coalesce(sum(b.balance_cents),0) FROM public.ledger_accounts a JOIN public.ledger_balances b ON b.account_id=a.id
 WHERE a.party_id=p_party AND a.kind='wallet' $$;

CREATE FUNCTION public.manual_topup_reversal_decide(p_actor uuid,p_id uuid,p_version integer,p_action text,p_reason text,p_request text) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE r public.manual_topup_reversals%ROWTYPE; t public.manual_topups%ROWTYPE; wallet uuid; external uuid; journal uuid; recipient uuid;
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
  -- Money already spent or held is not recovered automatically; the owner decides.
  IF public.manual_topup_wallet_balance(t.party_id)<t.amount_cents THEN RAISE EXCEPTION 'insufficient_wallet_funds' USING ERRCODE='23514'; END IF;
  SELECT id INTO STRICT external FROM public.ledger_accounts WHERE code='external:clearing' AND kind='external';
  journal:=public.ledger_post('wallet_topup_reversal','manual-topup-reversal:'||r.id,jsonb_build_array(
   jsonb_build_object('account_id',wallet,'amount_cents',(-t.amount_cents)::text),
   jsonb_build_object('account_id',external,'amount_cents',t.amount_cents::text)),t.id::text,r.reason,p_actor,t.ledger_transaction_id);
  UPDATE public.manual_topup_reversals SET status='approved',version=version+1,decided_by=p_actor,decided_at=now(),
   decision_reason=nullif(btrim(coalesce(p_reason,'')),''),ledger_transaction_id=journal WHERE id=r.id RETURNING * INTO r;
  UPDATE public.manual_topups SET reversed_at=now(),version=version+1 WHERE id=t.id;
  SELECT user_id INTO recipient FROM public.parties WHERE id=t.party_id;
  INSERT INTO public.notifications(recipient_user_id,channel,template_code,payload,dedupe_key,status,delivered_at)
  VALUES(recipient,'in_app','wallet.topup_reversed',jsonb_build_object('entityId',t.id),'manual-topup-reversal:'||r.id,'delivered',now());
 END IF;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,request_id,details)
 VALUES(p_actor,'user','manual_topup.reversal_'||p_action,'manual_topup',t.id,p_request,jsonb_build_object('reason',r.decision_reason,'amountCents',t.amount_cents::text));
 RETURN jsonb_build_object('id',r.id,'status',r.status,'version',r.version,'replayed',false);
END $$;

-- State of the latest reversal of one Top-up, as the acting person may use it.
CREATE FUNCTION public.manual_topup_reversal_detail(p_actor uuid,p_topup uuid) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE t public.manual_topups%ROWTYPE; r public.manual_topup_reversals%ROWTYPE; on_ boolean; open_ boolean; funded boolean;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 SELECT * INTO t FROM public.manual_topups WHERE id=p_topup;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 SELECT * INTO r FROM public.manual_topup_reversals WHERE topup_id=t.id ORDER BY requested_at DESC,id DESC LIMIT 1;
 on_:=public.manual_bank_enabled();
 open_:=coalesce(r.status='pending',false);
 funded:=public.manual_topup_wallet_balance(t.party_id)>=t.amount_cents;
 RETURN jsonb_build_object('topupId',t.id,'reversedAt',t.reversed_at,
  'id',r.id,'status',r.status,'version',r.version,'reason',r.reason,'decisionReason',r.decision_reason,
  'requestedByYou',coalesce(r.requested_by=p_actor,false),
  'insufficientFunds',t.status='approved' AND t.reversed_at IS NULL AND NOT funded,
  'ownerApprovalRequired',t.amount_cents>=1000000,
  'canRequest',on_ AND t.status='approved' AND t.reversed_at IS NULL AND NOT open_,
  'canDecide',on_ AND open_ AND coalesce(r.requested_by<>p_actor,false),
  'canApprove',on_ AND open_ AND coalesce(r.requested_by<>p_actor,false) AND funded
    AND (t.amount_cents<1000000 OR public.common_is_owner(p_actor)));
END $$;

CREATE FUNCTION public.manual_topup_reversal_list(p_actor uuid) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 RETURN jsonb_build_object('items',(SELECT coalesce(jsonb_agg(q.item ORDER BY q.id),'[]'::jsonb) FROM (
  SELECT r.id,jsonb_build_object('id',r.id,'topupId',t.id,'partyName',p.display_name,'partyNumber',p.party_number,
   'amountCents',t.amount_cents::text,'bankReference',t.bank_reference,'requestedByYou',r.requested_by=p_actor) AS item
  FROM public.manual_topup_reversals r JOIN public.manual_topups t ON t.id=r.topup_id JOIN public.parties p ON p.id=t.party_id
  WHERE r.status='pending' ORDER BY r.id LIMIT 100) q));
END $$;

REVOKE ALL ON FUNCTION public.guard_manual_topup_reversal(),public.manual_topup_claim_released(text,text),public.manual_topup_reference_taken(text,text),
 public.manual_topup_wallet_balance(uuid),public.manual_topup_reversal_request(uuid,uuid,text,text),
 public.manual_topup_reversal_decide(uuid,uuid,integer,text,text,text),public.manual_topup_reversal_detail(uuid,uuid),
 public.manual_topup_reversal_list(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.manual_topup_reversal_request(uuid,uuid,text,text),
 public.manual_topup_reversal_decide(uuid,uuid,integer,text,text,text),public.manual_topup_reversal_detail(uuid,uuid),
 public.manual_topup_reversal_list(uuid) TO shehnat_api_trade;
COMMIT;
