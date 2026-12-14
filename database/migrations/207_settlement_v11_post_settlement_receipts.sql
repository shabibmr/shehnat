BEGIN;
-- 166: dedicated operator-only post-settlement receipt path. The historical
-- invoice, sale receipt and shortfall records remain unchanged. Only the
-- first isolated recovery of an independently approved original shortfall
-- is supported; other recovery cases remain blocked, not reclassified.
INSERT INTO public.system_settings(key,value,value_type,category,is_editable)
 VALUES('finance.v11_post_settlement_receipt_enabled','false','boolean','finance',false);
CREATE FUNCTION public.v11_post_settlement_receipt_enabled() RETURNS boolean
LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT coalesce((SELECT value='true'::jsonb FROM public.system_settings WHERE key='finance.v11_post_settlement_receipt_enabled'),false)
$$;
REVOKE ALL ON FUNCTION public.v11_post_settlement_receipt_enabled() FROM PUBLIC,shehnat_api_trade;

CREATE TABLE public.settlement_v11_recovery_receipt_requests(
 id uuid PRIMARY KEY,
 settlement_id uuid NOT NULL REFERENCES public.settlements(id),
 shortfall_id uuid NOT NULL REFERENCES public.shipment_sale_shortfalls(id),
 amount_cents bigint NOT NULL CHECK(amount_cents BETWEEN 1 AND 100000000000),
 received_at timestamptz NOT NULL,
 account_namespace text NOT NULL REFERENCES public.sale_receiving_accounts(account_ref),
 bank_reference text NOT NULL CHECK(length(bank_reference) BETWEEN 1 AND 200 AND bank_reference=lower(btrim(bank_reference))),
 evidence_version_id uuid NOT NULL UNIQUE REFERENCES public.document_versions(id),
 maker_id uuid NOT NULL REFERENCES public.users(id),
 reason text NOT NULL CHECK(length(btrim(reason)) BETWEEN 1 AND 1000),
 created_at timestamptz NOT NULL DEFAULT clock_timestamp(),
 CONSTRAINT v11_recovery_request_bank_identity_unique UNIQUE(account_namespace,bank_reference)
);
CREATE TABLE public.settlement_v11_recovery_receipts(
 id uuid PRIMARY KEY REFERENCES public.settlement_v11_recovery_receipt_requests(id),
 settlement_id uuid NOT NULL UNIQUE REFERENCES public.settlements(id),
 journal_id uuid NOT NULL UNIQUE REFERENCES public.ledger_transactions(id),
 checker_id uuid NOT NULL REFERENCES public.users(id),
 reason text NOT NULL CHECK(length(btrim(reason)) BETWEEN 1 AND 1000),
 confirmed_at timestamptz NOT NULL DEFAULT clock_timestamp()
);
ALTER TABLE public.settlement_v11_recovery_receipt_requests ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.settlement_v11_recovery_receipts ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.settlement_v11_recovery_receipt_requests,public.settlement_v11_recovery_receipts FROM PUBLIC,shehnat_api_trade;
CREATE TRIGGER immutable_v11_recovery_receipt_request BEFORE UPDATE OR DELETE ON public.settlement_v11_recovery_receipt_requests FOR EACH ROW EXECUTE FUNCTION public.common_reject_mutation();
CREATE TRIGGER immutable_v11_recovery_receipt_request_truncate BEFORE TRUNCATE ON public.settlement_v11_recovery_receipt_requests FOR EACH STATEMENT EXECUTE FUNCTION public.common_reject_mutation();
CREATE TRIGGER immutable_v11_recovery_receipt BEFORE UPDATE OR DELETE ON public.settlement_v11_recovery_receipts FOR EACH ROW EXECUTE FUNCTION public.common_reject_mutation();
CREATE TRIGGER immutable_v11_recovery_receipt_truncate BEFORE TRUNCATE ON public.settlement_v11_recovery_receipts FOR EACH STATEMENT EXECUTE FUNCTION public.common_reject_mutation();

-- Preserve the global unique account/reference and unique journal constraints.
-- Existing claim types and their triggers are unchanged.
ALTER TABLE public.external_incoming_payment_claims DROP CONSTRAINT external_incoming_payment_claims_source_kind_check;
ALTER TABLE public.external_incoming_payment_claims ADD CONSTRAINT external_incoming_payment_claims_source_kind_check
 CHECK(source_kind IN ('shipment_receipt','wallet_topup','settlement_late_recovery_receipt'));

CREATE FUNCTION public.validate_v11_recovery_receipt_request(p_settlement uuid,p_shortfall uuid,p_amount bigint,p_received timestamptz,
 p_account text,p_ref text,p_doc uuid) RETURNS jsonb
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp SET lock_timeout='1s' AS $$
DECLARE s public.settlements%ROWTYPE; f public.shipment_sale_shortfalls%ROWTYPE; sale public.shipment_sales%ROWTYPE;
 sh public.shipments%ROWTYPE; beneficiary uuid; original jsonb; escrow uuid; ext uuid; original_at timestamptz; balance numeric; floor_cents numeric;
