BEGIN;
-- Provisional identity. Separate diagnostic evidence; never a financial proposal.
CREATE TABLE public.settlement_diagnostic_revisions(
 id uuid PRIMARY KEY DEFAULT uuidv7(), listing_id uuid NOT NULL REFERENCES public.listings(id), listing_version_id uuid NOT NULL,
 revision integer NOT NULL CHECK(revision>0), captured_by uuid NOT NULL REFERENCES public.users(id), captured_at timestamptz NOT NULL DEFAULT statement_timestamp(),
 evidence jsonb NOT NULL CHECK(jsonb_typeof(evidence)='object'), evidence_hash text NOT NULL CHECK(evidence_hash ~ '^[0-9a-f]{64}$'),
 FOREIGN KEY(listing_version_id,listing_id) REFERENCES public.listing_versions(id,listing_id), UNIQUE(listing_id,revision),
 CHECK(evidence->>'executionEnabled' IS NOT DISTINCT FROM 'false'), CHECK(evidence->>'eligibleForApproval' IS NOT DISTINCT FROM 'false'));
ALTER TABLE public.settlement_diagnostic_revisions ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.settlement_diagnostic_revisions FROM PUBLIC;
CREATE TRIGGER immutable_settlement_diagnostic BEFORE UPDATE OR DELETE ON public.settlement_diagnostic_revisions FOR EACH ROW EXECUTE FUNCTION public.common_reject_mutation();
CREATE FUNCTION public.capture_settlement_diagnostic(p_actor uuid,p_listing uuid,p_expected_revision integer) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE l public.listings%ROWTYPE; prior integer; snapshot jsonb; saved public.settlement_diagnostic_revisions%ROWTYPE;
BEGIN
 IF current_setting('transaction_isolation') NOT IN ('repeatable read','serializable') THEN RAISE EXCEPTION 'consistent snapshot required' USING ERRCODE='25001'; END IF;
 IF (public.overrun_staff_capabilities(p_actor)->>'operations')::boolean IS DISTINCT FROM true THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 IF p_expected_revision IS NULL OR p_expected_revision<0 THEN RAISE EXCEPTION 'invalid revision' USING ERRCODE='22023'; END IF;
 SELECT * INTO l FROM public.listings WHERE id=p_listing FOR UPDATE;
 IF NOT FOUND OR l.approved_version_id IS NULL THEN RAISE EXCEPTION 'approved listing unavailable' USING ERRCODE='P0002'; END IF;
 SELECT coalesce(max(revision),0) INTO prior FROM public.settlement_diagnostic_revisions WHERE listing_id=l.id;
 IF prior<>p_expected_revision THEN RAISE EXCEPTION 'stale revision' USING ERRCODE='40001'; END IF;
 SELECT jsonb_build_object('listingId',l.id,'listingVersionId',l.approved_version_id,'listingVersion',l.version,'listingStatus',l.status,
 'capitalCents',(SELECT coalesce(sum(amount_cents),0)::text FROM public.contributions WHERE listing_id=l.id),
 'refundCents',(SELECT coalesce(sum(amount_cents),0)::text FROM public.contribution_refunds WHERE listing_id=l.id),
 'receiptCents',(SELECT coalesce(sum(r.amount_cents),0)::text FROM public.shipment_sale_receipts r JOIN public.shipments s ON s.id=r.shipment_id WHERE s.listing_version_id=l.approved_version_id),
 'expenseCents',(SELECT coalesce(sum(e.amount_cents),0)::text FROM public.expense_payments e JOIN public.shipment_expenses x ON x.id=e.expense_id JOIN public.shipments s ON s.id=x.shipment_id WHERE s.listing_version_id=l.approved_version_id),
 'escrowCents',(SELECT b.balance_cents::text FROM public.ledger_accounts a JOIN public.ledger_balances b ON b.account_id=a.id WHERE a.listing_id=l.id AND a.kind='escrow'),
 'financialRuleVersionId',v.financial_rule_version_id,'ruleStatus',r.status,'executionEnabled',false,'eligibleForApproval',false,'coverage','aggregate_diagnostic_only')
 INTO snapshot FROM public.listing_versions v JOIN public.financial_rule_versions r ON r.id=v.financial_rule_version_id WHERE v.id=l.approved_version_id;
 INSERT INTO public.settlement_diagnostic_revisions(listing_id,listing_version_id,revision,captured_by,evidence,evidence_hash)
 VALUES(l.id,l.approved_version_id,prior+1,p_actor,snapshot,encode(sha256(convert_to(snapshot::text,'UTF8')),'hex')) RETURNING * INTO saved;
 RETURN jsonb_build_object('id',saved.id,'revision',saved.revision,'evidenceHash',saved.evidence_hash,'executionEnabled',false,'eligibleForApproval',false);
END $$;
REVOKE ALL ON FUNCTION public.capture_settlement_diagnostic(uuid,uuid,integer) FROM PUBLIC;
-- No application or worker grant.
COMMIT;
