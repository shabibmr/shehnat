BEGIN;
-- Customer manual funding. The investor states an exact USD amount, is shown the
-- one published company account, and uploads proof. None of that posts a journal.
-- Staff still record the arrived transfer and a different person approves it.
-- Approval posts two journals in one transaction: external clearing into the
-- company bank, then that bank into the customer wallet. The bank's net is zero
-- because the cash is now the wallet liability. A client receipt cannot credit it.
SET LOCAL search_path=public,pg_catalog;

DO $$
DECLARE c name;
BEGIN
 SELECT con.conname INTO c FROM pg_constraint con
 WHERE con.conrelid='public.ledger_accounts'::regclass AND con.contype='c'
  AND pg_get_constraintdef(con.oid) LIKE '%''external''%' AND pg_get_constraintdef(con.oid) NOT LIKE '%party_id%';
 IF c IS NULL THEN RAISE EXCEPTION 'ledger account kind check not found'; END IF;
 EXECUTE format('ALTER TABLE public.ledger_accounts DROP CONSTRAINT %I',c);
END $$;
ALTER TABLE public.ledger_accounts ADD CONSTRAINT ledger_accounts_kind_check
 CHECK (kind IN ('wallet','escrow','withdrawal_hold','compliance_hold','treasury','reserve','revenue','external','bank'));

ALTER TABLE public.sale_receiving_accounts
 ADD COLUMN beneficiary_name text,
 ADD COLUMN bank_name text,
 ADD COLUMN account_number text,
 ADD COLUMN swift_code text,
 ADD COLUMN customer_funding boolean NOT NULL DEFAULT false,
 ADD CONSTRAINT sale_receiving_customer_funding_check CHECK (
  NOT customer_funding OR (
   length(btrim(coalesce(beneficiary_name,''))) BETWEEN 1 AND 200
   AND length(btrim(coalesce(bank_name,''))) BETWEEN 1 AND 200
   AND length(btrim(coalesce(account_number,''))) BETWEEN 4 AND 64
   AND (swift_code IS NULL OR btrim(swift_code)~'^[A-Za-z0-9]{8}([A-Za-z0-9]{3})?$')));
-- One active company account is shown to investors. Others stay internal labels.
CREATE UNIQUE INDEX uq_customer_funding_account ON public.sale_receiving_accounts((true)) WHERE customer_funding AND is_active;

ALTER TABLE public.manual_topups ADD COLUMN bank_ledger_transaction_id uuid UNIQUE REFERENCES public.ledger_transactions(id),
 ADD CONSTRAINT manual_topups_bank_journal_check CHECK (bank_ledger_transaction_id IS NULL OR status='approved');
ALTER TABLE public.manual_topup_reversals ADD COLUMN bank_ledger_transaction_id uuid UNIQUE REFERENCES public.ledger_transactions(id),
 ADD CONSTRAINT manual_topup_reversals_bank_journal_check CHECK (bank_ledger_transaction_id IS NULL OR status='approved');

CREATE TABLE public.investor_funding_requests(
 id uuid PRIMARY KEY DEFAULT uuidv7(),
 party_id uuid NOT NULL REFERENCES public.parties(id),
 amount_cents bigint NOT NULL CHECK(amount_cents BETWEEN 1 AND 100000000000),
 receiving_account_ref text NOT NULL REFERENCES public.sale_receiving_accounts(account_ref),
 payment_reference text NOT NULL CHECK(payment_reference~'^SN[0-9A-F]{16}$'),
 request_key text NOT NULL CHECK(length(request_key) BETWEEN 1 AND 100),
 proof_document_version_id uuid UNIQUE REFERENCES public.document_versions(id),
 manual_topup_id uuid UNIQUE REFERENCES public.manual_topups(id),
 created_at timestamptz NOT NULL DEFAULT now(),
 UNIQUE(party_id,request_key));
CREATE UNIQUE INDEX uq_investor_funding_reference ON public.investor_funding_requests(receiving_account_ref,lower(btrim(payment_reference)));
ALTER TABLE public.investor_funding_requests ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.investor_funding_requests FROM PUBLIC;