BEGIN
 IF current_setting('transaction_isolation')<>'read committed' THEN RAISE EXCEPTION 'recovery receipt requires READ COMMITTED' USING ERRCODE='25001'; END IF;
 IF NOT public.v11_post_settlement_receipt_enabled() OR NOT public.sale_receipts_enabled() OR NOT public.internal_funding_enabled()
 THEN RAISE EXCEPTION 'post-settlement receipt disabled' USING ERRCODE='55000'; END IF;
 IF p_amount IS NULL OR p_amount NOT BETWEEN 1 AND 100000000000 OR p_received IS NULL OR p_received>clock_timestamp()
 OR length(btrim(coalesce(p_account,''))) NOT BETWEEN 1 AND 200 OR length(btrim(coalesce(p_ref,''))) NOT BETWEEN 1 AND 200
 OR p_account IS DISTINCT FROM btrim(p_account) OR p_ref IS DISTINCT FROM lower(btrim(p_ref)) OR p_doc IS NULL
 THEN RAISE EXCEPTION 'invalid recovery receipt input' USING ERRCODE='22023'; END IF;
 PERFORM public.lock_v11_recovery_receipt_sources(p_settlement);
 SELECT * INTO STRICT s FROM public.settlements WHERE id=p_settlement;
 IF s.status<>'posted' OR p_received<=s.posted_at THEN RAISE EXCEPTION 'original posted settlement and later receipt required' USING ERRCODE='55000'; END IF;
 SELECT beneficiary_party_id INTO beneficiary FROM public.settlement_distributions
 WHERE settlement_version_id=s.approved_version_id AND beneficiary_party_id IS NOT NULL ORDER BY id LIMIT 1;
 IF beneficiary IS NULL THEN RAISE EXCEPTION 'original settlement journal validation unavailable' USING ERRCODE='55000'; END IF;
 original:=public.settlement_correction_v11_source(s.id,beneficiary);
 SELECT * INTO STRICT f FROM public.shipment_sale_shortfalls WHERE id=p_shortfall;
 SELECT * INTO STRICT sale FROM public.shipment_sales WHERE id=f.sale_id;
 SELECT * INTO STRICT sh FROM public.shipments WHERE id=sale.shipment_id;
 IF f.status<>'approved' OR f.decided_by IS NULL OR f.decided_by=f.requested_by OR sale.sale_kind<>'original' OR sale.status<>'confirmed'
 OR sh.listing_version_id<>s.listing_version_id OR f.sale_version<>sale.version OR p_amount>f.amount_cents
 OR f.receipt_snapshot_cents+f.amount_cents<>sale.amount_cents
 OR (SELECT coalesce(sum(amount_cents),0) FROM public.shipment_sale_receipts WHERE sale_id=sale.id)<>f.receipt_snapshot_cents
 THEN RAISE EXCEPTION 'approved original shortfall recovery source required' USING ERRCODE='23514'; END IF;
 -- Bind the original posted execution to the exact independently reviewed
 -- shortfall source. The helper is installed in the final Batch 4 migration.
 PERFORM public.sale_evidence_check(sh.id,f.evidence_version_id,'sale_shortfall');
 PERFORM public.assert_v11_recovery_original_source(s.id,f.id);
 PERFORM public.sale_evidence_check(sh.id,p_doc,'sale_receipt');
 IF EXISTS(SELECT 1 FROM public.shipment_receipt_requests WHERE evidence_version_id=p_doc)
 THEN RAISE EXCEPTION 'receipt evidence already used for original collection' USING ERRCODE='23505'; END IF;
 PERFORM 1 FROM public.sale_receiving_accounts WHERE account_ref=p_account AND is_active FOR UPDATE NOWAIT;
 IF NOT FOUND THEN RAISE EXCEPTION 'receiving account not approved' USING ERRCODE='23514'; END IF;
 IF EXISTS(SELECT 1 FROM public.external_incoming_payment_claims WHERE account_namespace=p_account AND normalized_reference=p_ref)
 OR EXISTS(SELECT 1 FROM public.sale_payment_exception_verifications v JOIN public.shipment_receipt_requests q ON q.id=v.request_id
 WHERE q.receiving_account_ref=p_account AND q.external_reference=p_ref)
 THEN RAISE EXCEPTION 'duplicate or reserved external payment' USING ERRCODE='23505'; END IF;
 IF EXISTS(SELECT 1 FROM public.settlement_v11_recovery_receipts WHERE settlement_id=s.id)
 THEN RAISE EXCEPTION 'subsequent recovery requires reconciliation' USING ERRCODE='23514'; END IF;
 PERFORM public.lock_v11_recovery_receipt_accounts(p_settlement);
 SELECT id INTO STRICT escrow FROM public.ledger_accounts WHERE kind='escrow' AND listing_id=s.listing_id;
 SELECT id INTO STRICT ext FROM public.ledger_accounts WHERE kind='external' AND code='external:clearing';
 SELECT posted_at INTO STRICT original_at FROM public.ledger_transactions WHERE id=s.ledger_transaction_id;
 SELECT balance_cents INTO STRICT balance FROM public.ledger_balances WHERE account_id=escrow;
 floor_cents:=public.listing_retention_remaining(escrow);
 IF balance<>floor_cents OR EXISTS(SELECT 1 FROM public.ledger_entries e JOIN public.ledger_transactions t ON t.id=e.transaction_id
 WHERE e.account_id=escrow AND t.status='posted' AND t.posted_at>=original_at AND t.id<>s.ledger_transaction_id)
 THEN RAISE EXCEPTION 'original escrow not isolated for first recovery' USING ERRCODE='23514'; END IF;
 RETURN jsonb_build_object('listingId',s.listing_id,'listingVersionId',s.listing_version_id,'shipmentId',sh.id,'saleId',sale.id,
 'originalJournalId',s.ledger_transaction_id,'escrowAccountId',escrow,'externalAccountId',ext);
