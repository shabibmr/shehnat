BEGIN;
-- Candidate 154: DB-derived, immutable liability evidence. Not a reservation or a payable execution grant.
-- Historical 007 and 152 records are preserved. No approved rule is published or modified.
CREATE TABLE public.settlement_expense_liability_evidence(
 diagnostic_id uuid PRIMARY KEY,
 preparation_hash text NOT NULL,
 financial_rule_version_id uuid NOT NULL REFERENCES public.financial_rule_versions(id),
 evidence jsonb NOT NULL CHECK(jsonb_typeof(evidence)='object'),
 evidence_hash text NOT NULL CHECK(evidence_hash ~ '^[0-9a-f]{64}$'),
 captured_at timestamptz NOT NULL DEFAULT clock_timestamp(),
 FOREIGN KEY(diagnostic_id,preparation_hash) REFERENCES public.settlement_preparation_evidence(diagnostic_id,evidence_hash),
 CHECK(evidence_hash=encode(sha256(convert_to(evidence::text,'UTF8')),'hex')),
 CHECK(evidence->'financialRuleVersionId' IS NOT DISTINCT FROM to_jsonb(financial_rule_version_id)),
 CHECK(evidence->'executionEnabled' IS NOT DISTINCT FROM 'false'::jsonb AND evidence->'retentionEnforced' IS NOT DISTINCT FROM 'false'::jsonb)
);
ALTER TABLE public.settlement_expense_liability_evidence ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.settlement_expense_liability_evidence FROM PUBLIC,shehnat_api_trade;
CREATE TRIGGER immutable_settlement_liabilities BEFORE UPDATE OR DELETE ON public.settlement_expense_liability_evidence
 FOR EACH ROW EXECUTE FUNCTION public.common_reject_mutation();
CREATE TRIGGER immutable_settlement_liabilities_truncate BEFORE TRUNCATE ON public.settlement_expense_liability_evidence
 FOR EACH STATEMENT EXECUTE FUNCTION public.common_reject_mutation();

