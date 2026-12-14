BEGIN;
SET LOCAL search_path=public,pg_catalog;
-- 168: ordinary fully collected settlement execution, disabled by default.
-- Historical 007 is unchanged. Only the independently approved v1.1 path may
-- move a draft into posted; all other status transitions remain denied.
INSERT INTO public.system_settings(key,value,value_type,category,is_editable)
 VALUES('finance.v11_general_settlement_execution_enabled','false','boolean','finance',false);
CREATE FUNCTION public.v11_general_settlement_execution_enabled() RETURNS boolean
LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT coalesce((SELECT value='true'::jsonb FROM public.system_settings WHERE key='finance.v11_general_settlement_execution_enabled'),false)
$$;
REVOKE ALL ON FUNCTION public.v11_general_settlement_execution_enabled() FROM PUBLIC,shehnat_api_trade;


INSERT INTO public.system_settings(key,value,value_type,category,is_editable)
 VALUES('finance.v11_shortfall_settlement_execution_enabled','false','boolean','finance',false);
CREATE FUNCTION public.v11_shortfall_settlement_execution_enabled() RETURNS boolean
LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT coalesce((SELECT value='true'::jsonb FROM public.system_settings WHERE key='finance.v11_shortfall_settlement_execution_enabled'),false)
$$;
REVOKE ALL ON FUNCTION public.v11_shortfall_settlement_execution_enabled() FROM PUBLIC,shehnat_api_trade;

CREATE FUNCTION public.v11_specialized_decision(p_diagnostic uuid) RETURNS boolean
LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT coalesce((SELECT plan->>'settlementScope'='approved_original_partial_shortfall'
 FROM public.settlement_v11_financial_decisions WHERE diagnostic_id=p_diagnostic),false)
$$;
REVOKE ALL ON FUNCTION public.v11_specialized_decision(uuid) FROM PUBLIC,shehnat_api_trade;