CREATE FUNCTION public.guard_investor_funding_request() RETURNS trigger
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 IF TG_OP='INSERT' THEN
  IF NEW.proof_document_version_id IS NOT NULL OR NEW.manual_topup_id IS NOT NULL
  THEN RAISE EXCEPTION 'funding request starts open' USING ERRCODE='23514'; END IF;
  RETURN NEW;
 END IF;
 IF (NEW.party_id,NEW.amount_cents,NEW.receiving_account_ref,NEW.payment_reference,NEW.request_key,NEW.created_at)
   IS DISTINCT FROM (OLD.party_id,OLD.amount_cents,OLD.receiving_account_ref,OLD.payment_reference,OLD.request_key,OLD.created_at)
  OR (OLD.proof_document_version_id IS NOT NULL AND NEW.proof_document_version_id IS DISTINCT FROM OLD.proof_document_version_id)
  OR (OLD.manual_topup_id IS NOT NULL AND NEW.manual_topup_id IS DISTINCT FROM OLD.manual_topup_id)
 THEN RAISE EXCEPTION 'funding request immutable' USING ERRCODE='23514'; END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER guard_investor_funding_request BEFORE INSERT OR UPDATE ON public.investor_funding_requests
 FOR EACH ROW EXECUTE FUNCTION public.guard_investor_funding_request();
CREATE TRIGGER immutable_investor_funding_request_delete BEFORE DELETE ON public.investor_funding_requests
 FOR EACH ROW EXECUTE FUNCTION public.common_reject_mutation();

-- The company bank is an asset account. It cannot go negative. Callers that move
-- money through it must credit it before they debit it, in the same transaction.
CREATE FUNCTION public.ensure_company_bank_account(p_ref text) RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE account uuid; bank_code text:='bank:'||p_ref;
BEGIN
 IF NOT EXISTS(SELECT 1 FROM public.sale_receiving_accounts WHERE account_ref=p_ref AND is_active)
 THEN RAISE EXCEPTION 'invalid_receiving_account' USING ERRCODE='23514'; END IF;
 INSERT INTO public.ledger_accounts(code,kind,currency_code) VALUES(bank_code,'bank','USD') ON CONFLICT(code) DO NOTHING;
 SELECT a.id INTO account FROM public.ledger_accounts a WHERE a.code=bank_code AND a.kind='bank' AND a.party_id IS NULL;
 IF account IS NULL THEN RAISE EXCEPTION 'invalid_receiving_account' USING ERRCODE='23514'; END IF;
 RETURN account;
END $$;

-- Null unless exactly one active account has been published for customers.
-- The internal account_ref is not a bank number and is not returned.
CREATE FUNCTION public.investor_funding_instructions() RETURNS jsonb
LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT CASE WHEN count(*)=1 THEN jsonb_strip_nulls(jsonb_build_object(
  'beneficiaryName',min(btrim(beneficiary_name)),'bankName',min(btrim(bank_name)),
  'accountNumber',min(btrim(account_number)),
  'swiftCode',nullif(min(btrim(coalesce(swift_code,''))),''))) END
 FROM public.sale_receiving_accounts WHERE is_active AND customer_funding $$;

CREATE FUNCTION public.investor_funding_account() RETURNS text
LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT CASE WHEN count(*)=1 THEN min(account_ref) END
 FROM public.sale_receiving_accounts WHERE is_active AND customer_funding $$;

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
  OR (to_jsonb(OLD)-'status'-'version'-'decided_by'-'decided_at'-'decision_reason'-'ledger_transaction_id'-'payer_name_confirmed'-'bank_ledger_transaction_id')
   <>(to_jsonb(NEW)-'status'-'version'-'decided_by'-'decided_at'-'decision_reason'-'ledger_transaction_id'-'payer_name_confirmed'-'bank_ledger_transaction_id')
 THEN RAISE EXCEPTION 'manual top-up immutable' USING ERRCODE='23514'; END IF;
 RETURN NEW;
END $$;

