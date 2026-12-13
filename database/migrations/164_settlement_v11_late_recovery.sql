BEGIN;
-- 159: independently verified receipt source and exact original contribution
-- allocation for late recovery. No financial posting or receipt gate changes.
CREATE FUNCTION public.calculate_v11_late_recovery(p_rows jsonb,p_amount bigint,p_bps integer,
 p_buyer uuid,p_manager uuid,p_principal bigint,p_profit bigint) RETURNS jsonb
LANGUAGE plpgsql IMMUTABLE SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE cap numeric; alloc jsonb; treasury numeric; participants numeric; share numeric:=0; reserve numeric:=0;
 beneficiaries jsonb:='[]'::jsonb; half numeric; profit numeric:=0;
BEGIN
 IF p_amount IS NULL OR p_amount<=0 OR jsonb_typeof(p_rows) IS DISTINCT FROM 'array'
 OR jsonb_array_length(p_rows) NOT BETWEEN 1 AND 5000
 OR (p_bps IS NULL AND (p_buyer IS NOT NULL OR p_manager IS NOT NULL))
 OR (p_bps IS NOT NULL AND (p_bps NOT BETWEEN 0 AND 10000 OR (p_buyer IS NULL AND p_manager IS NULL)))
 THEN RAISE EXCEPTION 'invalid recovery inputs' USING ERRCODE='22023'; END IF;
 IF EXISTS(SELECT 1 FROM jsonb_array_elements(p_rows) x WHERE jsonb_typeof(x) IS DISTINCT FROM 'object'
 OR jsonb_typeof(x->'id') IS DISTINCT FROM 'string' OR (x->>'id') !~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
 OR coalesce(x->>'source','') NOT IN ('investor','manager','treasury')
 OR jsonb_typeof(x->'amount_cents') IS DISTINCT FROM 'string' OR (x->>'amount_cents') !~ '^[1-9][0-9]{0,18}$'
 OR CASE WHEN x->>'source'='treasury' THEN x->'party_id' IS DISTINCT FROM 'null'::jsonb
 ELSE jsonb_typeof(x->'party_id') IS DISTINCT FROM 'string' OR (x->>'party_id') !~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' END)
 THEN RAISE EXCEPTION 'invalid recovery contribution' USING ERRCODE='22023'; END IF;
 SELECT sum((x->>'amount_cents')::numeric) INTO cap FROM jsonb_array_elements(p_rows) x;
 IF cap>9223372036854775807 OR (SELECT count(DISTINCT x->>'id') FROM jsonb_array_elements(p_rows) x)<>jsonb_array_length(p_rows)
 THEN RAISE EXCEPTION 'invalid recovery capital or duplicate contribution' USING ERRCODE='22023'; END IF;
 WITH src AS (SELECT (x->>'id')::uuid id,x->>'source' source,x->>'party_id' party_id,(x->>'amount_cents')::numeric capital
 FROM jsonb_array_elements(p_rows) x),
 quotas AS (SELECT *,div(p_amount::numeric*capital,cap) base,mod(p_amount::numeric*capital,cap) rem FROM src),
 ranks AS (SELECT *,row_number() OVER(ORDER BY rem DESC,id) rn,p_amount-sum(base) OVER() leftover FROM quotas),
 amounts AS (SELECT *,base+CASE WHEN rn<=leftover THEN 1 ELSE 0 END amount FROM ranks)
 SELECT jsonb_agg(jsonb_build_object('id',id,'source',source,'partyId',party_id,'amount',amount::bigint::text) ORDER BY id),
 coalesce(sum(amount) FILTER(WHERE source='treasury'),0),coalesce(sum(amount) FILTER(WHERE source<>'treasury'),0)
 INTO alloc,treasury,participants FROM amounts;
 IF p_bps IS NOT NULL AND treasury>0 THEN
  IF p_principal IS NULL OR p_profit IS NULL OR p_principal<0 OR p_profit<0 OR p_principal::numeric+p_profit<>treasury
  THEN RAISE EXCEPTION 'treasury classification mismatch' USING ERRCODE='23514'; END IF;
  profit:=p_profit;share:=div(profit*p_bps,10000);reserve:=profit-share;
  IF p_buyer IS NOT NULL AND p_manager IS NOT NULL AND p_buyer<>p_manager THEN
   half:=div(share,2);
   IF share-half>0 THEN beneficiaries:=beneficiaries||jsonb_build_array(jsonb_build_object('partyId',p_buyer,'amount',(share-half)::bigint::text)); END IF;
   IF half>0 THEN beneficiaries:=beneficiaries||jsonb_build_array(jsonb_build_object('partyId',p_manager,'amount',half::bigint::text)); END IF;
  ELSIF share>0 THEN beneficiaries:=jsonb_build_array(jsonb_build_object('partyId',coalesce(p_buyer,p_manager),'amount',share::bigint::text)); END IF;
 ELSIF p_principal IS NOT NULL OR p_profit IS NOT NULL THEN
  RAISE EXCEPTION 'unexpected treasury classification' USING ERRCODE='22023';
 END IF;
 IF participants+treasury<>p_amount OR treasury-share-reserve<0 THEN RAISE EXCEPTION 'recovery conservation failure'; END IF;
 RETURN jsonb_build_object('amount',p_amount::text,'allocations',alloc,'treasuryPayout',(treasury-share-reserve)::bigint::text,
 'treasuryProfit',profit::bigint::text,'shareholder',share::bigint::text,'reserve',reserve::bigint::text,
 'shareholderBeneficiaries',beneficiaries,'fee','0','managerShare','0','offsetApplied',false,'postingAuthorized',false);
END $$;
REVOKE ALL ON FUNCTION public.calculate_v11_late_recovery(jsonb,bigint,integer,uuid,uuid,bigint,bigint) FROM PUBLIC,shehnat_api_trade;

-- Verified incoming money only: exact receipt/request, bank claim, evidence
-- and unreversed posted journal. This does not create a new incoming payment.
CREATE FUNCTION public.v11_recovery_receipt_source(p_receipt uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE result jsonb;
BEGIN
 SELECT jsonb_build_object('receiptId',r.id,'requestId',q.id,'shipmentId',r.shipment_id,'listingId',l.id,
 'listingVersionId',sh.listing_version_id,'saleId',r.sale_id,'saleKind',s.sale_kind,'amountCents',r.amount_cents::text,
 'receivedAt',r.received_at,'journalId',t.id,'journalPostedAt',t.posted_at,'escrowAccountId',esc.id,
 'externalAccountId',r.external_account_id,'bankAccountNamespace',c.account_namespace,'bankReference',c.normalized_reference,
 'evidenceVersionId',dv.id,'evidenceSha256',dv.sha256::text,'receiptMakerId',q.created_by,'receiptCheckerId',q.decided_by)
 INTO result
 FROM public.shipment_sale_receipts r JOIN public.shipment_receipt_requests q ON q.posted_receipt_id=r.id
 JOIN public.shipment_sales s ON s.id=r.sale_id AND s.shipment_id=r.shipment_id
 JOIN public.shipments sh ON sh.id=r.shipment_id JOIN public.listing_versions lv ON lv.id=sh.listing_version_id
 JOIN public.listings l ON l.id=lv.listing_id
 JOIN public.ledger_accounts esc ON esc.listing_id=l.id AND esc.kind='escrow'
 JOIN public.ledger_accounts ext ON ext.id=r.external_account_id AND ext.kind='external'
 JOIN public.ledger_transactions t ON t.id=r.ledger_transaction_id
 JOIN public.external_incoming_payment_claims c ON c.source_kind='shipment_receipt' AND c.source_id=r.id AND c.journal_id=t.id
 JOIN public.sale_external_payment_registry reg ON reg.receipt_id=r.id AND reg.receiving_account_ref=q.receiving_account_ref
 AND reg.external_reference=q.external_reference
 JOIN public.shipment_sale_evidence se ON se.document_version_id=q.evidence_version_id AND se.shipment_id=r.shipment_id AND se.purpose='sale_receipt'
 JOIN public.document_versions dv ON dv.id=se.document_version_id AND dv.scan_status='clean'
 JOIN public.documents d ON d.id=dv.document_id AND d.status='active' AND d.document_type='sale_receipt'
 WHERE r.id=p_receipt AND q.status='confirmed' AND q.sale_id=r.sale_id AND q.amount_cents=r.amount_cents
 AND q.received_at=r.received_at AND q.external_reference=r.receipt_reference AND q.decided_by=r.created_by
 AND q.created_by<>q.decided_by AND s.status='confirmed'
 AND c.account_namespace=q.receiving_account_ref AND c.normalized_reference=lower(btrim(q.external_reference))
 AND t.kind='shipment_sale_receipt' AND t.status='posted' AND t.created_by=r.created_by AND t.reference=q.id::text
 AND t.idempotency_key='sale-receipt:'||q.id::text AND t.reverses_transaction_id IS NULL
 AND NOT EXISTS(SELECT 1 FROM public.ledger_transactions z WHERE z.reverses_transaction_id=t.id AND z.status='posted')
 AND (SELECT count(*) FROM public.ledger_entries e WHERE e.transaction_id=t.id)=2
 AND EXISTS(SELECT 1 FROM public.ledger_entries e WHERE e.transaction_id=t.id AND e.account_id=esc.id AND e.amount_cents=r.amount_cents)
 AND EXISTS(SELECT 1 FROM public.ledger_entries e WHERE e.transaction_id=t.id AND e.account_id=ext.id AND e.amount_cents=-r.amount_cents);
 IF result IS NULL THEN RAISE EXCEPTION 'verified recovery receipt required' USING ERRCODE='23514'; END IF;
 RETURN result;
END $$;
REVOKE ALL ON FUNCTION public.v11_recovery_receipt_source(uuid) FROM PUBLIC,shehnat_api_trade;

-- Post-settlement allocation uses original allocation rows, not current
-- contributions. Restrict to explicitly pinned v1.1 and exact original
-- settlement journal; pre-settlement receipt is not a separate distribution.
CREATE FUNCTION public.build_v11_late_recovery(p_settlement uuid,p_receipt uuid,p_principal bigint,p_profit bigint,p_classification_doc uuid)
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
REVOKE ALL ON FUNCTION public.build_v11_late_recovery(uuid,uuid,bigint,bigint,uuid) FROM PUBLIC,shehnat_api_trade;

CREATE TABLE public.settlement_v11_late_recovery_candidates(
 receipt_id uuid PRIMARY KEY REFERENCES public.shipment_sale_receipts(id),
 settlement_id uuid NOT NULL REFERENCES public.settlements(id),
 maker_id uuid NOT NULL REFERENCES public.users(id),
 candidate jsonb NOT NULL CHECK(jsonb_typeof(candidate)='object'),
 candidate_hash text NOT NULL CHECK(candidate_hash=encode(sha256(convert_to(candidate::text,'UTF8')),'hex')),
 created_at timestamptz NOT NULL DEFAULT clock_timestamp(),
 CHECK(candidate#>>'{receipt,receiptId}' IS NOT DISTINCT FROM receipt_id::text),
 CHECK(candidate->>'originalSettlementId' IS NOT DISTINCT FROM settlement_id::text),
 CHECK(candidate->'postingAuthorized' IS NOT DISTINCT FROM 'false'::jsonb AND candidate->'financialApproval' IS NOT DISTINCT FROM 'false'::jsonb)
);
ALTER TABLE public.settlement_v11_late_recovery_candidates ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.settlement_v11_late_recovery_candidates FROM PUBLIC,shehnat_api_trade;
CREATE TRIGGER immutable_v11_late_recovery BEFORE UPDATE OR DELETE ON public.settlement_v11_late_recovery_candidates FOR EACH ROW EXECUTE FUNCTION public.common_reject_mutation();
CREATE TRIGGER immutable_v11_late_recovery_truncate BEFORE TRUNCATE ON public.settlement_v11_late_recovery_candidates FOR EACH STATEMENT EXECUTE FUNCTION public.common_reject_mutation();
CREATE FUNCTION public.capture_v11_late_recovery(p_actor uuid,p_settlement uuid,p_receipt uuid,p_principal bigint,p_profit bigint,p_doc uuid)
RETURNS jsonb LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE s public.settlements%ROWTYPE; candidate jsonb; digest text; c public.settlement_v11_late_recovery_candidates%ROWTYPE;
BEGIN
 IF current_setting('transaction_isolation')<>'read committed' THEN RAISE EXCEPTION 'recovery requires READ COMMITTED'; END IF;
 IF (public.overrun_staff_capabilities(p_actor)->>'operations')::boolean IS DISTINCT FROM true THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 SELECT * INTO STRICT s FROM public.settlements WHERE id=p_settlement;
 PERFORM 1 FROM public.listings WHERE id=s.listing_id FOR UPDATE;
 PERFORM a.id FROM public.ledger_accounts a WHERE EXISTS(SELECT 1 FROM public.ledger_entries e
 WHERE e.account_id=a.id AND (e.transaction_id=s.ledger_transaction_id OR e.transaction_id=(SELECT ledger_transaction_id FROM public.shipment_sale_receipts WHERE id=p_receipt)))
 ORDER BY a.id FOR UPDATE OF a;
 candidate:=public.build_v11_late_recovery(p_settlement,p_receipt,p_principal,p_profit,p_doc);
 digest:=encode(sha256(convert_to(candidate::text,'UTF8')),'hex');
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
REVOKE ALL ON FUNCTION public.capture_v11_late_recovery(uuid,uuid,uuid,bigint,bigint,uuid) FROM PUBLIC,shehnat_api_trade;
COMMIT;