END $$;
REVOKE ALL ON FUNCTION public.validate_v11_recovery_receipt_request(uuid,uuid,bigint,timestamptz,text,text,uuid) FROM PUBLIC,shehnat_api_trade;

CREATE FUNCTION public.submit_v11_recovery_receipt(p_actor uuid,p_request uuid,p_settlement uuid,p_shortfall uuid,p_amount bigint,
 p_received timestamptz,p_account text,p_ref text,p_doc uuid,p_reason text) RETURNS jsonb
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp SET lock_timeout='1s' AS $$
DECLARE q public.settlement_v11_recovery_receipt_requests%ROWTYPE;
BEGIN
 IF (public.overrun_staff_capabilities(p_actor)->>'operations')::boolean IS DISTINCT FROM true THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 IF NOT public.v11_post_settlement_receipt_enabled() THEN RAISE EXCEPTION 'post-settlement receipt disabled' USING ERRCODE='55000'; END IF;
 IF p_request IS NULL OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 THEN RAISE EXCEPTION 'invalid recovery receipt request' USING ERRCODE='22023'; END IF;
 PERFORM public.lock_v11_recovery_receipt_sources(p_settlement);
 IF (public.overrun_staff_capabilities(p_actor)->>'operations')::boolean IS DISTINCT FROM true THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 IF NOT public.v11_post_settlement_receipt_enabled() THEN RAISE EXCEPTION 'post-settlement receipt disabled' USING ERRCODE='55000'; END IF;
 SELECT * INTO q FROM public.settlement_v11_recovery_receipt_requests WHERE id=p_request;
 IF NOT FOUND THEN
  PERFORM public.validate_v11_recovery_receipt_request(p_settlement,p_shortfall,p_amount,p_received,btrim(p_account),lower(btrim(p_ref)),p_doc);
  -- Request-level identity only: this does not reserve cash against other modules.
  IF EXISTS(SELECT 1 FROM public.settlement_v11_recovery_receipt_requests WHERE account_namespace=btrim(p_account) AND bank_reference=lower(btrim(p_ref))) THEN
   RAISE EXCEPTION 'duplicate recovery request bank payment' USING ERRCODE='23505'; END IF;
  IF EXISTS(SELECT 1 FROM public.settlement_v11_recovery_receipt_requests WHERE evidence_version_id=p_doc) THEN
   RAISE EXCEPTION 'duplicate recovery request evidence' USING ERRCODE='23505'; END IF;
  INSERT INTO public.settlement_v11_recovery_receipt_requests(id,settlement_id,shortfall_id,amount_cents,received_at,account_namespace,bank_reference,evidence_version_id,maker_id,reason)
  VALUES(p_request,p_settlement,p_shortfall,p_amount,p_received,btrim(p_account),lower(btrim(p_ref)),p_doc,p_actor,btrim(p_reason)) RETURNING * INTO q;
  INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details)
  VALUES(p_actor,'user','settlement.recovery_receipt.submit','settlement',p_settlement,jsonb_build_object('requestId',p_request,'amountCents',p_amount::text));
 ELSIF (q.settlement_id,q.shortfall_id,q.amount_cents,q.received_at,q.account_namespace,q.bank_reference,q.evidence_version_id,q.maker_id,q.reason)
 IS DISTINCT FROM (p_settlement,p_shortfall,p_amount,p_received,btrim(p_account),lower(btrim(p_ref)),p_doc,p_actor,btrim(p_reason))
 THEN RAISE EXCEPTION 'recovery receipt replay conflict' USING ERRCODE='40001'; END IF;
 RETURN jsonb_build_object('requestId',q.id,'settlementId',q.settlement_id,'amountCents',q.amount_cents::text,
 'state',CASE WHEN EXISTS(SELECT 1 FROM public.settlement_v11_recovery_receipts WHERE id=q.id) THEN 'confirmed' ELSE 'pending' END,'createdAt',q.created_at);