CREATE OR REPLACE FUNCTION public.manual_topup_record(p_actor uuid,p_party uuid,p_amount bigint,p_account text,p_reference text,p_payer text,
 p_received date,p_proof uuid,p_key text,p_request text) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE t public.manual_topups%ROWTYPE; blocked text; funding_id uuid; staff_proof boolean;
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
 -- A customer proof is accepted only for that customer's open request, same amount and reference.
 SELECT f.id INTO funding_id FROM public.investor_funding_requests f
  JOIN public.document_versions v ON v.id=f.proof_document_version_id
  JOIN public.documents d ON d.id=v.document_id
  WHERE f.proof_document_version_id=p_proof AND f.party_id=p_party AND f.amount_cents=p_amount
   AND f.receiving_account_ref=p_account AND lower(btrim(f.payment_reference))=lower(btrim(p_reference))
   AND f.manual_topup_id IS NULL AND d.owner_party_id=p_party AND d.document_type='topup_proof'
   AND d.status='active' AND v.scan_status='clean' AND v.uploaded_by<>p_actor
  FOR UPDATE OF f;
 staff_proof:=EXISTS(SELECT 1 FROM public.document_versions v JOIN public.documents d ON d.id=v.document_id
  WHERE v.id=p_proof AND d.owner_party_id=p_party AND d.document_type='topup_proof' AND d.status='active'
   AND v.scan_status='clean' AND v.uploaded_by=p_actor);
 IF (funding_id IS NULL AND NOT staff_proof) OR EXISTS(SELECT 1 FROM public.manual_topups WHERE proof_document_version_id=p_proof)
 THEN RAISE EXCEPTION 'invalid_topup_proof' USING ERRCODE='23514'; END IF;
 -- An open customer reference cannot be recorded as a different transfer.
 IF EXISTS(SELECT 1 FROM public.investor_funding_requests f WHERE f.receiving_account_ref=p_account
   AND lower(btrim(f.payment_reference))=lower(btrim(p_reference)) AND f.manual_topup_id IS NULL
   AND f.id IS DISTINCT FROM funding_id)
 THEN RAISE EXCEPTION 'duplicate_bank_reference' USING ERRCODE='23505'; END IF;
 IF public.manual_topup_reference_taken(p_account,p_reference)
 THEN RAISE EXCEPTION 'duplicate_bank_reference' USING ERRCODE='23505'; END IF;
 BEGIN
  INSERT INTO public.manual_topups(party_id,amount_cents,receiving_account_ref,bank_reference,payer_name,received_on,proof_document_version_id,request_key,recorded_by)
  VALUES(p_party,p_amount,p_account,btrim(p_reference),btrim(p_payer),p_received,p_proof,p_key,p_actor) RETURNING * INTO t;
 EXCEPTION WHEN unique_violation THEN RAISE EXCEPTION 'duplicate_bank_reference' USING ERRCODE='23505';
 END;
 IF funding_id IS NOT NULL THEN
  UPDATE public.investor_funding_requests SET manual_topup_id=t.id WHERE id=funding_id AND manual_topup_id IS NULL;
  IF NOT FOUND THEN RAISE EXCEPTION 'invalid_topup_proof' USING ERRCODE='23514'; END IF;
 END IF;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,request_id,details)
 VALUES(p_actor,'user','manual_topup.record','manual_topup',t.id,p_request,jsonb_build_object('amountCents',t.amount_cents::text));
 RETURN jsonb_build_object('id',t.id,'status',t.status,'version',t.version,'replayed',false);
END $$;