-- The approval validator is deliberately separate: approval still requires
-- repeatable read; ledger_post requires READ COMMITTED. This copy of the
-- verified source checks is used only after the executor's write exclusion.
CREATE FUNCTION public.revalidate_v11_general_settlement_execution(p_actor uuid,p_diagnostic uuid,p_hash text,p_decision text) RETURNS jsonb
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE d public.settlement_diagnostic_revisions%ROWTYPE; x public.settlement_v11_allocation_candidates%ROWTYPE;
 p public.settlement_preparation_evidence%ROWTYPE; e public.settlement_expense_liability_evidence%ROWTYPE;
 l public.listings%ROWTYPE; fresh jsonb; calc jsonb; plan jsonb; recon jsonb; reviewer uuid; prep_reviewer uuid;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 IF current_setting('transaction_isolation')<>'read committed' THEN RAISE EXCEPTION 'settlement execution requires READ COMMITTED' USING ERRCODE='25001'; END IF;
 IF NOT public.v11_general_settlement_approval_enabled() THEN RAISE EXCEPTION 'general settlement approval disabled' USING ERRCODE='55000'; END IF;
 IF p_hash IS NULL OR p_hash !~ '^[0-9a-f]{64}$' OR p_decision IS NULL OR p_decision NOT IN ('approve_settlement','return_for_correction')
 THEN RAISE EXCEPTION 'invalid settlement financial decision' USING ERRCODE='22023'; END IF;
 SELECT * INTO STRICT d FROM public.settlement_diagnostic_revisions WHERE id=p_diagnostic;
 SELECT * INTO STRICT l FROM public.listings WHERE id=d.listing_id FOR UPDATE;
 SELECT * INTO STRICT x FROM public.settlement_v11_allocation_candidates WHERE diagnostic_id=d.id;
 SELECT * INTO STRICT p FROM public.settlement_preparation_evidence WHERE diagnostic_id=d.id;
 SELECT * INTO STRICT e FROM public.settlement_expense_liability_evidence WHERE diagnostic_id=d.id;
 IF x.maker_id=p_actor OR d.captured_by=p_actor OR x.maker_id<>d.captured_by
 THEN RAISE EXCEPTION 'independent financial approver required' USING ERRCODE='42501'; END IF;
 IF x.candidate_hash IS DISTINCT FROM p_hash THEN RAISE EXCEPTION 'financial approval candidate mismatch' USING ERRCODE='40001'; END IF;
 fresh:=public.build_settlement_v11_candidate(d.id);
 IF encode(sha256(convert_to(fresh::text,'UTF8')),'hex') IS DISTINCT FROM p_hash
 THEN RAISE EXCEPTION 'stale financial approval candidate' USING ERRCODE='40001'; END IF;
 PERFORM public.assert_v11_settlement_approval_source(l.id,d.listing_version_id,p.evidence->'snapshot');
 calc:=fresh->'calculation';
 IF p_decision='approve_settlement' THEN
  -- No historical rule repinning or assumption about active-listing transition.
  IF NOT EXISTS(SELECT 1 FROM public.listing_versions v JOIN public.financial_rule_versions r ON r.id=v.financial_rule_version_id
   WHERE v.id=l.approved_version_id AND r.id=x.financial_rule_version_id AND r.status='approved'
   AND r.calculation_version='SHEHNAT-FBR-001-v1.1' AND r.parameters->>'policy'='SHEHNAT-FBR-001-v1.1'
   AND r.effective_from<=transaction_timestamp() AND (r.effective_to IS NULL OR r.effective_to>transaction_timestamp()))
  THEN RAISE EXCEPTION 'approved pinned v1.1 rule required' USING ERRCODE='55000'; END IF;
  SELECT reviewer_id INTO reviewer FROM public.settlement_v11_candidate_reviews WHERE diagnostic_id=d.id AND candidate_hash=p_hash AND disposition='calculation_checked';
  SELECT reviewed_by INTO prep_reviewer FROM public.settlement_preparation_evidence_reviews WHERE diagnostic_id=d.id AND evidence_hash=p.evidence_hash AND disposition='examined';
  IF reviewer IS NULL OR prep_reviewer IS NULL OR reviewer=x.maker_id OR prep_reviewer=x.maker_id
  THEN RAISE EXCEPTION 'independent source and calculation reviews required' USING ERRCODE='42501'; END IF;
  PERFORM public.treasury_require_permission(reviewer);PERFORM public.treasury_require_permission(prep_reviewer);
  -- First approved scope is ordinary, fully reconciled collection with no
  -- outstanding expenses. Retained expense, shareholder, shortfall and
  -- exceptional loss approval require their own complete evidence paths.
  IF l.status<>'live' OR p.evidence->'blockers' IS DISTINCT FROM '[]'::jsonb
  OR (e.evidence->>'pendingExpenseCount')::integer<>0 OR (e.evidence->>'invalidEvidenceCount')::integer<>0
  OR e.evidence->>'unpaidCostCents' IS DISTINCT FROM '0'
  OR p.evidence#>'{snapshot,listing,shareholder_listing}' IS DISTINCT FROM 'false'::jsonb
  OR coalesce(calc->>'state','') NOT IN ('calculated','zero_distribution_independent_approval_required')
  OR EXISTS(SELECT 1 FROM public.settlements WHERE listing_id=l.id)
  THEN RAISE EXCEPTION 'settlement approval requires resolved ordinary source; specialized case pending' USING ERRCODE='23514'; END IF;
  recon:=public.sale_listing_reconciliation(p_actor,l.id);
  IF recon->'preconditionsSatisfied' IS DISTINCT FROM 'true'::jsonb OR recon->>'reconciliationStatus' IS DISTINCT FROM 'matched'
  OR recon->>'capitalCents' IS DISTINCT FROM calc->>'capital' OR recon->>'actualEscrowCents' IS DISTINCT FROM calc->>'escrow'
  THEN RAISE EXCEPTION 'settlement approval reconciliation failed' USING ERRCODE='23514'; END IF;
  -- Confirm the actual incoming bank identity and evidence, rather than just
  -- the existence of a balanced receipt journal.
  PERFORM public.v11_legacy_recovery_receipt_source((a->>'id')::uuid) FROM jsonb_array_elements(p.evidence#>'{snapshot,receipts}') a;
  plan:=public.v11_general_settlement_distribution_plan(calc,l.manager_party_id,(e.evidence->>'escrowAccountId')::uuid);
 ELSE
  plan:=jsonb_build_object('distributions','[]'::jsonb,'journalLines','[]'::jsonb,'postingAuthorized',false);
 END IF;
 RETURN plan||jsonb_build_object('diagnosticId',d.id,'candidateHash',x.candidate_hash,'listingId',l.id,'listingVersionId',d.listing_version_id,
 'sourceHash',p.source_hash,'preparationHash',p.evidence_hash,'liabilityHash',e.evidence_hash,
 'financialRuleVersionId',x.financial_rule_version_id,'decision',p_decision,'financialApproval',p_decision='approve_settlement',
 'sourceFrozen',false,'postingAuthorized',false,'executionEnabled',false);
END $$;
REVOKE ALL ON FUNCTION public.revalidate_v11_general_settlement_execution(uuid,uuid,text,text) FROM PUBLIC,shehnat_api_trade;

-- Temporary conservative write-exclusion boundary for the gated ordinary
-- executor. NOWAIT fails closed on a busy writer instead of waiting with an
-- inverted child lock. This globally serializes these domain writes during
-- settlement; replacement with a scalable common protocol is Cycle 18.
CREATE FUNCTION public.lock_v11_general_settlement_sources() RETURNS void
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE tab text;
BEGIN
 FOR tab IN SELECT unnest(ARRAY[
 'approval_requests','approval_subjects','contribution_refunds','contributions',
 'document_versions','documents','expense_overrun_requests','expense_payments',
 'external_incoming_payment_claims','financial_rule_versions','funding_requests',
 'ledger_accounts','ledger_entries','ledger_transactions','listing_cancellations',
 'listing_expense_retention_commitments','listing_parties','listing_shareholder_approvals',
 'listing_versions','listings','permissions','role_permissions','roles','sale_external_payment_registry',
 'sale_payment_exceptions','sale_proceeds_utilizations','settlement_allocations',
 'settlement_diagnostic_revisions','settlement_distributions','settlement_expense_liability_evidence',
 'settlement_preparation_evidence','settlement_preparation_evidence_reviews',
 'settlement_v11_allocation_candidates','settlement_v11_candidate_reviews',
 'settlement_v11_execution_receipts','settlement_v11_financial_decisions','settlement_versions','settlements',
 'shipment_amendment_requests','shipment_change_events','shipment_execution_runs','shipment_expenses',
 'shipment_incident_reports','shipment_plan_changes','shipment_receipt_requests','shipment_resolutions',
 'shipment_sale_evidence','shipment_sale_receipts','shipment_sale_shortfalls','shipment_sales',
 'shipment_stage_history','shipment_stages','shipment_steps','shipments','system_settings','user_roles','users',
 'sale_payment_exception_verifications','settlement_v11_correction_candidates','settlement_v11_correction_reviews','settlement_v11_late_recovery_approvals','settlement_v11_late_recovery_candidates','settlement_v11_late_recovery_executions','settlement_v11_recoverables','settlement_v11_recovery_receipt_identities','settlement_v11_recovery_receipt_requests','settlement_v11_recovery_receipts','settlement_v11_shortfall_source_reviews','settlement_v11_shortfall_sources','shipment_step_requirements'
 ]::text[]) ORDER BY 1 LOOP
  EXECUTE format('LOCK TABLE public.%I IN SHARE ROW EXCLUSIVE MODE NOWAIT',tab);
 END LOOP;
END $$;
REVOKE ALL ON FUNCTION public.lock_v11_general_settlement_sources() FROM PUBLIC,shehnat_api_trade;

CREATE TABLE public.settlement_v11_execution_receipts(
 diagnostic_id uuid PRIMARY KEY REFERENCES public.settlement_v11_financial_decisions(diagnostic_id),
 listing_id uuid NOT NULL UNIQUE REFERENCES public.listings(id),
 settlement_id uuid NOT NULL UNIQUE REFERENCES public.settlements(id),
 settlement_version_id uuid NOT NULL UNIQUE,
 candidate_hash text NOT NULL CHECK(candidate_hash ~ '^[0-9a-f]{64}$'),
 plan_hash text NOT NULL CHECK(plan_hash ~ '^[0-9a-f]{64}$'),
 executed_by uuid NOT NULL REFERENCES public.users(id),
 journal_id uuid UNIQUE REFERENCES public.ledger_transactions(id),
 zero_distribution boolean NOT NULL,
 executed_at timestamptz NOT NULL DEFAULT clock_timestamp(),
 FOREIGN KEY(settlement_version_id,settlement_id) REFERENCES public.settlement_versions(id,settlement_id),
 CHECK(zero_distribution=(journal_id IS NULL))
);
ALTER TABLE public.settlement_v11_execution_receipts ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.settlement_v11_execution_receipts FROM PUBLIC,shehnat_api_trade;
CREATE TRIGGER immutable_v11_execution_receipt BEFORE UPDATE OR DELETE ON public.settlement_v11_execution_receipts FOR EACH ROW EXECUTE FUNCTION public.common_reject_mutation();
CREATE TRIGGER immutable_v11_execution_receipt_truncate BEFORE TRUNCATE ON public.settlement_v11_execution_receipts FOR EACH STATEMENT EXECUTE FUNCTION public.common_reject_mutation();

-- Replace only the historical posted/journal equivalence check. A zero
-- closure has a posted timestamp but no monetary journal; the exact typed
-- receipt and guard below are mandatory for both zero and monetary closure.
DO $$
DECLARE names text[];
BEGIN
 SELECT array_agg(conname::text) INTO names FROM pg_constraint
 WHERE conrelid='public.settlements'::regclass AND contype='c'
 AND pg_get_constraintdef(oid) LIKE '%status%posted%ledger_transaction_id%IS NOT NULL%posted_at%IS NOT NULL%';
 IF coalesce(cardinality(names),0)<>1 THEN RAISE EXCEPTION 'historical settlement posted constraint changed; reconcile'; END IF;
 EXECUTE format('ALTER TABLE public.settlements DROP CONSTRAINT %I',names[1]);
END $$;
ALTER TABLE public.settlements ADD CONSTRAINT settlement_v11_posted_timestamp_check
 CHECK((status='posted')=(posted_at IS NOT NULL) AND (status='posted' OR ledger_transaction_id IS NULL));

-- Validate the persisted version, exact original allocation rows, exact
-- distribution destinations, and posted journal against the immutable decision.
CREATE FUNCTION public.assert_v11_execution_records(p_receipt public.settlement_v11_execution_receipts) RETURNS void
LANGUAGE plpgsql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE dec public.settlement_v11_financial_decisions%ROWTYPE; cand public.settlement_v11_allocation_candidates%ROWTYPE;
 st public.settlements%ROWTYPE; sv public.settlement_versions%ROWTYPE; li public.settlement_expense_liability_evidence%ROWTYPE;
 diag public.settlement_diagnostic_revisions%ROWTYPE; jr public.ledger_transactions%ROWTYPE;
 calc jsonb; actual jsonb; expected jsonb; snap jsonb;
BEGIN
 SELECT * INTO STRICT dec FROM public.settlement_v11_financial_decisions WHERE diagnostic_id=p_receipt.diagnostic_id;
 SELECT * INTO STRICT cand FROM public.settlement_v11_allocation_candidates WHERE diagnostic_id=dec.diagnostic_id;
 SELECT * INTO STRICT li FROM public.settlement_expense_liability_evidence WHERE diagnostic_id=dec.diagnostic_id;
 SELECT * INTO STRICT diag FROM public.settlement_diagnostic_revisions WHERE id=dec.diagnostic_id;
 SELECT * INTO STRICT st FROM public.settlements WHERE id=p_receipt.settlement_id;
 SELECT * INTO STRICT sv FROM public.settlement_versions WHERE id=p_receipt.settlement_version_id AND settlement_id=st.id;
 calc:=cand.candidate->'calculation';
 snap:=jsonb_build_object('diagnosticId',dec.diagnostic_id,'candidateHash',dec.candidate_hash,'planHash',dec.plan_hash,
  'sourceHash',dec.source_hash,'preparationHash',cand.preparation_hash,'liabilityHash',cand.liability_hash,'calculation',calc);
 IF dec.decision<>'approve_settlement' OR dec.plan->'financialApproval' IS DISTINCT FROM 'true'::jsonb
 OR p_receipt.candidate_hash<>dec.candidate_hash OR p_receipt.plan_hash<>dec.plan_hash
 OR p_receipt.listing_id<>dec.listing_id OR st.listing_id<>dec.listing_id OR st.listing_version_id<>dec.listing_version_id
 OR st.created_by<>cand.maker_id OR p_receipt.executed_by=cand.maker_id OR dec.decided_by=cand.maker_id
 OR sv.listing_id<>st.listing_id OR sv.revision<>1 OR sv.financial_rule_version_id<>cand.financial_rule_version_id
 OR sv.calculation_version<>'SHEHNAT-FBR-001-v1.1' OR sv.proposed_by<>cand.maker_id
 OR sv.input_snapshot IS DISTINCT FROM snap OR sv.input_hash::text IS DISTINCT FROM encode(sha256(convert_to(snap::text,'UTF8')),'hex')
 OR sv.capital_cents::text IS DISTINCT FROM calc->>'capital' OR sv.paid_cost_cents::text IS DISTINCT FROM li.evidence->>'paidCostCents'
 OR sv.received_sale_cents::text IS DISTINCT FROM diag.evidence->>'receiptCents'
 OR sv.gross_cents::text IS DISTINCT FROM calc->>'gross' OR sv.fee_cents::text IS DISTINCT FROM calc->>'fee'
 OR sv.net_cents::text IS DISTINCT FROM calc->>'net' OR sv.manager_share_cents::text IS DISTINCT FROM calc->>'manager'
 OR sv.pool_cents::text IS DISTINCT FROM calc->>'pool' OR sv.escrow_balance_cents::text IS DISTINCT FROM calc->>'escrow'
 OR sv.treasury_profit_cents::text IS DISTINCT FROM calc->>'treasuryProfit' OR sv.shareholder_share_cents<>0 OR sv.reserve_share_cents<>0
 OR p_receipt.zero_distribution IS DISTINCT FROM (dec.plan->>'zeroDistribution')::boolean
 OR (SELECT count(*) FROM public.settlement_versions WHERE settlement_id=st.id)<>1
 OR NOT EXISTS(SELECT 1 FROM public.settlement_validation v WHERE v.settlement_version_id=sv.id AND allocation_totals_match AND distribution_total_matches AND category_totals_match)
 THEN RAISE EXCEPTION 'settlement execution version mismatch' USING ERRCODE='23514'; END IF;
 SELECT coalesce(jsonb_agg(jsonb_build_object('id',al.contribution_id,'capital',al.capital_cents::text,
 'result',al.profit_loss_cents::text,'payout',al.payout_cents::text,'source',c.source,'partyId',c.party_id) ORDER BY al.contribution_id),'[]'::jsonb)
 INTO actual FROM public.settlement_allocations al JOIN public.contributions c ON c.id=al.contribution_id WHERE al.settlement_version_id=sv.id;
 IF actual IS DISTINCT FROM calc->'allocations' THEN RAISE EXCEPTION 'settlement execution allocation mismatch' USING ERRCODE='23514'; END IF;
 SELECT coalesce(jsonb_agg(jsonb_build_object('kind',d.distribution_kind,'contributionId',al.contribution_id,
 'partyId',d.beneficiary_party_id,'accountId',d.destination_account_id,'amountCents',d.amount_cents::text)
 ORDER BY d.distribution_kind,al.contribution_id,d.destination_account_id),'[]'::jsonb)
 INTO actual FROM public.settlement_distributions d LEFT JOIN public.settlement_allocations al ON al.id=d.allocation_id WHERE d.settlement_version_id=sv.id;
 IF actual IS DISTINCT FROM dec.plan->'distributions' THEN RAISE EXCEPTION 'settlement execution distribution mismatch' USING ERRCODE='23514'; END IF;
 IF p_receipt.zero_distribution THEN
  IF p_receipt.journal_id IS NOT NULL OR sv.escrow_balance_cents<>0 OR dec.plan->'journalLines' IS DISTINCT FROM '[]'::jsonb
  THEN RAISE EXCEPTION 'zero distribution must not have a journal' USING ERRCODE='23514'; END IF;
 ELSE
  SELECT * INTO STRICT jr FROM public.ledger_transactions WHERE id=p_receipt.journal_id;
  SELECT jsonb_agg(jsonb_build_object('account_id',e.account_id,'amount_cents',e.amount_cents::text) ORDER BY e.account_id) INTO actual
  FROM public.ledger_entries e WHERE e.transaction_id=jr.id;
  IF jr.kind<>'settlement_v11_distribution' OR jr.status<>'posted' OR jr.created_by IS DISTINCT FROM p_receipt.executed_by
  OR jr.reference IS DISTINCT FROM st.id::text OR jr.idempotency_key<>'settlement-v11:'||dec.diagnostic_id::text
  OR jr.reverses_transaction_id IS NOT NULL OR actual IS DISTINCT FROM dec.plan->'journalLines'
  OR EXISTS(SELECT 1 FROM public.ledger_transactions t WHERE t.reverses_transaction_id=jr.id AND t.status='posted')
  THEN RAISE EXCEPTION 'settlement execution journal mismatch' USING ERRCODE='23514'; END IF;
 END IF;
END $$;
REVOKE ALL ON FUNCTION public.assert_v11_execution_records(public.settlement_v11_execution_receipts) FROM PUBLIC,shehnat_api_trade;

CREATE FUNCTION public.guard_v11_execution_receipt() RETURNS trigger
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 IF public.v11_specialized_decision(NEW.diagnostic_id) THEN
  IF NOT public.v11_shortfall_settlement_execution_enabled() OR NOT public.v11_shortfall_settlement_approval_enabled() OR NOT public.internal_funding_enabled()
  THEN RAISE EXCEPTION 'shortfall settlement execution disabled' USING ERRCODE='55000'; END IF;
 ELSE
  IF NOT public.v11_general_settlement_execution_enabled() OR NOT public.v11_general_settlement_approval_enabled() OR NOT public.internal_funding_enabled()
  THEN RAISE EXCEPTION 'settlement execution disabled' USING ERRCODE='55000'; END IF;
 END IF;
 PERFORM public.treasury_require_permission(NEW.executed_by);
 PERFORM public.treasury_require_permission((SELECT decided_by FROM public.settlement_v11_financial_decisions WHERE diagnostic_id=NEW.diagnostic_id));
 PERFORM public.assert_v11_execution_records(NEW);
 RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION public.guard_v11_execution_receipt() FROM PUBLIC,shehnat_api_trade;
CREATE TRIGGER guard_v11_execution_receipt BEFORE INSERT ON public.settlement_v11_execution_receipts FOR EACH ROW EXECUTE FUNCTION public.guard_v11_execution_receipt();

CREATE OR REPLACE FUNCTION public.settlement_guard_state() RETURNS trigger
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE x public.settlement_v11_execution_receipts%ROWTYPE;
BEGIN
 IF TG_OP='UPDATE' AND (OLD.listing_id<>NEW.listing_id OR OLD.listing_version_id<>NEW.listing_version_id OR OLD.created_by<>NEW.created_by OR OLD.id<>NEW.id OR OLD.created_at<>NEW.created_at)
 THEN RAISE EXCEPTION 'settlement identity immutable'; END IF;
 IF TG_OP='UPDATE' AND OLD.status='posted' THEN RAISE EXCEPTION 'posted settlement immutable'; END IF;
 IF NEW.status='draft' AND NEW.approved_version_id IS NULL AND NEW.ledger_transaction_id IS NULL AND NEW.posted_at IS NULL THEN RETURN NEW; END IF;
 IF TG_OP<>'UPDATE' OR OLD.status<>'draft' OR NEW.status<>'posted' THEN RAISE EXCEPTION 'settlement approval and execution disabled'; END IF;
 SELECT * INTO x FROM public.settlement_v11_execution_receipts WHERE settlement_id=NEW.id;
 -- Preserve the historical disabled-state denial for untyped attempts.
 -- An enabled scope never substitutes for the mandatory exact receipt.
 IF NOT FOUND AND (NOT public.internal_funding_enabled()
 OR ((NOT public.v11_general_settlement_execution_enabled() OR NOT public.v11_general_settlement_approval_enabled())
 AND (NOT public.v11_shortfall_settlement_execution_enabled() OR NOT public.v11_shortfall_settlement_approval_enabled())))
 THEN RAISE EXCEPTION 'settlement approval and execution disabled'; END IF;
 IF NOT FOUND OR NEW.approved_version_id IS DISTINCT FROM x.settlement_version_id OR NEW.ledger_transaction_id IS DISTINCT FROM x.journal_id
 OR NEW.posted_at IS DISTINCT FROM x.executed_at OR NEW.current_revision<>1 OR NEW.version<>OLD.version+1
 THEN RAISE EXCEPTION 'typed exact settlement execution receipt required'; END IF;
 IF public.v11_specialized_decision(x.diagnostic_id) THEN
  IF NOT public.v11_shortfall_settlement_execution_enabled() OR NOT public.v11_shortfall_settlement_approval_enabled() OR NOT public.internal_funding_enabled()
  THEN RAISE EXCEPTION 'shortfall settlement execution disabled' USING ERRCODE='55000'; END IF;
 ELSE
  IF NOT public.v11_general_settlement_execution_enabled() OR NOT public.v11_general_settlement_approval_enabled() OR NOT public.internal_funding_enabled()
  THEN RAISE EXCEPTION 'settlement approval and execution disabled'; END IF;
 END IF;
 PERFORM public.assert_v11_execution_records(x);
 RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION public.settlement_guard_state() FROM PUBLIC,shehnat_api_trade;

-- Disallow new child rows after the exact version is executed. The historical
-- 007 immutable UPDATE/DELETE and all allocation/destination checks remain.
CREATE FUNCTION public.guard_v11_settlement_child_insert() RETURNS trigger
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE sid uuid;
BEGIN
 IF TG_TABLE_NAME='settlement_versions' THEN sid:=NEW.settlement_id;
 ELSE SELECT settlement_id INTO STRICT sid FROM public.settlement_versions WHERE id=NEW.settlement_version_id; END IF;
 PERFORM 1 FROM public.settlements WHERE id=sid FOR UPDATE;
 IF EXISTS(SELECT 1 FROM public.settlements WHERE id=sid AND status='posted')
 OR EXISTS(SELECT 1 FROM public.settlement_v11_execution_receipts WHERE settlement_id=sid)
 THEN RAISE EXCEPTION 'executed settlement children immutable'; END IF;
 RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION public.guard_v11_settlement_child_insert() FROM PUBLIC,shehnat_api_trade;
CREATE TRIGGER guard_v11_version_insert BEFORE INSERT ON public.settlement_versions FOR EACH ROW EXECUTE FUNCTION public.guard_v11_settlement_child_insert();
CREATE TRIGGER guard_v11_allocation_insert BEFORE INSERT ON public.settlement_allocations FOR EACH ROW EXECUTE FUNCTION public.guard_v11_settlement_child_insert();
CREATE TRIGGER guard_v11_distribution_insert BEFORE INSERT ON public.settlement_distributions FOR EACH ROW EXECUTE FUNCTION public.guard_v11_settlement_child_insert();
CREATE TRIGGER immutable_v11_settlements_truncate BEFORE TRUNCATE ON public.settlements FOR EACH STATEMENT EXECUTE FUNCTION public.common_reject_mutation();
CREATE TRIGGER immutable_v11_versions_truncate BEFORE TRUNCATE ON public.settlement_versions FOR EACH STATEMENT EXECUTE FUNCTION public.common_reject_mutation();
CREATE TRIGGER immutable_v11_allocations_truncate BEFORE TRUNCATE ON public.settlement_allocations FOR EACH STATEMENT EXECUTE FUNCTION public.common_reject_mutation();
CREATE TRIGGER immutable_v11_distributions_truncate BEFORE TRUNCATE ON public.settlement_distributions FOR EACH STATEMENT EXECUTE FUNCTION public.common_reject_mutation();

-- Compose the installed listing guard rather than replacing its historical
-- approval, funding, cancellation and shareholder branches.
DO $$
DECLARE src text; anchor text:='BEGIN
 IF TG_OP=''UPDATE'' AND NEW.status=''cancelled'' THEN RETURN NEW; END IF;'; patch text;
BEGIN
 src:=pg_get_functiondef('public.trade_guard_listing()'::regprocedure);
 IF position(anchor in src)=0 OR position('treasury stand-in required' in src)=0 OR position('live funding adapter not enabled' in src)=0
 THEN RAISE EXCEPTION 'listing lifecycle guard changed; reconcile'; END IF;
 patch:=$p$BEGIN
 IF TG_OP='UPDATE' AND OLD.status='completed' THEN
  IF to_jsonb(NEW) IS DISTINCT FROM to_jsonb(OLD) THEN RAISE EXCEPTION 'completed listing immutable'; END IF;
  RETURN NEW;
 END IF;
 IF TG_OP='UPDATE' AND EXISTS(SELECT 1 FROM public.settlement_v11_execution_receipts x
 JOIN public.settlement_v11_financial_decisions d ON d.diagnostic_id=x.diagnostic_id
 WHERE x.listing_id=OLD.id AND d.plan->>'settlementScope'='approved_original_partial_shortfall')
 THEN
  IF to_jsonb(NEW) IS DISTINCT FROM to_jsonb(OLD) THEN RAISE EXCEPTION 'specialized settled listing requires dedicated lifecycle command'; END IF;
  RETURN NEW;
 END IF;
 IF NEW.status='completed' THEN
  IF TG_OP<>'UPDATE' OR OLD.status<>'live' OR NOT public.v11_general_settlement_execution_enabled()
  OR NOT public.v11_general_settlement_approval_enabled() OR NOT public.internal_funding_enabled()
  OR NEW.version<>OLD.version+1
  OR (to_jsonb(NEW)-'status'-'completed_at'-'version') IS DISTINCT FROM (to_jsonb(OLD)-'status'-'completed_at'-'version')
  OR NOT EXISTS(SELECT 1 FROM public.settlement_v11_execution_receipts x JOIN public.settlements s ON s.id=x.settlement_id
   WHERE x.listing_id=NEW.id AND s.status='posted' AND s.approved_version_id=x.settlement_version_id
   AND s.listing_version_id=NEW.approved_version_id AND NEW.completed_at=x.executed_at)
  THEN RAISE EXCEPTION 'typed settlement completion required'; END IF;
  RETURN NEW;
 END IF;
 IF TG_OP='UPDATE' AND NEW.status='cancelled' THEN RETURN NEW; END IF;$p$;
 EXECUTE replace(src,anchor,patch);
END $$;

CREATE OR REPLACE VIEW public.shipment_progress AS
 SELECT sh.id AS shipment_id,sh.listing_version_id,CASE WHEN EXISTS(SELECT 1 FROM public.settlement_v11_execution_receipts x JOIN public.settlements ss ON ss.id=x.settlement_id JOIN public.listings ll ON ll.id=ss.listing_id WHERE ss.listing_version_id=sh.listing_version_id AND ss.status='posted' AND ll.status='completed' AND ss.approved_version_id=x.settlement_version_id) THEN 6 WHEN EXISTS(SELECT 1 FROM public.shipment_resolutions x WHERE x.shipment_id=sh.id AND x.resolution_type='write_off' AND x.status='executed' AND x.incident_id IS NOT NULL) THEN 5 ELSE coalesce((SELECT max(s.stage_no) FROM public.shipment_stages s
 WHERE s.stage_no BETWEEN 1 AND 5
 AND NOT EXISTS (SELECT 1 FROM public.shipment_stages required WHERE required.stage_no BETWEEN 1 AND s.stage_no AND NOT EXISTS(SELECT 1 FROM public.shipment_effective_steps st WHERE st.shipment_id=sh.id AND st.effective_stage_id=required.id))
 AND NOT EXISTS (SELECT 1 FROM public.shipment_effective_steps st JOIN public.shipment_stages tag ON tag.id=st.effective_stage_id WHERE st.shipment_id=sh.id AND tag.stage_no BETWEEN 1 AND s.stage_no AND NOT (st.status IN ('verified','skipped') OR (st.status='done' AND NOT st.verification_required)))),0) END AS derived_stage FROM public.shipments sh;

-- A receipt, journal, completed listing, and the outbox event must commit
-- together. The guard is independent of gate state at COMMIT.
CREATE FUNCTION public.check_v11_execution_commit() RETURNS trigger
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 PERFORM public.assert_v11_execution_records(NEW);
 IF public.v11_specialized_decision(NEW.diagnostic_id) THEN
  IF NOT EXISTS(SELECT 1 FROM public.settlements s JOIN public.listings l ON l.id=s.listing_id
   JOIN public.settlement_v11_financial_decisions d ON d.diagnostic_id=NEW.diagnostic_id
   JOIN public.shipment_sale_shortfalls f ON f.id=(d.plan->>'shortfallId')::uuid
   JOIN public.shipment_sales a ON a.id=f.sale_id JOIN public.shipments h ON h.id=a.shipment_id
   WHERE s.id=NEW.settlement_id AND s.status='posted' AND s.approved_version_id=NEW.settlement_version_id
   AND s.ledger_transaction_id IS NOT DISTINCT FROM NEW.journal_id AND s.posted_at=NEW.executed_at
   AND l.status='live' AND l.completed_at IS NULL AND h.listing_version_id=s.listing_version_id
   AND f.status='approved' AND f.sale_version=a.version AND f.receipt_snapshot_cents+f.amount_cents=a.amount_cents)
  OR NOT EXISTS(SELECT 1 FROM public.outbox_events e WHERE e.dedupe_key='settlement-v11:'||NEW.diagnostic_id::text
   AND e.event_type='settlement.shortfall_posted' AND e.aggregate_id=NEW.settlement_id
   AND e.payload->>'settlementVersionId'=NEW.settlement_version_id::text
   AND e.payload->'journalId' IS NOT DISTINCT FROM coalesce(to_jsonb(NEW.journal_id),'null'::jsonb)
   AND e.payload->'listingClosureAuthorized'='false'::jsonb)
  OR EXISTS(SELECT 1 FROM public.shipments sh JOIN public.settlements st ON st.listing_version_id=sh.listing_version_id
   JOIN public.shipment_stage_history h ON h.shipment_id=sh.id JOIN public.shipment_stages g ON g.id=h.stage_id
   WHERE st.id=NEW.settlement_id AND g.stage_no=6)
  THEN RAISE EXCEPTION 'incomplete specialized settlement execution' USING ERRCODE='23514'; END IF;
  RETURN NULL;
 END IF;
 IF NOT EXISTS(SELECT 1 FROM public.settlements s JOIN public.listings l ON l.id=s.listing_id
 WHERE s.id=NEW.settlement_id AND s.status='posted' AND s.approved_version_id=NEW.settlement_version_id
 AND s.ledger_transaction_id IS NOT DISTINCT FROM NEW.journal_id AND s.posted_at=NEW.executed_at
 AND l.status='completed' AND l.completed_at=NEW.executed_at)
 OR NOT EXISTS(SELECT 1 FROM public.outbox_events e WHERE e.dedupe_key='settlement-v11:'||NEW.diagnostic_id::text
 AND e.event_type='settlement.posted' AND e.aggregate_id=NEW.settlement_id
 AND e.payload->>'settlementVersionId'=NEW.settlement_version_id::text AND e.payload->'journalId' IS NOT DISTINCT FROM coalesce(to_jsonb(NEW.journal_id),'null'::jsonb))
 OR EXISTS(SELECT 1 FROM public.shipments sh JOIN public.settlements s ON s.listing_version_id=sh.listing_version_id WHERE s.id=NEW.settlement_id
 AND NOT EXISTS(SELECT 1 FROM public.shipment_stage_history h JOIN public.shipment_stages st ON st.id=h.stage_id WHERE h.shipment_id=sh.id AND st.stage_no=6))
 THEN RAISE EXCEPTION 'incomplete atomic settlement execution' USING ERRCODE='23514'; END IF;
 RETURN NULL;
END $$;
REVOKE ALL ON FUNCTION public.check_v11_execution_commit() FROM PUBLIC,shehnat_api_trade;
CREATE CONSTRAINT TRIGGER check_v11_execution_commit AFTER INSERT ON public.settlement_v11_execution_receipts
 DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION public.check_v11_execution_commit();

-- A new-kind journal cannot be committed without its exact execution receipt;
-- generic reversals of the original settlement are not a correction policy.
-- Deferred triggers run in the committing role, including restricted callers.
-- Only this fixed-path integrity check receives owner rights, not the runtime.
CREATE FUNCTION public.check_v11_settlement_journal() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 IF NEW.status='posted' AND NEW.kind='settlement_v11_distribution'
 AND NOT EXISTS(SELECT 1 FROM public.settlement_v11_execution_receipts WHERE journal_id=NEW.id)
 THEN RAISE EXCEPTION 'settlement journal requires execution receipt' USING ERRCODE='23514'; END IF;
 IF NEW.status='posted' AND NEW.reverses_transaction_id IS NOT NULL AND EXISTS(SELECT 1 FROM public.settlement_v11_execution_receipts WHERE journal_id=NEW.reverses_transaction_id)
 THEN RAISE EXCEPTION 'settlement reversal requires approved correction adapter' USING ERRCODE='23514'; END IF;
 RETURN NULL;
END $$;
REVOKE ALL ON FUNCTION public.check_v11_settlement_journal() FROM PUBLIC,shehnat_api_trade;
CREATE CONSTRAINT TRIGGER check_v11_settlement_journal AFTER INSERT OR UPDATE ON public.ledger_transactions
 DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION public.check_v11_settlement_journal();

CREATE FUNCTION public.execute_v11_general_settlement(p_actor uuid,p_diagnostic uuid,p_candidate_hash text,p_plan_hash text) RETURNS jsonb
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp SET lock_timeout='1s' AS $$
DECLARE dec public.settlement_v11_financial_decisions%ROWTYPE; cand public.settlement_v11_allocation_candidates%ROWTYPE;
 li public.settlement_expense_liability_evidence%ROWTYPE; diag public.settlement_diagnostic_revisions%ROWTYPE;
 saved public.settlement_v11_execution_receipts%ROWTYPE; plan jsonb; calc jsonb; snap jsonb;
 sid uuid; vid uuid; jid uuid; escrow uuid; row_data jsonb; aid uuid; stage_id uuid;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 IF current_setting('transaction_isolation')<>'read committed' THEN RAISE EXCEPTION 'settlement execution requires READ COMMITTED' USING ERRCODE='25001'; END IF;
 IF p_diagnostic IS NULL OR p_candidate_hash IS NULL OR p_candidate_hash !~ '^[0-9a-f]{64}$' OR p_plan_hash IS NULL OR p_plan_hash !~ '^[0-9a-f]{64}$'
 THEN RAISE EXCEPTION 'invalid settlement execution identity' USING ERRCODE='22023'; END IF;
 SELECT * INTO saved FROM public.settlement_v11_execution_receipts WHERE diagnostic_id=p_diagnostic;
 IF FOUND THEN
  IF public.v11_specialized_decision(saved.diagnostic_id) THEN RAISE EXCEPTION 'specialized settlement execution requires dedicated adapter' USING ERRCODE='23514'; END IF;
  IF saved.executed_by<>p_actor OR saved.candidate_hash<>p_candidate_hash OR saved.plan_hash<>p_plan_hash
  THEN RAISE EXCEPTION 'settlement execution replay conflict' USING ERRCODE='40001'; END IF;
 ELSE
  IF NOT public.v11_general_settlement_execution_enabled() OR NOT public.v11_general_settlement_approval_enabled() OR NOT public.internal_funding_enabled()
  THEN RAISE EXCEPTION 'settlement execution disabled' USING ERRCODE='55000'; END IF;
  PERFORM public.lock_v11_general_settlement_sources();
  -- Recheck under exclusion, including role and gate changes.
  PERFORM public.treasury_require_permission(p_actor);
  IF NOT public.v11_general_settlement_execution_enabled() OR NOT public.v11_general_settlement_approval_enabled() OR NOT public.internal_funding_enabled()
  THEN RAISE EXCEPTION 'settlement execution disabled' USING ERRCODE='55000'; END IF;
  SELECT * INTO STRICT dec FROM public.settlement_v11_financial_decisions WHERE diagnostic_id=p_diagnostic;
  SELECT * INTO STRICT cand FROM public.settlement_v11_allocation_candidates WHERE diagnostic_id=p_diagnostic;
  SELECT * INTO STRICT li FROM public.settlement_expense_liability_evidence WHERE diagnostic_id=p_diagnostic;
  SELECT * INTO STRICT diag FROM public.settlement_diagnostic_revisions WHERE id=p_diagnostic;
  IF dec.plan ? 'settlementScope' THEN RAISE EXCEPTION 'specialized settlement execution requires dedicated adapter' USING ERRCODE='23514'; END IF;
  IF dec.decision<>'approve_settlement' OR dec.candidate_hash IS DISTINCT FROM p_candidate_hash OR dec.plan_hash IS DISTINCT FROM p_plan_hash
  THEN RAISE EXCEPTION 'exact independent settlement approval required' USING ERRCODE='40001'; END IF;
  IF cand.maker_id=p_actor OR cand.maker_id=dec.decided_by THEN RAISE EXCEPTION 'independent settlement executor required' USING ERRCODE='42501'; END IF;
  PERFORM 1 FROM public.listings WHERE id=dec.listing_id FOR UPDATE NOWAIT;
  IF NOT pg_try_advisory_xact_lock(hashtextextended('settlement-v11:'||p_diagnostic::text,0)) THEN RAISE EXCEPTION 'settlement journal key busy' USING ERRCODE='55P03'; END IF;
  escrow:=(li.evidence->>'escrowAccountId')::uuid;
  PERFORM la.id FROM public.ledger_accounts la WHERE la.id=escrow OR EXISTS(SELECT 1 FROM jsonb_array_elements(dec.plan->'journalLines') x WHERE la.id=(x->>'account_id')::uuid)
  ORDER BY la.id FOR UPDATE OF la NOWAIT;
  plan:=public.revalidate_v11_general_settlement_execution(dec.decided_by,p_diagnostic,p_candidate_hash,'approve_settlement');
  IF plan IS DISTINCT FROM dec.plan OR encode(sha256(convert_to(plan::text,'UTF8')),'hex') IS DISTINCT FROM p_plan_hash
  THEN RAISE EXCEPTION 'stale settlement execution plan' USING ERRCODE='40001'; END IF;
  IF public.listing_retention_remaining(escrow)<>0 THEN RAISE EXCEPTION 'retention requires specialized settlement' USING ERRCODE='23514'; END IF;
  calc:=cand.candidate->'calculation';
  snap:=jsonb_build_object('diagnosticId',dec.diagnostic_id,'candidateHash',dec.candidate_hash,'planHash',dec.plan_hash,
   'sourceHash',dec.source_hash,'preparationHash',cand.preparation_hash,'liabilityHash',cand.liability_hash,'calculation',calc);
  INSERT INTO public.settlements(listing_id,listing_version_id,created_by) VALUES(dec.listing_id,dec.listing_version_id,cand.maker_id) RETURNING id INTO sid;
  INSERT INTO public.settlement_versions(settlement_id,listing_id,revision,financial_rule_version_id,calculation_version,
   capital_cents,paid_cost_cents,received_sale_cents,gross_cents,fee_cents,net_cents,manager_share_cents,pool_cents,escrow_balance_cents,
   treasury_profit_cents,shareholder_share_cents,reserve_share_cents,input_snapshot,input_hash,proposed_by)
  VALUES(sid,dec.listing_id,1,cand.financial_rule_version_id,'SHEHNAT-FBR-001-v1.1',
   (calc->>'capital')::bigint,(li.evidence->>'paidCostCents')::bigint,(diag.evidence->>'receiptCents')::bigint,
   (calc->>'gross')::bigint,(calc->>'fee')::bigint,(calc->>'net')::bigint,(calc->>'manager')::bigint,(calc->>'pool')::bigint,
   (calc->>'escrow')::bigint,(calc->>'treasuryProfit')::bigint,0,0,snap,encode(sha256(convert_to(snap::text,'UTF8')),'hex'),cand.maker_id)
  RETURNING id INTO vid;
  FOR row_data IN SELECT value FROM jsonb_array_elements(calc->'allocations') LOOP
   INSERT INTO public.settlement_allocations(settlement_version_id,listing_id,contribution_id,capital_cents,profit_loss_cents,payout_cents)
   VALUES(vid,dec.listing_id,(row_data->>'id')::uuid,(row_data->>'capital')::bigint,(row_data->>'result')::bigint,(row_data->>'payout')::bigint);
  END LOOP;
  FOR row_data IN SELECT value FROM jsonb_array_elements(plan->'distributions') LOOP
   aid:=NULL;
   IF row_data->>'contributionId' IS NOT NULL THEN SELECT id INTO STRICT aid FROM public.settlement_allocations WHERE settlement_version_id=vid AND contribution_id=(row_data->>'contributionId')::uuid; END IF;
   INSERT INTO public.settlement_distributions(settlement_version_id,allocation_id,distribution_kind,beneficiary_party_id,destination_account_id,amount_cents)
   VALUES(vid,aid,row_data->>'kind',(row_data->>'partyId')::uuid,(row_data->>'accountId')::uuid,(row_data->>'amountCents')::bigint);
  END LOOP;
  IF (plan->>'monetaryJournalRequired')::boolean THEN
   jid:=public.ledger_post('settlement_v11_distribution','settlement-v11:'||p_diagnostic::text,plan->'journalLines',sid::text,NULL,p_actor);
  ELSIF plan->'journalLines' IS DISTINCT FROM '[]'::jsonb THEN RAISE EXCEPTION 'zero distribution cannot post'; END IF;
  IF (SELECT balance_cents FROM public.ledger_balances WHERE account_id=escrow) IS DISTINCT FROM 0::numeric
  THEN RAISE EXCEPTION 'settlement escrow did not close exactly' USING ERRCODE='23514'; END IF;
  INSERT INTO public.settlement_v11_execution_receipts(diagnostic_id,listing_id,settlement_id,settlement_version_id,candidate_hash,plan_hash,executed_by,journal_id,zero_distribution)
  VALUES(p_diagnostic,dec.listing_id,sid,vid,p_candidate_hash,p_plan_hash,p_actor,jid,(plan->>'zeroDistribution')::boolean) RETURNING * INTO saved;
  UPDATE public.settlements SET status='posted',current_revision=1,approved_version_id=vid,ledger_transaction_id=jid,posted_at=saved.executed_at,version=version+1 WHERE id=sid;
  UPDATE public.listings SET status='completed',completed_at=saved.executed_at,version=version+1 WHERE id=dec.listing_id;
  SELECT id INTO STRICT stage_id FROM public.shipment_stages WHERE stage_no=6;
  INSERT INTO public.shipment_stage_history(shipment_id,stage_id) SELECT id,stage_id FROM public.shipments WHERE listing_version_id=dec.listing_version_id;
  INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details)
  VALUES(p_actor,'user','settlement.v11.execute','settlement',sid,jsonb_build_object('diagnosticId',p_diagnostic,'candidateHash',p_candidate_hash,'planHash',p_plan_hash,'journalId',jid,'zeroDistribution',saved.zero_distribution));
  INSERT INTO public.outbox_events(event_type,aggregate_type,aggregate_id,dedupe_key,payload)
  VALUES('settlement.posted','settlement',sid,'settlement-v11:'||p_diagnostic::text,
   jsonb_build_object('settlementId',sid,'settlementVersionId',vid,'listingId',dec.listing_id,'journalId',jid,'zeroDistribution',saved.zero_distribution));
 END IF;
 RETURN jsonb_build_object('diagnosticId',saved.diagnostic_id,'candidateHash',saved.candidate_hash,'planHash',saved.plan_hash,
 'settlementId',saved.settlement_id,'settlementVersionId',saved.settlement_version_id,'journalId',saved.journal_id,
 'zeroDistribution',saved.zero_distribution,'executedAt',saved.executed_at,'status','posted','listingStatus','completed','stage',6);
END $$;
REVOKE ALL ON FUNCTION public.execute_v11_general_settlement(uuid,uuid,text,text) FROM PUBLIC,shehnat_api_trade;
COMMIT;