END $$;
REVOKE ALL ON FUNCTION public.submit_v11_recovery_receipt(uuid,uuid,uuid,uuid,bigint,timestamptz,text,text,uuid,text) FROM PUBLIC,shehnat_api_trade;

-- Insert guard verifies the exact posted incoming journal and maker/checker;
-- the claim insert is atomic with the receipt. No new money is distributed here.
CREATE FUNCTION public.guard_v11_recovery_receipt() RETURNS trigger
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE q public.settlement_v11_recovery_receipt_requests%ROWTYPE; s public.settlements%ROWTYPE; t public.ledger_transactions%ROWTYPE; esc uuid; ext uuid;
BEGIN
 IF NOT public.v11_post_settlement_receipt_enabled() OR NOT public.sale_receipts_enabled() OR NOT public.internal_funding_enabled()
 THEN RAISE EXCEPTION 'post-settlement receipt disabled' USING ERRCODE='55000'; END IF;
 PERFORM public.treasury_require_permission(NEW.checker_id);
 SELECT * INTO STRICT q FROM public.settlement_v11_recovery_receipt_requests WHERE id=NEW.id;
 SELECT * INTO STRICT s FROM public.settlements WHERE id=q.settlement_id;
 SELECT * INTO STRICT t FROM public.ledger_transactions WHERE id=NEW.journal_id;
 SELECT id INTO STRICT esc FROM public.ledger_accounts WHERE kind='escrow' AND listing_id=s.listing_id;
 SELECT id INTO STRICT ext FROM public.ledger_accounts WHERE kind='external' AND code='external:clearing';
 IF q.maker_id=NEW.checker_id OR NEW.settlement_id<>q.settlement_id OR s.status<>'posted' OR q.received_at<=s.posted_at
 OR t.status<>'posted' OR t.kind<>'settlement_late_recovery_receipt' OR t.created_by IS DISTINCT FROM NEW.checker_id
 OR t.reference IS DISTINCT FROM q.id::text OR t.idempotency_key<>'settlement-recovery-receipt:'||q.id::text OR t.reverses_transaction_id IS NOT NULL
 OR (SELECT count(*) FROM public.ledger_entries WHERE transaction_id=t.id)<>2
 OR NOT EXISTS(SELECT 1 FROM public.ledger_entries WHERE transaction_id=t.id AND account_id=esc AND amount_cents=q.amount_cents)
 OR NOT EXISTS(SELECT 1 FROM public.ledger_entries WHERE transaction_id=t.id AND account_id=ext AND amount_cents=-q.amount_cents)
 THEN RAISE EXCEPTION 'invalid late recovery receipt journal or independence' USING ERRCODE='23514'; END IF;
 RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION public.guard_v11_recovery_receipt() FROM PUBLIC,shehnat_api_trade;
CREATE TRIGGER guard_v11_recovery_receipt BEFORE INSERT ON public.settlement_v11_recovery_receipts FOR EACH ROW EXECUTE FUNCTION public.guard_v11_recovery_receipt();
CREATE FUNCTION public.claim_v11_recovery_receipt() RETURNS trigger
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 INSERT INTO public.external_incoming_payment_claims(account_namespace,normalized_reference,source_kind,source_id,journal_id)
 SELECT account_namespace,bank_reference,'settlement_late_recovery_receipt',id,NEW.journal_id
 FROM public.settlement_v11_recovery_receipt_requests WHERE id=NEW.id;
 RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION public.claim_v11_recovery_receipt() FROM PUBLIC,shehnat_api_trade;
CREATE TRIGGER claim_v11_recovery_receipt AFTER INSERT ON public.settlement_v11_recovery_receipts FOR EACH ROW EXECUTE FUNCTION public.claim_v11_recovery_receipt();