CREATE OR REPLACE FUNCTION public.manual_topup_decide(p_actor uuid,p_id uuid,p_version integer,p_action text,p_reason text,p_request text,p_payer_confirmed boolean) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE t public.manual_topups%ROWTYPE; blocked text; wallet uuid; bank uuid; external uuid; journal uuid; bank_journal uuid; rid uuid;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 IF p_action IS NULL OR p_action NOT IN ('approve','reject') OR p_version IS NULL OR p_version<1
  OR length(coalesce(p_reason,''))>1000 OR (p_action='reject' AND length(btrim(coalesce(p_reason,'')))=0)
 THEN RAISE EXCEPTION 'invalid decision' USING ERRCODE='22023'; END IF;
 SELECT * INTO t FROM public.manual_topups WHERE id=p_id FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF t.recorded_by=p_actor THEN RAISE EXCEPTION 'independent_approval_required' USING ERRCODE='42501'; END IF;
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
  IF EXISTS(SELECT 1 FROM public.sale_payment_exception_verifications v JOIN public.shipment_receipt_requests e ON e.id=v.request_id
   WHERE e.receiving_account_ref=t.receiving_account_ref AND lower(btrim(e.external_reference))=lower(t.bank_reference))
  THEN RAISE EXCEPTION 'duplicate_bank_reference' USING ERRCODE='23505'; END IF;
  wallet:=public.ensure_party_wallet(t.party_id);
  bank:=public.ensure_company_bank_account(t.receiving_account_ref);
  SELECT id INTO STRICT external FROM public.ledger_accounts WHERE code='external:clearing' AND kind='external';
  -- Both journals touch these accounts. Lock them once, in UUID order, before either post.
  PERFORM a.id FROM public.ledger_accounts a WHERE a.id IN (external,bank,wallet) ORDER BY a.id FOR UPDATE;
  bank_journal:=public.ledger_post('bank_receipt','manual-topup-bank:'||t.id,jsonb_build_array(
   jsonb_build_object('account_id',external,'amount_cents',(-t.amount_cents)::text),
   jsonb_build_object('account_id',bank,'amount_cents',t.amount_cents::text)),t.id::text,NULL,p_actor);
  journal:=public.ledger_post('wallet_topup','manual-topup:'||t.id,jsonb_build_array(
   jsonb_build_object('account_id',bank,'amount_cents',(-t.amount_cents)::text),
   jsonb_build_object('account_id',wallet,'amount_cents',t.amount_cents::text)),t.id::text,NULL,p_actor);
  UPDATE public.manual_topups SET status='approved',version=version+1,decided_by=p_actor,decided_at=now(),
   decision_reason=nullif(btrim(coalesce(p_reason,'')),''),ledger_transaction_id=journal,
   bank_ledger_transaction_id=bank_journal,payer_name_confirmed=true WHERE id=t.id RETURNING * INTO t;
  INSERT INTO public.payment_requests(party_id,provider_code,merchant_reference,amount_cents,status)
  VALUES(t.party_id,'manual_bank','manual_bank:'||t.id,t.amount_cents,'credited') RETURNING id INTO rid;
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

CREATE OR REPLACE FUNCTION public.manual_topup_reversal_decide(p_actor uuid,p_id uuid,p_version integer,p_action text,p_reason text,p_request text) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE r public.manual_topup_reversals%ROWTYPE; t public.manual_topups%ROWTYPE; wallet uuid; bank uuid; external uuid; journal uuid; bank_journal uuid;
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
  IF public.manual_topup_wallet_balance(t.party_id)<t.amount_cents THEN RAISE EXCEPTION 'insufficient_wallet_funds' USING ERRCODE='23514'; END IF;
  SELECT id INTO STRICT external FROM public.ledger_accounts WHERE code='external:clearing' AND kind='external';
  IF t.bank_ledger_transaction_id IS NULL THEN
   journal:=public.ledger_post('wallet_topup_reversal','manual-topup-reversal:'||r.id,jsonb_build_array(
    jsonb_build_object('account_id',wallet,'amount_cents',(-t.amount_cents)::text),
    jsonb_build_object('account_id',external,'amount_cents',t.amount_cents::text)),t.id::text,r.reason,p_actor,t.ledger_transaction_id);
  ELSE
   SELECT e.account_id INTO STRICT bank FROM public.ledger_entries e JOIN public.ledger_accounts a ON a.id=e.account_id
    WHERE e.transaction_id=t.bank_ledger_transaction_id AND a.kind='bank' AND e.amount_cents=t.amount_cents;
   PERFORM a.id FROM public.ledger_accounts a WHERE a.id IN (external,bank,wallet) ORDER BY a.id FOR UPDATE;
   -- Return the wallet liability to the bank before sending the bank balance back outside.
   journal:=public.ledger_post('wallet_topup_reversal','manual-topup-reversal:'||r.id,jsonb_build_array(
    jsonb_build_object('account_id',wallet,'amount_cents',(-t.amount_cents)::text),
    jsonb_build_object('account_id',bank,'amount_cents',t.amount_cents::text)),t.id::text,r.reason,p_actor,t.ledger_transaction_id);
   bank_journal:=public.ledger_post('bank_receipt_reversal','manual-topup-bank-reversal:'||r.id,jsonb_build_array(
    jsonb_build_object('account_id',bank,'amount_cents',(-t.amount_cents)::text),
    jsonb_build_object('account_id',external,'amount_cents',t.amount_cents::text)),t.id::text,r.reason,p_actor,t.bank_ledger_transaction_id);
  END IF;
  UPDATE public.manual_topup_reversals SET status='approved',version=version+1,decided_by=p_actor,decided_at=now(),
   decision_reason=nullif(btrim(coalesce(p_reason,'')),''),ledger_transaction_id=journal,bank_ledger_transaction_id=bank_journal
   WHERE id=r.id RETURNING * INTO r;
  UPDATE public.manual_topups SET reversed_at=now(),version=version+1 WHERE id=t.id;
 END IF;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,request_id,details)
 VALUES(p_actor,'user','manual_topup.reversal_'||p_action,'manual_topup',t.id,p_request,jsonb_build_object('reason',r.decision_reason,'amountCents',t.amount_cents::text));
 RETURN jsonb_build_object('id',r.id,'status',r.status,'version',r.version,'replayed',false);