CREATE FUNCTION public.settlement_expense_liability_snapshot(p_listing uuid,p_version uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE l public.listings%ROWTYPE; v public.listing_versions%ROWTYPE; r public.financial_rule_versions%ROWTYPE;
 esc uuid; balance numeric; items jsonb; approved numeric; paid numeric; unpaid numeric; invalid_count integer; pending_count integer;
BEGIN
 SELECT * INTO STRICT l FROM public.listings WHERE id=p_listing;
 IF l.approved_version_id IS DISTINCT FROM p_version THEN RAISE EXCEPTION 'stale listing version' USING ERRCODE='40001'; END IF;
 SELECT * INTO STRICT v FROM public.listing_versions WHERE id=p_version AND listing_id=p_listing;
 SELECT * INTO STRICT r FROM public.financial_rule_versions WHERE id=v.financial_rule_version_id;
 SELECT a.id,b.balance_cents INTO esc,balance FROM public.ledger_accounts a JOIN public.ledger_balances b ON b.account_id=a.id
 WHERE a.kind='escrow' AND a.listing_id=l.id;
 IF esc IS NULL OR balance IS NULL THEN RAISE EXCEPTION 'escrow evidence unavailable' USING ERRCODE='23514'; END IF;
 WITH source AS (
 SELECT e.id,e.shipment_id,e.version,e.status,e.expense_kind,e.created_by,e.approved_by,e.evidence_version_id,
 e.actual_amount_cents::numeric amount,coalesce(p.amount_cents,0)::numeric paid,p.id payment_id,p.ledger_transaction_id,p.created_by paid_by,
 (e.actual_amount_cents IS NOT NULL AND e.approved_by IS NOT NULL AND e.approved_by<>e.created_by
 AND public.expense_evidence_valid(e.evidence_version_id,l.manager_party_id)) approval_valid,
 CASE WHEN e.status='approved' THEN p.id IS NULL
 WHEN e.status='closed' THEN p.id IS NOT NULL AND p.amount_cents=e.actual_amount_cents AND
  EXISTS(SELECT 1 FROM public.ledger_transactions t WHERE t.id=p.ledger_transaction_id AND t.status='posted'
   AND t.kind='shipment_expense_payment' AND t.reference=e.id::text AND t.created_by=p.created_by AND t.reverses_transaction_id IS NULL)
  AND (SELECT count(*) FROM public.ledger_entries x WHERE x.transaction_id=p.ledger_transaction_id)=2
  AND EXISTS(SELECT 1 FROM public.ledger_entries x WHERE x.transaction_id=p.ledger_transaction_id AND x.account_id=esc AND x.amount_cents=-p.amount_cents)
  AND EXISTS(SELECT 1 FROM public.ledger_entries x JOIN public.ledger_accounts a ON a.id=x.account_id
    WHERE x.transaction_id=p.ledger_transaction_id AND x.account_id=p.external_account_id AND a.kind='external' AND x.amount_cents=p.amount_cents)
  AND NOT EXISTS(SELECT 1 FROM public.ledger_transactions t WHERE t.reverses_transaction_id=p.ledger_transaction_id AND t.status='posted')
 ELSE false END payment_valid
 FROM public.shipment_expenses e JOIN public.shipments sh ON sh.id=e.shipment_id
 LEFT JOIN public.expense_payments p ON p.expense_id=e.id
 WHERE sh.listing_version_id=v.id AND e.status IN ('approved','closed') ORDER BY e.id LIMIT 5001
 ) SELECT coalesce(jsonb_agg(jsonb_build_object('expenseId',s.id,'shipmentId',s.shipment_id,'version',s.version,'status',s.status,
 'expenseKind',s.expense_kind,'makerId',s.created_by,'approverId',s.approved_by,'evidenceVersionId',s.evidence_version_id,
 'approvedCents',s.amount::text,'paidCents',s.paid::text,'outstandingCents',(s.amount-s.paid)::text,
 'paymentId',s.payment_id,'journalId',s.ledger_transaction_id,'paidBy',s.paid_by,'approvalEvidenceValid',s.approval_valid,'paymentEvidenceValid',s.payment_valid) ORDER BY s.id),'[]'::jsonb),
 coalesce(sum(s.amount),0),coalesce(sum(s.paid),0),coalesce(sum(s.amount-s.paid),0),
 count(*) FILTER(WHERE s.approval_valid IS DISTINCT FROM true OR s.payment_valid IS DISTINCT FROM true OR s.amount<s.paid)::integer
 INTO items,approved,paid,unpaid,invalid_count FROM source s;
 IF jsonb_array_length(items)>5000 THEN RAISE EXCEPTION 'liability evidence capacity exceeded' USING ERRCODE='22023'; END IF;
 SELECT count(*) INTO pending_count FROM public.shipment_expenses e JOIN public.shipments sh ON sh.id=e.shipment_id
 WHERE sh.listing_version_id=v.id AND e.status IN ('planned','proposed');
 RETURN jsonb_build_object('listingId',l.id,'listingVersionId',v.id,'listingVersion',l.version,
 'financialRuleVersionId',r.id,'calculationVersion',r.calculation_version,'ruleStatus',r.status,
 'ruleParametersHash',encode(sha256(convert_to(r.parameters::text,'UTF8')),'hex'),
 'termsHash',encode(sha256(convert_to(v.terms_snapshot::text,'UTF8')),'hex'),
 'candidatePolicy','SHEHNAT-FBR-001-v1.1','policyActivationVerified',false,
 'approvedCostCents',approved::text,'paidCostCents',paid::text,'unpaidCostCents',unpaid::text,
 'escrowCents',balance::text,'escrowAccountId',esc,'candidateRetentionCents',unpaid::text,
 'candidateUnprotectedCashCents',(balance-unpaid)::text,'insufficientRetentionCash',balance<unpaid,
 'invalidEvidenceCount',invalid_count,'pendingExpenseCount',pending_count,'items',items,
 'executionEnabled',false,'retentionEnforced',false);
END $$;
REVOKE ALL ON FUNCTION public.settlement_expense_liability_snapshot(uuid,uuid) FROM PUBLIC;
-- Operator-only capture. Listing lock already held by aggregate capture, no reverse child locks.
CREATE FUNCTION public.capture_settlement_expense_liability_evidence(p_actor uuid,p_diagnostic uuid,p_hash text) RETURNS jsonb
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE d public.settlement_diagnostic_revisions%ROWTYPE; p public.settlement_preparation_evidence%ROWTYPE;
 snap jsonb; digest text; prior public.settlement_expense_liability_evidence%ROWTYPE;
BEGIN
 IF current_setting('transaction_isolation') NOT IN ('repeatable read','serializable') THEN RAISE EXCEPTION 'consistent capture required' USING ERRCODE='25001'; END IF;
 IF (public.overrun_staff_capabilities(p_actor)->>'operations')::boolean IS DISTINCT FROM true THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 SELECT * INTO STRICT p FROM public.settlement_preparation_evidence WHERE diagnostic_id=p_diagnostic;
 SELECT * INTO STRICT d FROM public.settlement_diagnostic_revisions WHERE id=p_diagnostic;
 IF d.captured_by<>p_actor OR p.evidence_hash IS DISTINCT FROM p_hash THEN RAISE EXCEPTION 'preparation identity mismatch' USING ERRCODE='42501'; END IF;
 PERFORM 1 FROM public.listings WHERE id=p.listing_id FOR SHARE;
 IF EXISTS(SELECT 1 FROM public.settlement_diagnostic_revisions n WHERE n.listing_id=p.listing_id AND n.revision>d.revision) THEN RAISE EXCEPTION 'stale preparation' USING ERRCODE='40001'; END IF;
 snap:=public.settlement_expense_liability_snapshot(p.listing_id,p.listing_version_id);
 IF snap->>'listingVersion' IS DISTINCT FROM d.evidence->>'listingVersion' OR snap->>'financialRuleVersionId' IS DISTINCT FROM d.evidence->>'financialRuleVersionId'
 OR snap->>'escrowCents' IS DISTINCT FROM d.evidence->>'escrowCents' OR snap->>'paidCostCents' IS DISTINCT FROM d.evidence->>'expenseCents'
 OR snap->>'ruleParametersHash' IS DISTINCT FROM p.evidence#>>'{snapshot,listing,rule_parameters_hash}'
 OR snap->>'termsHash' IS DISTINCT FROM p.evidence#>>'{snapshot,listing,terms_hash}' THEN RAISE EXCEPTION 'liability preparation mismatch' USING ERRCODE='40001'; END IF;
 digest:=encode(sha256(convert_to(snap::text,'UTF8')),'hex');
 SELECT * INTO prior FROM public.settlement_expense_liability_evidence WHERE diagnostic_id=d.id;
 IF FOUND THEN
  IF prior.preparation_hash<>p_hash OR prior.evidence_hash<>digest THEN RAISE EXCEPTION 'liability evidence changed' USING ERRCODE='40001'; END IF;
 ELSE
  INSERT INTO public.settlement_expense_liability_evidence(diagnostic_id,preparation_hash,financial_rule_version_id,evidence,evidence_hash)
  VALUES(d.id,p_hash,(snap->>'financialRuleVersionId')::uuid,snap,digest);
 END IF;
 RETURN jsonb_build_object('diagnosticId',d.id,'liabilityHash',digest,'executionEnabled',false,'retentionEnforced',false);
END $$;
REVOKE ALL ON FUNCTION public.capture_settlement_expense_liability_evidence(uuid,uuid,text) FROM PUBLIC;
COMMIT;