CREATE FUNCTION public.confirm_v11_recovery_receipt(p_actor uuid,p_request uuid,p_reason text) RETURNS jsonb
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp SET lock_timeout='1s' AS $$
DECLARE q public.settlement_v11_recovery_receipt_requests%ROWTYPE; r public.settlement_v11_recovery_receipts%ROWTYPE; ctx jsonb; j uuid;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 IF NOT public.v11_post_settlement_receipt_enabled() OR NOT public.sale_receipts_enabled() OR NOT public.internal_funding_enabled()
 THEN RAISE EXCEPTION 'post-settlement receipt disabled' USING ERRCODE='55000'; END IF;
 IF current_setting('transaction_isolation')<>'read committed' THEN RAISE EXCEPTION 'recovery receipt requires READ COMMITTED' USING ERRCODE='25001'; END IF;
 IF p_request IS NULL OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 THEN RAISE EXCEPTION 'invalid recovery confirmation' USING ERRCODE='22023'; END IF;
 SELECT * INTO STRICT q FROM public.settlement_v11_recovery_receipt_requests WHERE id=p_request;
 IF q.maker_id=p_actor THEN RAISE EXCEPTION 'independent recovery receipt checker required' USING ERRCODE='42501'; END IF;
 PERFORM public.lock_v11_recovery_receipt_sources(q.settlement_id);
 PERFORM public.treasury_require_permission(p_actor);
 IF NOT public.v11_post_settlement_receipt_enabled() OR NOT public.sale_receipts_enabled() OR NOT public.internal_funding_enabled()
 THEN RAISE EXCEPTION 'post-settlement receipt disabled' USING ERRCODE='55000'; END IF;
 SELECT * INTO r FROM public.settlement_v11_recovery_receipts WHERE id=q.id;
 IF FOUND THEN
  IF r.checker_id<>p_actor OR r.reason<>btrim(p_reason) THEN RAISE EXCEPTION 'recovery confirmation conflict' USING ERRCODE='40001'; END IF;
 ELSE
  -- Match existing receipt path's bank-account-before-ledger-key order.
  PERFORM 1 FROM public.sale_receiving_accounts WHERE account_ref=q.account_namespace AND is_active FOR UPDATE NOWAIT;
  IF NOT FOUND THEN RAISE EXCEPTION 'receiving account not approved' USING ERRCODE='23514'; END IF;
  IF NOT pg_try_advisory_xact_lock(hashtextextended('settlement-recovery-receipt:'||q.id::text,0)) THEN
   RAISE EXCEPTION 'recovery receipt journal key busy' USING ERRCODE='55P03'; END IF;
  PERFORM public.lock_v11_recovery_receipt_accounts(q.settlement_id);
  ctx:=public.validate_v11_recovery_receipt_request(q.settlement_id,q.shortfall_id,q.amount_cents,q.received_at,q.account_namespace,q.bank_reference,q.evidence_version_id);
  j:=public.ledger_post('settlement_late_recovery_receipt','settlement-recovery-receipt:'||q.id::text,
   jsonb_build_array(jsonb_build_object('account_id',ctx->>'externalAccountId','amount_cents',(-q.amount_cents)::text),
   jsonb_build_object('account_id',ctx->>'escrowAccountId','amount_cents',q.amount_cents::text)),q.id::text,NULL,p_actor);
  INSERT INTO public.settlement_v11_recovery_receipts(id,settlement_id,journal_id,checker_id,reason)
  VALUES(q.id,q.settlement_id,j,p_actor,btrim(p_reason)) RETURNING * INTO r;
  INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details)
  VALUES(p_actor,'user','settlement.recovery_receipt.confirm','settlement',q.settlement_id,jsonb_build_object('receiptId',r.id,'journalId',j,'amountCents',q.amount_cents::text));
 END IF;
 RETURN jsonb_build_object('receiptId',r.id,'settlementId',r.settlement_id,'journalId',r.journal_id,
 'amountCents',q.amount_cents::text,'confirmedAt',r.confirmed_at,'distributionAuthorized',false);
END $$;
REVOKE ALL ON FUNCTION public.confirm_v11_recovery_receipt(uuid,uuid,text) FROM PUBLIC,shehnat_api_trade;