END $$;

CREATE FUNCTION public.investor_funding_request_create(p_actor uuid,p_amount bigint,p_key text,p_request text) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE pid uuid; blocked text; account text; existing public.investor_funding_requests%ROWTYPE; rid uuid; ref text; instructions jsonb; i integer;
BEGIN
 SELECT p.id INTO pid FROM public.parties p JOIN public.users u ON u.id=p.user_id
  WHERE u.id=p_actor AND u.status='active' AND u.account_type='customer';
 IF NOT FOUND THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 IF p_key IS NULL OR p_key!~'^[A-Za-z0-9_.:-]{1,100}$' THEN RAISE EXCEPTION 'invalid funding request' USING ERRCODE='22023'; END IF;
 PERFORM pg_advisory_xact_lock(hashtextextended('investor-funding:'||pid||':'||p_key,0));
 SELECT * INTO existing FROM public.investor_funding_requests WHERE party_id=pid AND request_key=p_key;
 IF FOUND THEN
  IF existing.amount_cents IS DISTINCT FROM p_amount THEN RAISE EXCEPTION 'idempotency conflict' USING ERRCODE='40001'; END IF;
  instructions:=public.investor_funding_instructions();
  RETURN jsonb_build_object('id',existing.id,'status',CASE WHEN existing.proof_document_version_id IS NULL THEN 'awaiting_proof' ELSE 'awaiting_review' END,
   'amountCents',existing.amount_cents::text,'paymentReference',existing.payment_reference,'replayed',true,'instructions',instructions);
 END IF;
 IF NOT public.manual_bank_enabled() THEN RAISE EXCEPTION 'manual bank disabled' USING ERRCODE='55000'; END IF;
 IF p_amount IS NULL OR p_amount NOT BETWEEN 1 AND 100000000000 THEN RAISE EXCEPTION 'invalid funding request' USING ERRCODE='22023'; END IF;
 blocked:=public.manual_topup_block(pid);
 IF blocked IS NOT NULL THEN RAISE EXCEPTION '%',blocked USING ERRCODE='23514'; END IF;
 account:=public.investor_funding_account();
 instructions:=public.investor_funding_instructions();
 IF account IS NULL OR instructions IS NULL THEN RAISE EXCEPTION 'instructions_unavailable' USING ERRCODE='23514'; END IF;
 FOR i IN 1..3 LOOP
  rid:=uuidv7();
  ref:='SN'||upper(substr(replace(rid::text,'-',''),1,16));
  BEGIN
   INSERT INTO public.investor_funding_requests(id,party_id,amount_cents,receiving_account_ref,payment_reference,request_key)
   VALUES(rid,pid,p_amount,account,ref,p_key);
   EXIT;
  EXCEPTION WHEN unique_violation THEN
   IF i=3 THEN RAISE EXCEPTION 'idempotency conflict' USING ERRCODE='40001'; END IF;
  END;
 END LOOP;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,request_id,details)
 VALUES(p_actor,'user','investor_funding.request','investor_funding_request',rid,p_request,jsonb_build_object('amountCents',p_amount::text));
 RETURN jsonb_build_object('id',rid,'status','awaiting_proof','amountCents',p_amount::text,'paymentReference',ref,'replayed',false,'instructions',instructions);
END $$;

