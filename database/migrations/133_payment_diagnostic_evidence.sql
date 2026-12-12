BEGIN;
-- Provisional. Imported metadata is not a signature attestation or payment transaction.
CREATE TABLE public.payment_diagnostic_evidence(
 id uuid PRIMARY KEY DEFAULT uuidv7(),
 imported_by uuid NOT NULL REFERENCES public.users(id),
 provider_code text NOT NULL CHECK(provider_code ~ '^[a-z][a-z0-9_]{0,49}$'),
 event_id text NOT NULL CHECK(event_id ~ '^[A-Za-z0-9_.:-]{1,200}$'),
 transaction_ref text NOT NULL CHECK(transaction_ref ~ '^[A-Za-z0-9_.:-]{1,200}$'),
 merchant_reference text NOT NULL CHECK(merchant_reference ~ '^[A-Za-z0-9_.:-]{1,200}$'),
 currency_code char(3) NOT NULL CHECK(currency_code='USD'),
 amount_cents bigint NOT NULL CHECK(amount_cents>0),
 fee_cents bigint CHECK(fee_cents>=0),
 outcome text NOT NULL CHECK(outcome IN ('confirmed','failed','pending','unknown')),
 payload_hash text NOT NULL CHECK(payload_hash ~ '^[0-9a-f]{64}$'),
 imported_at timestamptz NOT NULL DEFAULT clock_timestamp(),
 UNIQUE(provider_code,event_id)
);
ALTER TABLE public.payment_diagnostic_evidence ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.payment_diagnostic_evidence FROM PUBLIC;
CREATE TRIGGER immutable_payment_diagnostic BEFORE UPDATE OR DELETE ON public.payment_diagnostic_evidence FOR EACH ROW EXECUTE FUNCTION public.common_reject_mutation();
CREATE FUNCTION public.import_payment_diagnostic(p_actor uuid,p_provider text,p_event text,p_transaction text,p_merchant text,p_amount bigint,p_fee bigint,p_outcome text,p_hash text) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE e public.payment_diagnostic_evidence%ROWTYPE; saved_id uuid; q public.payment_requests%ROWTYPE; reasons text[]:=ARRAY[]::text[];
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 IF current_setting('transaction_isolation')<>'read committed' THEN RAISE EXCEPTION 'read committed required' USING ERRCODE='25001'; END IF;
 IF p_provider IS NULL OR p_event IS NULL OR p_transaction IS NULL OR p_merchant IS NULL OR p_amount IS NULL OR p_outcome IS NULL OR p_hash IS NULL THEN RAISE EXCEPTION 'invalid evidence' USING ERRCODE='22023'; END IF;
 -- Serialize evidence imports for the same provider transaction, even across distinct events.
 PERFORM pg_advisory_xact_lock(hashtextextended('payment-diagnostic:'||p_provider||':'||p_transaction,0));
 INSERT INTO public.payment_diagnostic_evidence(imported_by,provider_code,event_id,transaction_ref,merchant_reference,currency_code,amount_cents,fee_cents,outcome,payload_hash)
 VALUES(p_actor,p_provider,p_event,p_transaction,p_merchant,'USD',p_amount,p_fee,p_outcome,p_hash)
 ON CONFLICT(provider_code,event_id) DO NOTHING RETURNING id INTO saved_id;
 SELECT * INTO STRICT e FROM public.payment_diagnostic_evidence WHERE provider_code=p_provider AND event_id=p_event;
 IF (e.transaction_ref,e.merchant_reference,e.amount_cents,e.fee_cents,e.outcome,e.payload_hash) IS DISTINCT FROM (p_transaction,p_merchant,p_amount,p_fee,p_outcome,p_hash) THEN RAISE EXCEPTION 'payment evidence conflict' USING ERRCODE='40001'; END IF;
 SELECT * INTO q FROM public.payment_requests WHERE merchant_reference=e.merchant_reference;
 IF NOT FOUND THEN reasons:=array_append(reasons,'request_missing');
 ELSE
  IF q.provider_code<>e.provider_code OR q.currency_code<>e.currency_code THEN reasons:=array_append(reasons,'request_identity_mismatch'); END IF;
  IF q.amount_cents<>e.amount_cents THEN reasons:=array_append(reasons,'amount_mismatch'); END IF;
  IF q.status NOT IN ('pending','processing') THEN reasons:=array_append(reasons,'request_state_requires_review'); END IF;
 END IF;
 IF e.outcome<>'confirmed' THEN reasons:=array_append(reasons,'provider_confirmation_missing'); END IF;
 IF e.fee_cents IS DISTINCT FROM 0::bigint THEN reasons:=array_append(reasons,'fee_policy_requires_review'); END IF;
 IF EXISTS(SELECT 1 FROM public.payment_diagnostic_evidence x WHERE x.provider_code=e.provider_code AND x.transaction_ref=e.transaction_ref AND x.id<>e.id AND (x.merchant_reference,x.amount_cents,x.currency_code) IS DISTINCT FROM (e.merchant_reference,e.amount_cents,e.currency_code)) THEN reasons:=array_append(reasons,'transaction_identity_conflict'); END IF;
 IF EXISTS(SELECT 1 FROM public.payment_transactions t JOIN public.payment_requests r ON r.id=t.payment_request_id WHERE t.provider_code=e.provider_code AND t.provider_transaction_ref=e.transaction_ref AND (r.merchant_reference,t.amount_cents,t.currency_code) IS DISTINCT FROM (e.merchant_reference,e.amount_cents,e.currency_code)) THEN reasons:=array_append(reasons,'existing_payment_transaction_conflict'); END IF;
 RETURN jsonb_build_object('id',e.id,'replayed',saved_id IS NULL,'reasons',to_jsonb(reasons),'sourceAttested',false,'creditEnabled',false,'payoutEnabled',false);
END $$;
REVOKE ALL ON FUNCTION public.import_payment_diagnostic(uuid,text,text,text,text,bigint,bigint,text,text) FROM PUBLIC;
-- No webhook, API or worker grant. No modification of existing payment gates.
COMMIT;