-- Keep original receipt source behavior available; add a distinct verified
-- source with the same canonical shape consumed by 164 and 165.
ALTER FUNCTION public.v11_recovery_receipt_source(uuid) RENAME TO v11_legacy_recovery_receipt_source;
CREATE FUNCTION public.v11_recovery_receipt_source(p_receipt uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE result jsonb;
BEGIN
 IF NOT EXISTS(SELECT 1 FROM public.settlement_v11_recovery_receipts WHERE id=p_receipt)
 THEN RETURN public.v11_legacy_recovery_receipt_source(p_receipt); END IF;
 SELECT jsonb_build_object('receiptId',r.id,'requestId',q.id,'shipmentId',sh.id,'listingId',s.listing_id,
 'listingVersionId',s.listing_version_id,'saleId',sale.id,'saleKind',sale.sale_kind,'amountCents',q.amount_cents::text,
 'receivedAt',q.received_at,'journalId',t.id,'journalPostedAt',t.posted_at,'escrowAccountId',esc.id,'externalAccountId',ext.id,
 'bankAccountNamespace',c.account_namespace,'bankReference',c.normalized_reference,'evidenceVersionId',dv.id,
 'evidenceSha256',dv.sha256::text,'receiptMakerId',q.maker_id,'receiptCheckerId',r.checker_id)
 INTO result FROM public.settlement_v11_recovery_receipts r JOIN public.settlement_v11_recovery_receipt_requests q ON q.id=r.id
 JOIN public.settlements s ON s.id=r.settlement_id AND s.id=q.settlement_id
 JOIN public.shipment_sale_shortfalls f ON f.id=q.shortfall_id JOIN public.shipment_sales sale ON sale.id=f.sale_id
 JOIN public.shipments sh ON sh.id=sale.shipment_id AND sh.listing_version_id=s.listing_version_id
 JOIN public.ledger_accounts esc ON esc.listing_id=s.listing_id AND esc.kind='escrow'
 JOIN public.ledger_accounts ext ON ext.code='external:clearing' AND ext.kind='external'
 JOIN public.ledger_transactions t ON t.id=r.journal_id
 JOIN public.external_incoming_payment_claims c ON c.source_id=r.id AND c.source_kind='settlement_late_recovery_receipt' AND c.journal_id=t.id
 JOIN public.shipment_sale_evidence se ON se.shipment_id=sh.id AND se.document_version_id=q.evidence_version_id AND se.purpose='sale_receipt'
 JOIN public.document_versions dv ON dv.id=se.document_version_id AND dv.scan_status='clean'
 JOIN public.documents d ON d.id=dv.document_id AND d.status='active' AND d.document_type='sale_receipt'
 WHERE r.id=p_receipt AND s.status='posted' AND f.status='approved' AND sale.status='confirmed' AND sale.sale_kind='original'
 AND q.received_at>s.posted_at AND q.amount_cents<=f.amount_cents AND q.maker_id<>r.checker_id
 AND c.account_namespace=q.account_namespace AND c.normalized_reference=q.bank_reference
 AND t.kind='settlement_late_recovery_receipt' AND t.status='posted' AND t.created_by=r.checker_id
 AND t.reference=q.id::text AND t.idempotency_key='settlement-recovery-receipt:'||q.id::text AND t.reverses_transaction_id IS NULL
 AND NOT EXISTS(SELECT 1 FROM public.ledger_transactions z WHERE z.reverses_transaction_id=t.id AND z.status='posted')
 AND (SELECT count(*) FROM public.ledger_entries WHERE transaction_id=t.id)=2
 AND EXISTS(SELECT 1 FROM public.ledger_entries e WHERE e.transaction_id=t.id AND e.account_id=esc.id AND e.amount_cents=q.amount_cents)
 AND EXISTS(SELECT 1 FROM public.ledger_entries e WHERE e.transaction_id=t.id AND e.account_id=ext.id AND e.amount_cents=-q.amount_cents);
 IF result IS NULL THEN RAISE EXCEPTION 'verified recovery receipt required' USING ERRCODE='23514'; END IF;
 PERFORM public.assert_v11_recovery_original_source(qs.settlement_id,qs.shortfall_id)
 FROM public.settlement_v11_recovery_receipt_requests qs WHERE qs.id=p_receipt;
 RETURN result;
END $$;
REVOKE ALL ON FUNCTION public.v11_recovery_receipt_source(uuid) FROM PUBLIC,shehnat_api_trade;

-- Preserve the candidate's referential integrity for both existing and new
-- source types. No previously captured candidate or receipt is modified.
CREATE TABLE public.settlement_v11_recovery_receipt_identities(
 id uuid PRIMARY KEY,
 legacy_receipt_id uuid UNIQUE REFERENCES public.shipment_sale_receipts(id),
 recovery_receipt_id uuid UNIQUE REFERENCES public.settlement_v11_recovery_receipts(id),
 CHECK(num_nonnulls(legacy_receipt_id,recovery_receipt_id)=1 AND id=coalesce(legacy_receipt_id,recovery_receipt_id))
);
ALTER TABLE public.settlement_v11_recovery_receipt_identities ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.settlement_v11_recovery_receipt_identities FROM PUBLIC,shehnat_api_trade;
INSERT INTO public.settlement_v11_recovery_receipt_identities(id,legacy_receipt_id)
 SELECT receipt_id,receipt_id FROM public.settlement_v11_late_recovery_candidates;
CREATE TRIGGER immutable_v11_recovery_receipt_identity BEFORE UPDATE OR DELETE ON public.settlement_v11_recovery_receipt_identities FOR EACH ROW EXECUTE FUNCTION public.common_reject_mutation();
CREATE TRIGGER immutable_v11_recovery_receipt_identity_truncate BEFORE TRUNCATE ON public.settlement_v11_recovery_receipt_identities FOR EACH STATEMENT EXECUTE FUNCTION public.common_reject_mutation();
ALTER TABLE public.settlement_v11_late_recovery_candidates DROP CONSTRAINT settlement_v11_late_recovery_candidates_receipt_id_fkey;
ALTER TABLE public.settlement_v11_late_recovery_candidates ADD CONSTRAINT settlement_v11_late_recovery_candidates_receipt_id_fkey
 FOREIGN KEY(receipt_id) REFERENCES public.settlement_v11_recovery_receipt_identities(id);
CREATE OR REPLACE FUNCTION public.capture_v11_late_recovery(p_actor uuid,p_settlement uuid,p_receipt uuid,p_principal bigint,p_profit bigint,p_doc uuid)
RETURNS jsonb LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE s public.settlements%ROWTYPE; candidate jsonb; digest text; c public.settlement_v11_late_recovery_candidates%ROWTYPE;
BEGIN
 IF current_setting('transaction_isolation')<>'read committed' THEN RAISE EXCEPTION 'recovery requires READ COMMITTED'; END IF;
 IF (public.overrun_staff_capabilities(p_actor)->>'operations')::boolean IS DISTINCT FROM true THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 SELECT * INTO STRICT s FROM public.settlements WHERE id=p_settlement;
 PERFORM public.lock_v11_recovery_receipt_sources(s.id);
 IF (public.overrun_staff_capabilities(p_actor)->>'operations')::boolean IS DISTINCT FROM true THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 IF NOT pg_try_advisory_xact_lock(hashtextextended('settlement-late-recovery:'||p_receipt::text,0)) THEN RAISE EXCEPTION 'recovery journal key busy' USING ERRCODE='55P03'; END IF;
 PERFORM a.id FROM public.ledger_accounts a WHERE EXISTS(SELECT 1 FROM public.ledger_entries e
 WHERE e.account_id=a.id AND (e.transaction_id=s.ledger_transaction_id OR e.transaction_id=coalesce((SELECT journal_id FROM public.settlement_v11_recovery_receipts WHERE id=p_receipt),(SELECT ledger_transaction_id FROM public.shipment_sale_receipts WHERE id=p_receipt))))
 ORDER BY a.id FOR UPDATE OF a NOWAIT;
 candidate:=public.build_v11_late_recovery(p_settlement,p_receipt,p_principal,p_profit,p_doc);
 digest:=encode(sha256(convert_to(candidate::text,'UTF8')),'hex');
 INSERT INTO public.settlement_v11_recovery_receipt_identities(id,legacy_receipt_id,recovery_receipt_id)
 SELECT p_receipt,CASE WHEN EXISTS(SELECT 1 FROM public.settlement_v11_recovery_receipts WHERE id=p_receipt) THEN NULL ELSE p_receipt END,
 CASE WHEN EXISTS(SELECT 1 FROM public.settlement_v11_recovery_receipts WHERE id=p_receipt) THEN p_receipt ELSE NULL END
 ON CONFLICT(id) DO NOTHING;
 INSERT INTO public.settlement_v11_late_recovery_candidates(receipt_id,settlement_id,maker_id,candidate,candidate_hash)
 VALUES(p_receipt,p_settlement,p_actor,candidate,digest) ON CONFLICT(receipt_id) DO NOTHING RETURNING * INTO c;
 IF NOT FOUND THEN
  SELECT * INTO STRICT c FROM public.settlement_v11_late_recovery_candidates WHERE receipt_id=p_receipt;
  IF c.candidate_hash<>digest OR c.maker_id<>p_actor THEN RAISE EXCEPTION 'recovery candidate conflict' USING ERRCODE='40001'; END IF;
 ELSE
  INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details)
  VALUES(p_actor,'user','settlement.late_recovery.capture','settlement',s.id,jsonb_build_object('receiptId',p_receipt,'candidateHash',digest));
 END IF;
 RETURN jsonb_build_object('receiptId',c.receipt_id,'candidateHash',c.candidate_hash,'candidate',c.candidate,'createdAt',c.created_at);