CREATE FUNCTION public.investor_funding_upload_proof(p_actor uuid,p_id uuid,p_filename text,p_mime text,p_size bigint,p_hash text,p_storage text,p_key text,p_request text) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE pid uuid; f public.investor_funding_requests%ROWTYPE; did uuid; vid uuid;
BEGIN
 SELECT p.id INTO pid FROM public.parties p JOIN public.users u ON u.id=p.user_id
  WHERE u.id=p_actor AND u.status='active' AND u.account_type='customer';
 IF NOT FOUND THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 IF NOT public.manual_bank_enabled() THEN RAISE EXCEPTION 'manual bank disabled' USING ERRCODE='55000'; END IF;
 IF public.manual_topup_block(pid) IS NOT NULL THEN RAISE EXCEPTION '%',public.manual_topup_block(pid) USING ERRCODE='23514'; END IF;
 IF p_mime IS NULL OR p_mime NOT IN ('application/pdf','image/jpeg','image/png') OR length(coalesce(p_filename,'')) NOT BETWEEN 1 AND 200
  OR p_size IS NULL OR p_size NOT BETWEEN 1 AND 5242880 OR coalesce(p_hash,'')!~'^[0-9a-f]{64}$'
  OR length(btrim(coalesce(p_storage,'')))=0 OR length(btrim(coalesce(p_key,'')))=0 THEN RAISE EXCEPTION 'invalid evidence metadata' USING ERRCODE='22023'; END IF;
 SELECT * INTO f FROM public.investor_funding_requests WHERE id=p_id AND party_id=pid FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF f.manual_topup_id IS NOT NULL THEN RAISE EXCEPTION 'funding_request_closed' USING ERRCODE='23514'; END IF;
 IF f.proof_document_version_id IS NOT NULL THEN RAISE EXCEPTION 'proof_already_uploaded' USING ERRCODE='23514'; END IF;
 INSERT INTO public.documents(owner_party_id,document_type,created_by) VALUES(pid,'topup_proof',p_actor) RETURNING id INTO did;
 INSERT INTO public.document_versions(document_id,revision,original_filename,mime_type,size_bytes,sha256,storage_key,encryption_key_id,scan_status,uploaded_by)
 VALUES(did,1,p_filename,p_mime,p_size,p_hash,p_storage,p_key,'clean',p_actor) RETURNING id INTO vid;
 UPDATE public.investor_funding_requests SET proof_document_version_id=vid WHERE id=f.id AND proof_document_version_id IS NULL;
 IF NOT FOUND THEN RAISE EXCEPTION 'proof_already_uploaded' USING ERRCODE='23514'; END IF;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,request_id)
 VALUES(p_actor,'user','investor_funding.proof','investor_funding_request',f.id,p_request);
 RETURN jsonb_build_object('id',f.id,'status','awaiting_review','replayed',false);
END $$;

CREATE FUNCTION public.manual_topup_funding_queue(p_actor uuid) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 RETURN jsonb_build_object('items',(SELECT coalesce(jsonb_agg(q.item ORDER BY q.created_at,q.id),'[]'::jsonb) FROM (
  SELECT f.created_at,f.id,jsonb_build_object('id',f.id,'partyId',p.id,'partyNumber',p.party_number,'partyName',p.display_name,
   'partyLegalName',concat_ws(' ',p.first_name,p.middle_name,p.last_name),'amountCents',f.amount_cents::text,
   'receivingAccountRef',f.receiving_account_ref,'paymentReference',f.payment_reference,
   'proofDocumentVersionId',f.proof_document_version_id,'proofMimeType',v.mime_type,'createdAt',f.created_at) AS item
  FROM public.investor_funding_requests f JOIN public.parties p ON p.id=f.party_id
  JOIN public.document_versions v ON v.id=f.proof_document_version_id
  WHERE f.manual_topup_id IS NULL AND f.proof_document_version_id IS NOT NULL
  ORDER BY f.created_at,f.id LIMIT 50) q));
END $$;

CREATE FUNCTION public.manual_topup_funding_proof(p_actor uuid,p_id uuid,p_request text) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE result jsonb; version_id uuid;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 SELECT jsonb_build_object('storage_key',v.storage_key,'encryption_key_id',v.encryption_key_id,'sha256',v.sha256,
   'mime_type',v.mime_type,'size_bytes',v.size_bytes::text),v.id
  INTO result,version_id FROM public.investor_funding_requests f
  JOIN public.document_versions v ON v.id=f.proof_document_version_id
  JOIN public.documents d ON d.id=v.document_id
  WHERE f.id=p_id AND f.manual_topup_id IS NULL AND d.owner_party_id=f.party_id AND d.document_type='topup_proof' AND d.status='active' AND v.scan_status='clean';
 IF result IS NULL THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 INSERT INTO public.document_access_logs(document_version_id,actor_id,action,request_id) VALUES(version_id,p_actor,'download',p_request);
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,request_id)
 VALUES(p_actor,'user','investor_funding.proof_download','investor_funding_request',p_id,p_request);
 RETURN result;
END $$;

CREATE FUNCTION public.operator_publish_customer_funding(p_owner uuid,p_ref text,p_beneficiary text,p_bank text,p_account_number text,p_swift text,p_reason text) RETURNS jsonb
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE ref text:=btrim(coalesce(p_ref,'')); swift text:=nullif(btrim(coalesce(p_swift,'')),''); account uuid;
BEGIN
 IF NOT public.common_is_owner(p_owner) THEN RAISE EXCEPTION 'active owner required' USING ERRCODE='42501'; END IF;
 IF length(ref) NOT BETWEEN 1 AND 200 OR length(btrim(coalesce(p_beneficiary,''))) NOT BETWEEN 1 AND 200
  OR length(btrim(coalesce(p_bank,''))) NOT BETWEEN 1 AND 200 OR length(btrim(coalesce(p_account_number,''))) NOT BETWEEN 4 AND 64
  OR (swift IS NOT NULL AND swift!~'^[A-Za-z0-9]{8}([A-Za-z0-9]{3})?$')
  OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000
 THEN RAISE EXCEPTION 'invalid receiving account' USING ERRCODE='22023'; END IF;
 UPDATE public.sale_receiving_accounts SET beneficiary_name=btrim(p_beneficiary),bank_name=btrim(p_bank),
  account_number=btrim(p_account_number),swift_code=swift,customer_funding=true
  WHERE account_ref=ref AND is_active RETURNING id INTO account;
 IF account IS NULL THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details)
 VALUES(p_owner,'user','receiving_account.publish_funding','receiving_account',account,
  jsonb_build_object('reason',btrim(p_reason),'beneficiaryName',btrim(p_beneficiary),'bankName',btrim(p_bank)));
 RETURN jsonb_build_object('accountRef',ref,'customerFunding',true);
END $$;