END $$;
-- Reparse the stable builder to bind the new verified-source function rather
-- than any cached plan of the renamed legacy function.
CREATE OR REPLACE FUNCTION public.build_v11_late_recovery(p_settlement uuid,p_receipt uuid,p_principal bigint,p_profit bigint,p_classification_doc uuid)
RETURNS jsonb LANGUAGE plpgsql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE s public.settlements%ROWTYPE; v public.settlement_versions%ROWTYPE; src jsonb; rows jsonb;
 sh public.listing_shareholder_approvals%ROWTYPE; l public.listings%ROWTYPE; bps integer; buyer uuid; manager uuid;
 classification jsonb; original_party uuid; original_source jsonb; calc jsonb;
BEGIN
 SELECT * INTO STRICT s FROM public.settlements WHERE id=p_settlement;
 IF s.status<>'posted' THEN RAISE EXCEPTION 'original posted settlement required' USING ERRCODE='55000'; END IF;
 SELECT * INTO STRICT v FROM public.settlement_versions WHERE id=s.approved_version_id AND settlement_id=s.id;
 SELECT * INTO STRICT l FROM public.listings WHERE id=s.listing_id;
 src:=public.v11_recovery_receipt_source(p_receipt);
 IF src->>'listingVersionId' IS DISTINCT FROM s.listing_version_id::text
 OR (src->>'journalPostedAt')::timestamptz<=s.posted_at OR (src->>'receivedAt')::timestamptz<=s.posted_at
 THEN RAISE EXCEPTION 'receipt is not a post-settlement recovery' USING ERRCODE='23514'; END IF;
 -- The existing correction source validates the entire original journal. For
 -- Treasury-only settlements without a positive participant distribution,
 -- fail closed until a general posted-source validator is accepted.
 SELECT beneficiary_party_id INTO original_party FROM public.settlement_distributions
 WHERE settlement_version_id=v.id AND beneficiary_party_id IS NOT NULL ORDER BY id LIMIT 1;
 IF original_party IS NULL THEN RAISE EXCEPTION 'original journal validation unavailable' USING ERRCODE='55000'; END IF;
 original_source:=public.settlement_correction_v11_source(s.id,original_party);
 IF EXISTS(SELECT 1 FROM public.settlement_allocations a JOIN public.contributions c ON c.id=a.contribution_id
 WHERE a.settlement_version_id=v.id AND (a.capital_cents<>c.amount_cents OR c.listing_version_id<>s.listing_version_id
 OR EXISTS(SELECT 1 FROM public.contribution_refunds f WHERE f.contribution_id=c.id)))
 OR EXISTS(SELECT 1 FROM public.contributions c WHERE c.listing_version_id=s.listing_version_id
 AND NOT EXISTS(SELECT 1 FROM public.contribution_refunds f WHERE f.contribution_id=c.id)
 AND NOT EXISTS(SELECT 1 FROM public.settlement_allocations a WHERE a.settlement_version_id=v.id AND a.contribution_id=c.id))
 THEN RAISE EXCEPTION 'original allocation source mismatch' USING ERRCODE='23514'; END IF;
 SELECT jsonb_agg(jsonb_build_object('id',c.id,'source',c.source,'party_id',c.party_id,'amount_cents',a.capital_cents::text) ORDER BY c.id)
 INTO rows FROM public.settlement_allocations a JOIN public.contributions c ON c.id=a.contribution_id WHERE a.settlement_version_id=v.id;
 IF (SELECT coalesce(sum((x->>'amount_cents')::numeric),0) FROM jsonb_array_elements(rows) x)<>v.capital_cents
 THEN RAISE EXCEPTION 'original capital mismatch' USING ERRCODE='23514'; END IF;
 SELECT * INTO sh FROM public.listing_shareholder_approvals WHERE listing_version_id=s.listing_version_id;
 IF FOUND THEN
  IF sh.rule_version_id<>v.financial_rule_version_id THEN RAISE EXCEPTION 'pinned shareholder rule mismatch'; END IF;
  bps:=sh.shareholder_share_bps;buyer:=sh.buyer_party_id;
  IF sh.manager_shareholder THEN manager:=l.manager_party_id; END IF;
 END IF;
 calc:=public.calculate_v11_late_recovery(rows,(src->>'amountCents')::bigint,bps,buyer,manager,p_principal,p_profit);
 IF p_principal IS NOT NULL OR p_profit IS NOT NULL THEN
  SELECT jsonb_build_object('documentVersionId',dv.id,'sha256',dv.sha256::text,'assertedPrincipalCents',p_principal::text,'assertedProfitCents',p_profit::text)
  INTO classification FROM public.document_versions dv JOIN public.documents d ON d.id=dv.document_id
  WHERE dv.id=p_classification_doc AND dv.scan_status='clean' AND d.status='active'
  AND EXISTS(SELECT 1 FROM public.document_links dl WHERE dl.document_version_id=dv.id AND dl.listing_version_id=s.listing_version_id);
  IF classification IS NULL THEN RAISE EXCEPTION 'listing-bound treasury classification evidence required' USING ERRCODE='23514'; END IF;
 ELSIF p_classification_doc IS NOT NULL THEN RAISE EXCEPTION 'unexpected classification document'; END IF;
 RETURN jsonb_build_object('policy','SHEHNAT-FBR-001-v1.1','originalSettlementId',s.id,'originalVersionId',v.id,
 'originalJournalId',s.ledger_transaction_id,'originalSourceHash',encode(sha256(convert_to(original_source::text,'UTF8')),'hex'),
 'receipt',src,'originalContributions',rows,'classification',classification,'calculation',calc,
 'classificationAttestationPending',classification IS NOT NULL,'financialApproval',false,'postingAuthorized',false);
END $$;
COMMIT;