CREATE OR REPLACE FUNCTION public.investor_top_up_history_page(p_actor uuid,p_before uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE p_id uuid; anchor_time timestamptz; records jsonb; instructions jsonb; enabled boolean;
BEGIN
 SELECT p.id INTO p_id FROM public.parties p JOIN public.users u ON u.id=p.user_id
 WHERE u.id=p_actor AND u.status='active' AND u.account_type='customer';
 IF NOT FOUND THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 IF p_before IS NOT NULL THEN
  SELECT s.created_at INTO anchor_time FROM (
   SELECT r.created_at FROM public.payment_requests r WHERE r.party_id=p_id AND r.id=p_before
   UNION ALL SELECT f.created_at FROM public.investor_funding_requests f WHERE f.party_id=p_id AND f.id=p_before
  ) s LIMIT 1;
  IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 END IF;
 SELECT coalesce(jsonb_agg(q.item ORDER BY q.created_at DESC,q.id DESC),'[]'::jsonb) INTO records FROM (
  SELECT u.created_at,u.id,CASE WHEN u.payment_reference IS NULL THEN u.item
   ELSE u.item||jsonb_build_object('payment_reference',u.payment_reference) END AS item
  FROM (
   SELECT r.created_at,r.id,NULL::text AS payment_reference,jsonb_build_object('id',r.id,'amount_cents',r.amount_cents::text,
    'currency_code',r.currency_code,'status',CASE WHEN EXISTS(SELECT 1 FROM public.manual_topups t
     WHERE r.provider_code='manual_bank' AND r.merchant_reference='manual_bank:'||t.id AND t.reversed_at IS NOT NULL) THEN 'reversed' ELSE r.status END,
    'created_at',r.created_at,'expires_at',r.expires_at,'credit_journal_id',credit.id,'reversal_journal_id',reversal.id) AS item
   FROM public.payment_requests r
   LEFT JOIN public.manual_topups t ON r.provider_code='manual_bank' AND r.merchant_reference='manual_bank:'||t.id
    AND t.party_id=r.party_id AND t.amount_cents=r.amount_cents AND t.status='approved'
   LEFT JOIN public.payment_transactions pt ON pt.payment_request_id=r.id AND pt.status='credited' AND pt.provider_code='manual_bank'
    AND pt.amount_cents=r.amount_cents AND pt.currency_code=r.currency_code AND pt.ledger_transaction_id=t.ledger_transaction_id
   LEFT JOIN public.ledger_transactions credit ON credit.id=pt.ledger_transaction_id AND credit.status='posted' AND credit.kind='wallet_topup'
    AND (SELECT sum(e.amount_cents) FROM public.ledger_entries e JOIN public.ledger_accounts la ON la.id=e.account_id
     WHERE e.transaction_id=credit.id AND la.party_id=p_id AND la.kind='wallet' AND la.currency_code=r.currency_code)=r.amount_cents
   LEFT JOIN public.manual_topup_reversals rev ON rev.topup_id=t.id AND rev.status='approved' AND t.reversed_at IS NOT NULL
   LEFT JOIN public.ledger_transactions reversal ON reversal.id=rev.ledger_transaction_id AND reversal.status='posted'
    AND reversal.kind='wallet_topup_reversal' AND reversal.reverses_transaction_id=credit.id
    AND (SELECT sum(e.amount_cents) FROM public.ledger_entries e JOIN public.ledger_accounts la ON la.id=e.account_id
     WHERE e.transaction_id=reversal.id AND la.party_id=p_id AND la.kind='wallet' AND la.currency_code=r.currency_code)=-r.amount_cents
   WHERE r.party_id=p_id
   UNION ALL
   SELECT f.created_at,f.id,f.payment_reference,jsonb_build_object('id',f.id,'amount_cents',f.amount_cents::text,'currency_code','USD',
    'status',CASE WHEN t.status='rejected' THEN 'failed' WHEN t.status='pending' OR f.proof_document_version_id IS NOT NULL THEN 'review' ELSE 'pending' END,
    'created_at',f.created_at,'expires_at',NULL::timestamptz,'credit_journal_id',NULL::uuid,'reversal_journal_id',NULL::uuid)
   FROM public.investor_funding_requests f LEFT JOIN public.manual_topups t ON t.id=f.manual_topup_id
   WHERE f.party_id=p_id AND (t.id IS NULL OR t.status IN ('pending','rejected'))
  ) u
  WHERE p_before IS NULL OR (u.created_at,u.id)<(anchor_time,p_before)
  ORDER BY u.created_at DESC,u.id DESC LIMIT 51
 ) q;
 instructions:=public.investor_funding_instructions();
 enabled:=public.manual_bank_enabled() AND instructions IS NOT NULL;
 RETURN jsonb_build_object('currency','USD','initiationEnabled',enabled,
  'unavailableReason',CASE WHEN enabled THEN 'manual_bank_awaiting_staff_verification' ELSE 'payment_provider_not_configured' END)
  ||CASE WHEN instructions IS NULL THEN '{}'::jsonb ELSE jsonb_build_object('instructions',instructions) END
  ||jsonb_build_object('items',CASE WHEN jsonb_array_length(records)>50 THEN records-50 ELSE records END,
   'hasMore',jsonb_array_length(records)>50,
   'nextCursor',CASE WHEN jsonb_array_length(records)>50 THEN records->49->>'id' ELSE NULL END);
END $$;

REVOKE ALL ON FUNCTION public.ensure_company_bank_account(text),public.investor_funding_instructions(),public.investor_funding_account(),
 public.guard_investor_funding_request(),public.investor_funding_request_create(uuid,bigint,text,text),
 public.investor_funding_upload_proof(uuid,uuid,text,text,bigint,text,text,text,text),
 public.manual_topup_funding_queue(uuid),public.manual_topup_funding_proof(uuid,uuid,text),
 public.operator_publish_customer_funding(uuid,text,text,text,text,text,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.investor_funding_request_create(uuid,bigint,text,text),
 public.investor_funding_upload_proof(uuid,uuid,text,text,bigint,text,text,text,text),
 public.manual_topup_funding_queue(uuid),public.manual_topup_funding_proof(uuid,uuid,text) TO shehnat_api_trade;
COMMIT;
