BEGIN;
-- 167: typed financial decision over an exact, reviewed v1.1 calculation.
-- No transition in settlements, no journal, no source freeze, no runtime grant.
INSERT INTO public.system_settings(key,value,value_type,category,is_editable)
 VALUES('finance.v11_general_settlement_approval_enabled','false','boolean','finance',false);
CREATE FUNCTION public.v11_general_settlement_approval_enabled() RETURNS boolean
LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT coalesce((SELECT value='true'::jsonb FROM public.system_settings WHERE key='finance.v11_general_settlement_approval_enabled'),false)
$$;
REVOKE ALL ON FUNCTION public.v11_general_settlement_approval_enabled() FROM PUBLIC,shehnat_api_trade;

-- Reconstruct exact operational and financial source rows from current database
-- records, using the same projections and ordering as the operator snapshot.
-- Separate from the application input-hash check; the caller cannot provide
-- substitute financial rows. Repeatable-read consistency is not writer freeze.
CREATE FUNCTION public.assert_v11_settlement_approval_source(p_listing uuid,p_version uuid,p_snapshot jsonb) RETURNS void
LANGUAGE plpgsql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE current_rows jsonb; listing_row public.listings%ROWTYPE; version_row public.listing_versions%ROWTYPE;
 rule_row public.financial_rule_versions%ROWTYPE; cash_balance numeric; shareholder boolean;
BEGIN
 IF jsonb_typeof(p_snapshot) IS DISTINCT FROM 'object' THEN RAISE EXCEPTION 'invalid preparation source'; END IF;
 SELECT * INTO STRICT listing_row FROM public.listings WHERE id=p_listing;
 SELECT * INTO STRICT version_row FROM public.listing_versions WHERE id=p_version AND listing_id=p_listing;
 SELECT * INTO STRICT rule_row FROM public.financial_rule_versions WHERE id=version_row.financial_rule_version_id;
 SELECT lb.balance_cents INTO STRICT cash_balance FROM public.ledger_accounts a JOIN public.ledger_balances lb ON lb.account_id=a.id
 WHERE a.kind='escrow' AND a.listing_id=listing_row.id;
 shareholder:=EXISTS(SELECT 1 FROM public.listing_parties p WHERE p.listing_version_id=version_row.id AND p.is_shareholder)
 OR EXISTS(SELECT 1 FROM public.listing_shareholder_approvals sh WHERE sh.listing_version_id=version_row.id);
 IF listing_row.approved_version_id IS DISTINCT FROM p_version
 OR listing_row.id::text IS DISTINCT FROM p_snapshot#>>'{listing,id}' OR listing_row.status IS DISTINCT FROM p_snapshot#>>'{listing,status}'
 OR listing_row.version::text IS DISTINCT FROM p_snapshot#>>'{listing,version}'
 OR listing_row.approved_version_id::text IS DISTINCT FROM p_snapshot#>>'{listing,approved_version_id}'
 OR listing_row.manager_party_id::text IS DISTINCT FROM p_snapshot#>>'{listing,manager_party_id}'
 OR version_row.financial_rule_version_id::text IS DISTINCT FROM p_snapshot#>>'{listing,financial_rule_version_id}'
 OR encode(sha256(convert_to(version_row.terms_snapshot::text,'UTF8')),'hex') IS DISTINCT FROM p_snapshot#>>'{listing,terms_hash}'
 OR encode(sha256(convert_to(rule_row.parameters::text,'UTF8')),'hex') IS DISTINCT FROM p_snapshot#>>'{listing,rule_parameters_hash}'
 OR rule_row.status IS DISTINCT FROM p_snapshot#>>'{listing,rule_status}' OR rule_row.calculation_version IS DISTINCT FROM p_snapshot#>>'{listing,calculation_version}'
 OR (rule_row.effective_from<=transaction_timestamp() AND (rule_row.effective_to IS NULL OR rule_row.effective_to>transaction_timestamp())) IS DISTINCT FROM (p_snapshot#>>'{listing,rule_effective}')::boolean
 OR (version_row.investor_profit_pct*10000)::bigint::text IS DISTINCT FROM p_snapshot#>>'{listing,pool_pct_millionths}'
 OR shareholder IS DISTINCT FROM (p_snapshot#>>'{listing,shareholder_listing}')::boolean
 OR cash_balance::text IS DISTINCT FROM p_snapshot#>>'{listing,escrow_cents}'
 THEN RAISE EXCEPTION 'settlement listing source changed' USING ERRCODE='40001'; END IF;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.id),'[]'::jsonb) INTO current_rows FROM (SELECT s.id,p.derived_stage,public.shipment_plan_revision(s.id) plan_revision,
  coalesce((SELECT x.version FROM public.shipment_execution_runs x WHERE x.shipment_id=s.id),0) execution_version,
  EXISTS(SELECT 1 FROM public.shipment_sales z WHERE z.shipment_id=s.id AND z.status='confirmed') has_confirmed_sale,
  EXISTS(SELECT 1 FROM public.shipment_resolutions r WHERE r.shipment_id=s.id AND r.resolution_type='write_off' AND r.status='executed') has_executed_writeoff,
  EXISTS(SELECT 1 FROM public.shipment_sales z WHERE z.shipment_id=s.id AND (z.status IN ('draft','proposed','returned') OR (z.status='confirmed' AND z.amount_cents<>(SELECT coalesce(sum(x.amount_cents),0) FROM public.shipment_sale_receipts x WHERE x.sale_id=z.id)))) unresolved_sale,
  EXISTS(SELECT 1 FROM public.shipment_expenses e WHERE e.shipment_id=s.id AND (e.status IN ('planned','proposed','approved') OR (e.status='closed' AND e.actual_amount_cents IS DISTINCT FROM (SELECT coalesce(sum(p.amount_cents),0) FROM public.expense_payments p WHERE p.expense_id=e.id)))) unresolved_expense
  FROM public.shipments s JOIN public.shipment_progress p ON p.shipment_id=s.id WHERE s.listing_version_id=p_version ORDER BY s.id LIMIT 5001) q;
 IF jsonb_array_length(current_rows)>5000 OR current_rows IS DISTINCT FROM p_snapshot->'shipments' THEN RAISE EXCEPTION 'settlement shipments source changed' USING ERRCODE='40001'; END IF;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.id),'[]'::jsonb) INTO current_rows FROM (SELECT c.id,c.listing_version_id,c.source,c.party_id,c.source_account_id,c.funding_request_id,c.created_by,c.amount_cents::text,c.ledger_transaction_id,
  (EXISTS(SELECT 1 FROM public.ledger_transactions t WHERE t.id=c.ledger_transaction_id AND t.status='posted' AND t.kind='listing_'||c.source||'_funding' AND t.reference=CASE WHEN c.source='treasury' THEN c.funding_request_id::text ELSE c.listing_id::text END AND t.created_by=c.created_by AND t.reverses_transaction_id IS NULL) AND (SELECT count(*) FROM public.ledger_entries x WHERE x.transaction_id=c.ledger_transaction_id)=2 AND EXISTS(SELECT 1 FROM public.ledger_entries x WHERE x.transaction_id=c.ledger_transaction_id AND x.account_id=c.source_account_id AND x.amount_cents=-c.amount_cents) AND EXISTS(SELECT 1 FROM public.ledger_entries x WHERE x.transaction_id=c.ledger_transaction_id AND x.account_id=a.id AND x.amount_cents=c.amount_cents) AND NOT EXISTS(SELECT 1 FROM public.ledger_transactions t WHERE t.reverses_transaction_id=c.ledger_transaction_id AND t.status='posted')) journal_valid,
  EXISTS(SELECT 1 FROM public.contribution_refunds r WHERE r.contribution_id=c.id) refunded FROM public.contributions c LEFT JOIN public.ledger_accounts a ON a.listing_id=c.listing_id AND a.kind='escrow' WHERE c.listing_id=p_listing ORDER BY c.id LIMIT 5001) q;
 IF jsonb_array_length(current_rows)>5000 OR current_rows IS DISTINCT FROM p_snapshot->'contributions' THEN RAISE EXCEPTION 'settlement contributions source changed' USING ERRCODE='40001'; END IF;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.id),'[]'::jsonb) INTO current_rows FROM (SELECT r.id,r.shipment_id,r.sale_id,q.id receipt_request_id,r.external_account_id,r.created_by,r.amount_cents::text,r.ledger_transaction_id,
  (EXISTS(SELECT 1 FROM public.ledger_transactions t WHERE t.id=r.ledger_transaction_id AND t.status='posted' AND t.kind='shipment_sale_receipt' AND t.reference=q.id::text AND t.created_by=r.created_by AND t.reverses_transaction_id IS NULL) AND (SELECT count(*) FROM public.ledger_entries x WHERE x.transaction_id=r.ledger_transaction_id)=2 AND EXISTS(SELECT 1 FROM public.ledger_entries x WHERE x.transaction_id=r.ledger_transaction_id AND x.account_id=r.external_account_id AND x.amount_cents=-r.amount_cents) AND EXISTS(SELECT 1 FROM public.ledger_entries x WHERE x.transaction_id=r.ledger_transaction_id AND x.account_id=a.id AND x.amount_cents=r.amount_cents) AND NOT EXISTS(SELECT 1 FROM public.ledger_transactions t WHERE t.reverses_transaction_id=r.ledger_transaction_id AND t.status='posted')) journal_valid
  FROM public.shipment_sale_receipts r JOIN public.shipments s ON s.id=r.shipment_id JOIN public.listing_versions v ON v.id=s.listing_version_id LEFT JOIN public.ledger_accounts a ON a.listing_id=v.listing_id AND a.kind='escrow' LEFT JOIN public.shipment_receipt_requests q ON q.posted_receipt_id=r.id AND q.status='confirmed' WHERE s.listing_version_id=p_version ORDER BY r.id LIMIT 5001) q;
 IF jsonb_array_length(current_rows)>5000 OR current_rows IS DISTINCT FROM p_snapshot->'receipts' THEN RAISE EXCEPTION 'settlement receipts source changed' USING ERRCODE='40001'; END IF;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.id),'[]'::jsonb) INTO current_rows FROM (SELECT p.id,e.shipment_id,p.expense_id,p.external_account_id,p.created_by,p.amount_cents::text,p.ledger_transaction_id,
  (EXISTS(SELECT 1 FROM public.ledger_transactions t WHERE t.id=p.ledger_transaction_id AND t.status='posted' AND t.kind='shipment_expense_payment' AND t.reference=p.expense_id::text AND t.created_by=p.created_by AND t.reverses_transaction_id IS NULL) AND (SELECT count(*) FROM public.ledger_entries x WHERE x.transaction_id=p.ledger_transaction_id)=2 AND EXISTS(SELECT 1 FROM public.ledger_entries x WHERE x.transaction_id=p.ledger_transaction_id AND x.account_id=a.id AND x.amount_cents=-p.amount_cents) AND EXISTS(SELECT 1 FROM public.ledger_entries x WHERE x.transaction_id=p.ledger_transaction_id AND x.account_id=p.external_account_id AND x.amount_cents=p.amount_cents) AND NOT EXISTS(SELECT 1 FROM public.ledger_transactions t WHERE t.reverses_transaction_id=p.ledger_transaction_id AND t.status='posted')) journal_valid
  FROM public.expense_payments p JOIN public.shipment_expenses e ON e.id=p.expense_id JOIN public.shipments s ON s.id=e.shipment_id JOIN public.listing_versions v ON v.id=s.listing_version_id LEFT JOIN public.ledger_accounts a ON a.listing_id=v.listing_id AND a.kind='escrow' WHERE s.listing_version_id=p_version ORDER BY p.id LIMIT 5001) q;
 IF jsonb_array_length(current_rows)>5000 OR current_rows IS DISTINCT FROM p_snapshot->'payments' THEN RAISE EXCEPTION 'settlement payments source changed' USING ERRCODE='40001'; END IF;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.shipment_id,q.change_id),'[]'::jsonb) INTO current_rows FROM (SELECT a.change_id,p.shipment_id,a.step_id,a.kind,a.status,a.version,
  a.base_revision,a.execution_version,a.applied_revision,a.requested_by,a.reviewer_id,a.finance_id,a.last_actor_id,a.last_action,
  p.changes_cost,a.evidence_version_id,dv.sha256 evidence_sha256,
  encode(sha256(convert_to(p.before_snapshot::text,'UTF8')),'hex') before_hash,
  encode(sha256(convert_to(p.after_snapshot::text,'UTF8')),'hex') after_hash,
  (dv.scan_status='clean' AND d.status='active' AND EXISTS(SELECT 1 FROM public.shipment_sale_evidence se WHERE se.document_version_id=a.evidence_version_id AND se.shipment_id=p.shipment_id AND se.purpose='amendment_evidence')) evidence_valid,
  ev.id latest_event_id,ev.actor_id event_actor_id,ev.action event_action,ev.version event_version
  FROM public.shipment_amendment_requests a JOIN public.shipment_plan_changes p ON p.id=a.change_id
  JOIN public.shipments sh ON sh.id=p.shipment_id
  LEFT JOIN public.document_versions dv ON dv.id=a.evidence_version_id LEFT JOIN public.documents d ON d.id=dv.document_id
  LEFT JOIN LATERAL (SELECT e.id,e.actor_id,e.action,e.version FROM public.shipment_change_events e WHERE e.amendment_id=a.change_id ORDER BY e.version DESC LIMIT 1) ev ON true
  WHERE sh.listing_version_id=p_version ORDER BY p.shipment_id,a.change_id LIMIT 5001) q;
 IF jsonb_array_length(current_rows)>5000 OR current_rows IS DISTINCT FROM p_snapshot->'amendments' THEN RAISE EXCEPTION 'settlement amendments source changed' USING ERRCODE='40001'; END IF;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.shipment_id,q.id),'[]'::jsonb) INTO current_rows FROM (SELECT st.id,st.shipment_id,st.status,st.amendment_origin_id,st.effective_stage_id,
  st.effective_sequence_no,st.effective_owner_kind,st.effective_owner_user_id,
  st.effective_duration_days,st.effective_cost_cents::text
  FROM public.shipment_effective_steps st JOIN public.shipments sh ON sh.id=st.shipment_id
  WHERE sh.listing_version_id=p_version ORDER BY st.shipment_id,st.id LIMIT 5001) q;
 IF jsonb_array_length(current_rows)>5000 OR current_rows IS DISTINCT FROM p_snapshot->'effectiveSteps' THEN RAISE EXCEPTION 'settlement effectiveSteps source changed' USING ERRCODE='40001'; END IF;
 SELECT to_jsonb(q) INTO current_rows FROM (SELECT EXISTS(SELECT 1 FROM public.funding_requests WHERE listing_id=p_listing AND status IN ('proposed','approved')) funding,
  EXISTS(SELECT 1 FROM public.listing_cancellations WHERE listing_id=p_listing AND status IN ('proposed','approved','executed')) cancellation,
  EXISTS(SELECT 1 FROM public.expense_overrun_requests WHERE listing_id=p_listing AND status IN ('proposed','approved')) overrun,
  EXISTS(SELECT 1 FROM public.sale_proceeds_utilizations u JOIN public.shipment_sale_receipts r ON r.id=u.receipt_id JOIN public.shipments s ON s.id=r.shipment_id WHERE s.listing_version_id=p_version AND u.status IN ('proposed','approved')) proceeds,
  EXISTS(SELECT 1 FROM public.shipment_receipt_requests q JOIN public.shipment_sales z ON z.id=q.sale_id JOIN public.shipments s ON s.id=z.shipment_id WHERE s.listing_version_id=p_version AND q.status IN ('pending','returned')) receipt_requests,
  EXISTS(SELECT 1 FROM public.shipment_sale_shortfalls q JOIN public.shipment_sales z ON z.id=q.sale_id JOIN public.shipments s ON s.id=z.shipment_id WHERE s.listing_version_id=p_version AND q.status IN ('proposed','approved')) shortfall_policy_review,
  EXISTS(SELECT 1 FROM public.shipment_resolutions q JOIN public.shipments s ON s.id=q.shipment_id WHERE s.listing_version_id=p_version AND q.status IN ('proposed','approved')) pending_resolution,
  EXISTS(SELECT 1 FROM public.sale_payment_exceptions e JOIN public.shipment_receipt_requests q ON q.id=e.request_id JOIN public.shipment_sales z ON z.id=e.sale_id JOIN public.shipments s ON s.id=z.shipment_id WHERE s.listing_version_id=p_version AND q.status<>'rejected') payment_exception,
  EXISTS(SELECT 1 FROM public.sale_proceeds_utilizations u JOIN public.shipment_expenses e ON e.id=u.target_expense_id JOIN public.shipments sh ON sh.id=e.shipment_id WHERE sh.listing_version_id=p_version AND u.status IN ('proposed','approved')) incoming_proceeds,
  EXISTS(SELECT 1 FROM public.shipment_incident_reports i JOIN public.shipments sh ON sh.id=i.shipment_id WHERE sh.listing_version_id=p_version AND i.status IN ('reported','reviewed')) pending_incident,
  EXISTS(SELECT 1 FROM public.settlements WHERE listing_id=p_listing) existing_settlement) q;
 IF current_rows IS DISTINCT FROM p_snapshot->'pending' THEN RAISE EXCEPTION 'settlement pending source changed' USING ERRCODE='40001'; END IF;
END $$;
REVOKE ALL ON FUNCTION public.assert_v11_settlement_approval_source(uuid,uuid,jsonb) FROM PUBLIC,shehnat_api_trade;

-- Exact ordinary (non-shareholder) distribution plan. All zero amounts are
-- omitted; a zero-distribution plan has no journal lines. Repeated wallet
-- destinations are aggregated only in the proposed journal, not allocations.
CREATE FUNCTION public.v11_general_settlement_distribution_plan(p_calc jsonb,p_manager uuid,p_escrow uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE distributions jsonb; lines jsonb; total numeric; distributable numeric; missing integer; n integer;
BEGIN
 IF jsonb_typeof(p_calc) IS DISTINCT FROM 'object' OR jsonb_typeof(p_calc->'allocations') IS DISTINCT FROM 'array'
 OR jsonb_array_length(p_calc->'allocations') NOT BETWEEN 1 AND 5000
 OR coalesce(p_calc->>'state','') NOT IN ('calculated','zero_distribution_independent_approval_required')
 OR p_calc->>'shareholder' IS DISTINCT FROM '0' OR p_calc->>'reserve' IS DISTINCT FROM '0'
 OR p_calc->'shareholderBeneficiaries' IS DISTINCT FROM '[]'::jsonb
 OR p_manager IS NULL OR NOT EXISTS(SELECT 1 FROM public.ledger_accounts WHERE id=p_escrow AND kind='escrow')
 THEN RAISE EXCEPTION 'unsupported settlement distribution plan' USING ERRCODE='23514'; END IF;
 IF EXISTS(SELECT 1 FROM unnest(ARRAY[p_calc->>'distributable',p_calc->>'fee',p_calc->>'manager',p_calc->>'treasuryPayout',p_calc->>'participantPayout']) x
 WHERE x IS NULL OR x !~ '^(0|[1-9][0-9]{0,18})$' OR x::numeric>9223372036854775807)
 OR EXISTS(SELECT 1 FROM jsonb_array_elements(p_calc->'allocations') a
 WHERE coalesce(a->>'source','') NOT IN ('investor','manager','treasury') OR a->>'id' IS NULL OR a->>'payout' IS NULL
 OR a->>'payout' !~ '^(0|[1-9][0-9]{0,18})$' OR (a->>'payout')::numeric>9223372036854775807
 OR (a->>'source'<>'treasury' AND a->>'partyId' IS NULL) OR (a->>'source'='treasury' AND a->>'partyId' IS NOT NULL)
 OR (a->>'source'='manager' AND a->>'partyId' IS DISTINCT FROM p_manager::text))
 OR (SELECT count(DISTINCT a->>'id') FROM jsonb_array_elements(p_calc->'allocations') a)<>jsonb_array_length(p_calc->'allocations')
 THEN RAISE EXCEPTION 'invalid settlement distribution inputs' USING ERRCODE='23514'; END IF;
 distributable:=(p_calc->>'distributable')::numeric;
 IF (SELECT coalesce(sum((a->>'payout')::numeric),0) FROM jsonb_array_elements(p_calc->'allocations') a WHERE a->>'source'='treasury')<>(p_calc->>'treasuryPayout')::numeric
 OR (SELECT coalesce(sum((a->>'payout')::numeric),0) FROM jsonb_array_elements(p_calc->'allocations') a WHERE a->>'source'<>'treasury')<>(p_calc->>'participantPayout')::numeric
 OR (p_calc->>'participantPayout')::numeric+(p_calc->>'treasuryPayout')::numeric+(p_calc->>'manager')::numeric+(p_calc->>'fee')::numeric<>distributable
 OR p_calc->'zeroDistribution' IS DISTINCT FROM to_jsonb(distributable=0)
 OR p_calc->'monetaryJournalRequired' IS DISTINCT FROM to_jsonb(distributable<>0)
 THEN RAISE EXCEPTION 'settlement distribution conservation failure' USING ERRCODE='23514'; END IF;
 WITH dest AS (
 SELECT CASE WHEN a->>'source'='treasury' THEN 'treasury_capital_and_result' ELSE 'capital_and_result' END distribution_kind,
 (a->>'id')::uuid contribution_id,(a->>'partyId')::uuid party_id,
 CASE WHEN a->>'source'='treasury' THEN 'treasury' ELSE 'wallet' END account_kind,(a->>'payout')::numeric amount
 FROM jsonb_array_elements(p_calc->'allocations') a
 UNION ALL SELECT 'manager_share',NULL::uuid,p_manager,'wallet',(p_calc->>'manager')::numeric
 UNION ALL SELECT 'service_fee',NULL::uuid,NULL::uuid,'revenue',(p_calc->>'fee')::numeric
 ), resolved AS (
 SELECT d.*,a.id account_id FROM dest d LEFT JOIN public.ledger_accounts a
 ON a.kind=d.account_kind AND a.party_id IS NOT DISTINCT FROM d.party_id WHERE d.amount>0
 ) SELECT coalesce(jsonb_agg(jsonb_build_object('kind',distribution_kind,'contributionId',contribution_id,'partyId',party_id,
 'accountId',account_id,'amountCents',amount::bigint::text) ORDER BY distribution_kind,contribution_id,account_id),'[]'::jsonb),
 coalesce(sum(amount),0),count(*) FILTER(WHERE account_id IS NULL),count(*)
 INTO distributions,total,missing,n FROM resolved;
 IF missing<>0 OR total<>distributable OR (distributable>0 AND n<1)
 THEN RAISE EXCEPTION 'missing destination or unbalanced settlement' USING ERRCODE='23514'; END IF;
 IF distributable=0 THEN lines:='[]'::jsonb;
 ELSE
  SELECT jsonb_agg(jsonb_build_object('account_id',account_id,'amount_cents',amount::text) ORDER BY account_id) INTO lines
  FROM (SELECT (d->>'accountId')::uuid account_id,sum((d->>'amountCents')::bigint) amount
  FROM jsonb_array_elements(distributions) d GROUP BY 1 UNION ALL SELECT p_escrow,-distributable) q;
  IF jsonb_array_length(lines) NOT BETWEEN 2 AND 10000 THEN RAISE EXCEPTION 'settlement journal capacity'; END IF;
 END IF;
 RETURN jsonb_build_object('distributions',distributions,'journalLines',lines,'distributableCents',distributable::text,
 'zeroDistribution',distributable=0,'monetaryJournalRequired',distributable<>0,'postingAuthorized',false);
END $$;
REVOKE ALL ON FUNCTION public.v11_general_settlement_distribution_plan(jsonb,uuid,uuid) FROM PUBLIC,shehnat_api_trade;

CREATE TABLE public.settlement_v11_financial_decisions(
 diagnostic_id uuid PRIMARY KEY,
 candidate_hash text NOT NULL,
 listing_id uuid NOT NULL REFERENCES public.listings(id),
 listing_version_id uuid NOT NULL,
 source_hash text NOT NULL CHECK(source_hash ~ '^[0-9a-f]{64}$'),
 decided_by uuid NOT NULL REFERENCES public.users(id),
 decision text NOT NULL CHECK(decision IN ('approve_settlement','return_for_correction')),
 reason text NOT NULL CHECK(length(btrim(reason)) BETWEEN 1 AND 1000),
 plan jsonb NOT NULL CHECK(jsonb_typeof(plan)='object'),
 plan_hash text NOT NULL CHECK(plan_hash=encode(sha256(convert_to(plan::text,'UTF8')),'hex')),
 decided_at timestamptz NOT NULL DEFAULT clock_timestamp(),
 FOREIGN KEY(diagnostic_id,candidate_hash) REFERENCES public.settlement_v11_allocation_candidates(diagnostic_id,candidate_hash),
 FOREIGN KEY(listing_version_id,listing_id) REFERENCES public.listing_versions(id,listing_id),
 CHECK(plan->>'diagnosticId' IS NOT DISTINCT FROM diagnostic_id::text),
 CHECK(plan->>'candidateHash' IS NOT DISTINCT FROM candidate_hash),
 CHECK(plan->>'sourceHash' IS NOT DISTINCT FROM source_hash),
 CHECK(plan->>'listingId' IS NOT DISTINCT FROM listing_id::text),
 CHECK(plan->>'listingVersionId' IS NOT DISTINCT FROM listing_version_id::text),
 CHECK(plan->>'decision' IS NOT DISTINCT FROM decision),
 CHECK(plan->'financialApproval' IS NOT DISTINCT FROM to_jsonb(decision='approve_settlement')),
 CHECK(plan->'postingAuthorized' IS NOT DISTINCT FROM 'false'::jsonb AND plan->'sourceFrozen' IS NOT DISTINCT FROM 'false'::jsonb)
);
ALTER TABLE public.settlement_v11_financial_decisions ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.settlement_v11_financial_decisions FROM PUBLIC,shehnat_api_trade;
CREATE TRIGGER immutable_v11_financial_decision BEFORE UPDATE OR DELETE ON public.settlement_v11_financial_decisions FOR EACH ROW EXECUTE FUNCTION public.common_reject_mutation();
CREATE TRIGGER immutable_v11_financial_decision_truncate BEFORE TRUNCATE ON public.settlement_v11_financial_decisions FOR EACH STATEMENT EXECUTE FUNCTION public.common_reject_mutation();

CREATE FUNCTION public.prepare_v11_general_settlement_decision(p_actor uuid,p_diagnostic uuid,p_hash text,p_decision text) RETURNS jsonb
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE d public.settlement_diagnostic_revisions%ROWTYPE; x public.settlement_v11_allocation_candidates%ROWTYPE;
 p public.settlement_preparation_evidence%ROWTYPE; e public.settlement_expense_liability_evidence%ROWTYPE;
 l public.listings%ROWTYPE; fresh jsonb; calc jsonb; plan jsonb; recon jsonb; reviewer uuid; prep_reviewer uuid;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 IF current_setting('transaction_isolation') NOT IN ('repeatable read','serializable') THEN RAISE EXCEPTION 'consistent financial approval transaction required' USING ERRCODE='25001'; END IF;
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
REVOKE ALL ON FUNCTION public.prepare_v11_general_settlement_decision(uuid,uuid,text,text) FROM PUBLIC,shehnat_api_trade;

CREATE FUNCTION public.guard_v11_general_settlement_decision() RETURNS trigger
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE expected jsonb;
BEGIN
 expected:=public.prepare_v11_general_settlement_decision(NEW.decided_by,NEW.diagnostic_id,NEW.candidate_hash,NEW.decision);
 IF NEW.plan IS DISTINCT FROM expected OR NEW.plan_hash IS DISTINCT FROM encode(sha256(convert_to(expected::text,'UTF8')),'hex')
 THEN RAISE EXCEPTION 'settlement financial decision plan mismatch' USING ERRCODE='23514'; END IF;
 RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION public.guard_v11_general_settlement_decision() FROM PUBLIC,shehnat_api_trade;
CREATE TRIGGER guard_v11_general_settlement_decision BEFORE INSERT ON public.settlement_v11_financial_decisions
 FOR EACH ROW EXECUTE FUNCTION public.guard_v11_general_settlement_decision();

CREATE FUNCTION public.decide_v11_general_settlement(p_actor uuid,p_diagnostic uuid,p_hash text,p_decision text,p_reason text) RETURNS jsonb
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE d public.settlement_diagnostic_revisions%ROWTYPE; saved public.settlement_v11_financial_decisions%ROWTYPE; plan jsonb;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 IF NOT public.v11_general_settlement_approval_enabled() THEN RAISE EXCEPTION 'general settlement approval disabled' USING ERRCODE='55000'; END IF;
 IF current_setting('transaction_isolation') NOT IN ('repeatable read','serializable') THEN RAISE EXCEPTION 'consistent financial approval transaction required' USING ERRCODE='25001'; END IF;
 IF p_diagnostic IS NULL OR p_hash IS NULL OR p_hash !~ '^[0-9a-f]{64}$' OR p_decision IS NULL OR p_decision NOT IN ('approve_settlement','return_for_correction')
 OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 THEN RAISE EXCEPTION 'invalid settlement financial decision' USING ERRCODE='22023'; END IF;
 SELECT * INTO STRICT d FROM public.settlement_diagnostic_revisions WHERE id=p_diagnostic;
 PERFORM 1 FROM public.listings WHERE id=d.listing_id FOR UPDATE;
 SELECT * INTO saved FROM public.settlement_v11_financial_decisions WHERE diagnostic_id=d.id;
 IF FOUND THEN
  IF saved.plan ? 'settlementScope' THEN RAISE EXCEPTION 'specialized financial decision requires dedicated command' USING ERRCODE='23514'; END IF;
  IF saved.candidate_hash<>p_hash OR saved.decided_by<>p_actor OR saved.decision<>p_decision OR saved.reason<>btrim(p_reason)
  THEN RAISE EXCEPTION 'settlement financial decision conflict' USING ERRCODE='40001'; END IF;
 ELSE
  plan:=public.prepare_v11_general_settlement_decision(p_actor,d.id,p_hash,p_decision);
  INSERT INTO public.settlement_v11_financial_decisions(diagnostic_id,candidate_hash,listing_id,listing_version_id,source_hash,
   decided_by,decision,reason,plan,plan_hash)
  VALUES(d.id,p_hash,d.listing_id,d.listing_version_id,plan->>'sourceHash',p_actor,p_decision,btrim(p_reason),plan,encode(sha256(convert_to(plan::text,'UTF8')),'hex'))
  RETURNING * INTO saved;
  INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details)
  VALUES(p_actor,'user','settlement.v11.financial_decision','listing',d.listing_id,
  jsonb_build_object('diagnosticId',d.id,'candidateHash',p_hash,'planHash',saved.plan_hash,'decision',saved.decision));
 END IF;
 RETURN jsonb_build_object('diagnosticId',saved.diagnostic_id,'candidateHash',saved.candidate_hash,'planHash',saved.plan_hash,
 'decision',saved.decision,'decidedAt',saved.decided_at,'financialApproval',saved.decision='approve_settlement',
 'sourceFrozen',false,'postingAuthorized',false,'executionEnabled',false,'settlementStateChanged',false);
END $$;
REVOKE ALL ON FUNCTION public.decide_v11_general_settlement(uuid,uuid,text,text,text) FROM PUBLIC,shehnat_api_trade;

-- Specialized shortfall source evidence only. This is intentionally separate
-- from ordinary financial approval. It does not create a settlement, grant
-- authority, recognize a receivable, or determine subsequent recovery policy.
CREATE FUNCTION public.v11_approved_shortfall_source(p_actor uuid,p_listing uuid,p_shortfall uuid)
RETURNS jsonb LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE l public.listings%ROWTYPE; f public.shipment_sale_shortfalls%ROWTYPE;
 sale public.shipment_sales%ROWTYPE; sh public.shipments%ROWTYPE;
 doc_hash text; receipts jsonb; cash numeric; recon jsonb; body jsonb;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 IF current_setting('transaction_isolation') NOT IN ('repeatable read','serializable')
 THEN RAISE EXCEPTION 'consistent shortfall source transaction required' USING ERRCODE='25001'; END IF;
 SELECT * INTO STRICT l FROM public.listings WHERE id=p_listing;
 SELECT * INTO STRICT f FROM public.shipment_sale_shortfalls WHERE id=p_shortfall;
 SELECT * INTO STRICT sale FROM public.shipment_sales WHERE id=f.sale_id;
 SELECT * INTO STRICT sh FROM public.shipments WHERE id=sale.shipment_id;
 IF l.status<>'live' OR l.approved_version_id IS DISTINCT FROM sh.listing_version_id
 OR sale.status<>'confirmed' OR sale.sale_kind<>'original'
 OR f.status<>'approved' OR f.decided_by IS NULL OR f.decided_at IS NULL
 OR f.decided_by=f.requested_by OR f.sale_version<>sale.version
 OR f.receipt_snapshot_cents+f.amount_cents<>sale.amount_cents
 OR EXISTS(SELECT 1 FROM public.shipment_receipt_requests q WHERE q.sale_id=sale.id AND q.status IN ('pending','returned'))
 THEN RAISE EXCEPTION 'approved original shortfall source required' USING ERRCODE='23514'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.listing_versions v JOIN public.financial_rule_versions r ON r.id=v.financial_rule_version_id
 WHERE v.id=l.approved_version_id AND r.status='approved' AND r.calculation_version='SHEHNAT-FBR-001-v1.1'
 AND r.parameters->>'policy'='SHEHNAT-FBR-001-v1.1' AND r.effective_from<=transaction_timestamp()
 AND (r.effective_to IS NULL OR r.effective_to>transaction_timestamp()))
 THEN RAISE EXCEPTION 'approved pinned v1.1 rule required' USING ERRCODE='55000'; END IF;
 SELECT dv.sha256::text INTO doc_hash FROM public.shipment_sale_evidence e
 JOIN public.document_versions dv ON dv.id=e.document_version_id
 JOIN public.documents d ON d.id=dv.document_id
 WHERE e.shipment_id=sh.id AND e.purpose='sale_shortfall' AND dv.id=f.evidence_version_id
 AND dv.scan_status='clean' AND d.status='active' AND d.document_type='sale_shortfall';
 IF doc_hash IS NULL THEN RAISE EXCEPTION 'clean scoped shortfall evidence required' USING ERRCODE='23514'; END IF;
 SELECT coalesce(jsonb_agg(public.v11_legacy_recovery_receipt_source(r.id) ORDER BY r.id),'[]'::jsonb)
 INTO receipts FROM (SELECT id FROM public.shipment_sale_receipts WHERE sale_id=sale.id ORDER BY id LIMIT 5001) r;
 SELECT coalesce(sum((x->>'amountCents')::numeric),0) INTO cash FROM jsonb_array_elements(receipts) x;
 IF jsonb_array_length(receipts) NOT BETWEEN 1 AND 5000 OR cash IS DISTINCT FROM f.receipt_snapshot_cents::numeric
 THEN RAISE EXCEPTION 'shortfall receipt snapshot mismatch' USING ERRCODE='40001'; END IF;
 recon:=public.sale_listing_reconciliation(p_actor,l.id);
 IF recon->'preconditionsSatisfied' IS DISTINCT FROM 'true'::jsonb OR recon->>'reconciliationStatus' IS DISTINCT FROM 'matched'
 THEN RAISE EXCEPTION 'shortfall listing reconciliation incomplete' USING ERRCODE='23514'; END IF;
 body:=jsonb_build_object('listingId',l.id,'listingVersionId',l.approved_version_id,'listingVersion',l.version,
 'shipmentId',sh.id,'saleId',sale.id,'saleVersion',sale.version,'shortfallId',f.id,'invoiceCents',sale.amount_cents::text,
 'receivedCents',cash::text,'shortfallCents',f.amount_cents::text,'requestedBy',f.requested_by,'decidedBy',f.decided_by,
 'decidedAt',f.decided_at,'evidenceVersionId',f.evidence_version_id,'evidenceSha256',doc_hash,'receipts',receipts,
 'reconciliation',recon,'financialApproval',false,'postingAuthorized',false,'sourceFrozen',false);
 RETURN jsonb_build_object('source',body,'sourceHash',encode(sha256(convert_to(body::text,'UTF8')),'hex'));
END $$;
REVOKE ALL ON FUNCTION public.v11_approved_shortfall_source(uuid,uuid,uuid) FROM PUBLIC,shehnat_api_trade;

-- Durable, nonfinancial source capture and independent examination. Source
-- revisions coexist by exact digest; neither evidence nor examination is a
-- financial decision. No new runtime grant or posting gate.
CREATE TABLE public.settlement_v11_shortfall_sources(
 shortfall_id uuid NOT NULL REFERENCES public.shipment_sale_shortfalls(id),
 source_hash text NOT NULL CHECK(source_hash=encode(sha256(convert_to(source::text,'UTF8')),'hex')),
 listing_id uuid NOT NULL REFERENCES public.listings(id),
 listing_version_id uuid NOT NULL,
 maker_id uuid NOT NULL REFERENCES public.users(id),
 source jsonb NOT NULL CHECK(jsonb_typeof(source)='object'),
 captured_at timestamptz NOT NULL DEFAULT clock_timestamp(),
 PRIMARY KEY(shortfall_id,source_hash),
 FOREIGN KEY(listing_version_id,listing_id) REFERENCES public.listing_versions(id,listing_id),
 CHECK(source->>'shortfallId' IS NOT DISTINCT FROM shortfall_id::text
 AND source->>'listingId' IS NOT DISTINCT FROM listing_id::text
 AND source->>'listingVersionId' IS NOT DISTINCT FROM listing_version_id::text
 AND source->'financialApproval' IS NOT DISTINCT FROM 'false'::jsonb
 AND source->'postingAuthorized' IS NOT DISTINCT FROM 'false'::jsonb
 AND source->'sourceFrozen' IS NOT DISTINCT FROM 'false'::jsonb)
);
CREATE TABLE public.settlement_v11_shortfall_source_reviews(
 shortfall_id uuid NOT NULL, source_hash text NOT NULL,
 reviewer_id uuid NOT NULL REFERENCES public.users(id),
 disposition text NOT NULL CHECK(disposition IN ('evidence_examined','return_for_correction')),
 reason text NOT NULL CHECK(length(btrim(reason)) BETWEEN 1 AND 1000),
 reviewed_at timestamptz NOT NULL DEFAULT clock_timestamp(),
 PRIMARY KEY(shortfall_id,source_hash),
 FOREIGN KEY(shortfall_id,source_hash) REFERENCES public.settlement_v11_shortfall_sources(shortfall_id,source_hash)
);
ALTER TABLE public.settlement_v11_shortfall_sources ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.settlement_v11_shortfall_source_reviews ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.settlement_v11_shortfall_sources,public.settlement_v11_shortfall_source_reviews FROM PUBLIC,shehnat_api_trade;
CREATE TRIGGER immutable_v11_shortfall_source BEFORE UPDATE OR DELETE ON public.settlement_v11_shortfall_sources FOR EACH ROW EXECUTE FUNCTION public.common_reject_mutation();
CREATE TRIGGER immutable_v11_shortfall_source_truncate BEFORE TRUNCATE ON public.settlement_v11_shortfall_sources FOR EACH STATEMENT EXECUTE FUNCTION public.common_reject_mutation();
CREATE TRIGGER immutable_v11_shortfall_review BEFORE UPDATE OR DELETE ON public.settlement_v11_shortfall_source_reviews FOR EACH ROW EXECUTE FUNCTION public.common_reject_mutation();
CREATE TRIGGER immutable_v11_shortfall_review_truncate BEFORE TRUNCATE ON public.settlement_v11_shortfall_source_reviews FOR EACH STATEMENT EXECUTE FUNCTION public.common_reject_mutation();

CREATE FUNCTION public.guard_v11_shortfall_source() RETURNS trigger
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE fresh jsonb;
BEGIN
 PERFORM 1 FROM public.listings WHERE id=NEW.listing_id FOR UPDATE;
 fresh:=public.v11_approved_shortfall_source(NEW.maker_id,NEW.listing_id,NEW.shortfall_id);
 IF fresh->>'sourceHash' IS DISTINCT FROM NEW.source_hash OR fresh->'source' IS DISTINCT FROM NEW.source
 THEN RAISE EXCEPTION 'shortfall source changed' USING ERRCODE='40001'; END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER guard_v11_shortfall_source BEFORE INSERT ON public.settlement_v11_shortfall_sources FOR EACH ROW EXECUTE FUNCTION public.guard_v11_shortfall_source();
CREATE FUNCTION public.guard_v11_shortfall_source_review() RETURNS trigger
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE saved public.settlement_v11_shortfall_sources%ROWTYPE; fresh jsonb;
BEGIN
 SELECT * INTO STRICT saved FROM public.settlement_v11_shortfall_sources WHERE shortfall_id=NEW.shortfall_id AND source_hash=NEW.source_hash;
 IF saved.maker_id=NEW.reviewer_id THEN RAISE EXCEPTION 'independent shortfall reviewer required' USING ERRCODE='42501'; END IF;
 PERFORM 1 FROM public.listings WHERE id=saved.listing_id FOR UPDATE;
 fresh:=public.v11_approved_shortfall_source(NEW.reviewer_id,saved.listing_id,saved.shortfall_id);
 IF fresh->>'sourceHash' IS DISTINCT FROM saved.source_hash OR fresh->'source' IS DISTINCT FROM saved.source
 THEN RAISE EXCEPTION 'shortfall source changed' USING ERRCODE='40001'; END IF;
 RETURN NEW;
END $$;
CREATE TRIGGER guard_v11_shortfall_source_review BEFORE INSERT ON public.settlement_v11_shortfall_source_reviews FOR EACH ROW EXECUTE FUNCTION public.guard_v11_shortfall_source_review();
REVOKE ALL ON FUNCTION public.guard_v11_shortfall_source(),public.guard_v11_shortfall_source_review() FROM PUBLIC,shehnat_api_trade;

CREATE FUNCTION public.capture_v11_shortfall_source(p_actor uuid,p_listing uuid,p_shortfall uuid,p_hash text) RETURNS jsonb
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE fresh jsonb; saved public.settlement_v11_shortfall_sources%ROWTYPE;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 IF p_hash IS NULL OR p_hash !~ '^[0-9a-f]{64}$' THEN RAISE EXCEPTION 'invalid shortfall digest' USING ERRCODE='22023'; END IF;
 PERFORM 1 FROM public.listings WHERE id=p_listing FOR UPDATE;
 fresh:=public.v11_approved_shortfall_source(p_actor,p_listing,p_shortfall);
 IF fresh->>'sourceHash' IS DISTINCT FROM p_hash THEN RAISE EXCEPTION 'shortfall source changed' USING ERRCODE='40001'; END IF;
 SELECT * INTO saved FROM public.settlement_v11_shortfall_sources WHERE shortfall_id=p_shortfall AND source_hash=p_hash;
 IF FOUND THEN
  IF saved.maker_id<>p_actor OR saved.listing_id<>p_listing OR saved.source IS DISTINCT FROM fresh->'source'
  THEN RAISE EXCEPTION 'shortfall capture conflict' USING ERRCODE='40001'; END IF;
 ELSE
  INSERT INTO public.settlement_v11_shortfall_sources(shortfall_id,source_hash,listing_id,listing_version_id,maker_id,source)
  VALUES(p_shortfall,p_hash,p_listing,(fresh#>>'{source,listingVersionId}')::uuid,p_actor,fresh->'source') RETURNING * INTO saved;
  INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details)
  VALUES(p_actor,'user','settlement.v11.shortfall_source_capture','listing',p_listing,jsonb_build_object('shortfallId',p_shortfall,'sourceHash',p_hash));
 END IF;
 RETURN jsonb_build_object('shortfallId',saved.shortfall_id,'sourceHash',saved.source_hash,'makerId',saved.maker_id,
 'capturedAt',saved.captured_at,'financialApproval',false,'postingAuthorized',false,'sourceFrozen',false);
END $$;
CREATE FUNCTION public.review_v11_shortfall_source(p_actor uuid,p_shortfall uuid,p_hash text,p_disposition text,p_reason text) RETURNS jsonb
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE source_row public.settlement_v11_shortfall_sources%ROWTYPE; saved public.settlement_v11_shortfall_source_reviews%ROWTYPE; fresh jsonb;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 IF p_disposition IS NULL OR p_disposition NOT IN ('evidence_examined','return_for_correction')
 OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000
 THEN RAISE EXCEPTION 'invalid shortfall review' USING ERRCODE='22023'; END IF;
 SELECT * INTO STRICT source_row FROM public.settlement_v11_shortfall_sources WHERE shortfall_id=p_shortfall AND source_hash=p_hash;
 IF source_row.maker_id=p_actor THEN RAISE EXCEPTION 'independent shortfall reviewer required' USING ERRCODE='42501'; END IF;
 PERFORM 1 FROM public.listings WHERE id=source_row.listing_id FOR UPDATE;
 fresh:=public.v11_approved_shortfall_source(p_actor,source_row.listing_id,p_shortfall);
 IF fresh->>'sourceHash' IS DISTINCT FROM p_hash OR fresh->'source' IS DISTINCT FROM source_row.source
 THEN RAISE EXCEPTION 'shortfall source changed' USING ERRCODE='40001'; END IF;
 SELECT * INTO saved FROM public.settlement_v11_shortfall_source_reviews WHERE shortfall_id=p_shortfall AND source_hash=p_hash;
 IF FOUND THEN
  IF saved.reviewer_id<>p_actor OR saved.disposition<>p_disposition OR saved.reason<>btrim(p_reason)
  THEN RAISE EXCEPTION 'shortfall review conflict' USING ERRCODE='40001'; END IF;
 ELSE
  INSERT INTO public.settlement_v11_shortfall_source_reviews(shortfall_id,source_hash,reviewer_id,disposition,reason)
  VALUES(p_shortfall,p_hash,p_actor,p_disposition,btrim(p_reason)) RETURNING * INTO saved;
  INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details)
  VALUES(p_actor,'user','settlement.v11.shortfall_source_review','listing',source_row.listing_id,jsonb_build_object('shortfallId',p_shortfall,'sourceHash',p_hash,'disposition',p_disposition));
 END IF;
 RETURN jsonb_build_object('shortfallId',saved.shortfall_id,'sourceHash',saved.source_hash,'reviewerId',saved.reviewer_id,
 'disposition',saved.disposition,'reviewedAt',saved.reviewed_at,'financialApproval',false,'postingAuthorized',false,'sourceFrozen',false);
END $$;
REVOKE ALL ON FUNCTION public.capture_v11_shortfall_source(uuid,uuid,uuid,text),public.review_v11_shortfall_source(uuid,uuid,text,text,text) FROM PUBLIC,shehnat_api_trade;

-- Source-bound specialized reference preview only. The ordinary approval and
-- executor remain unchanged. Preserve every blocker and never interpret a
-- collection shortfall decision as authorization to distribute funds.
CREATE FUNCTION public.preview_v11_shortfall_settlement(p_actor uuid,p_diagnostic uuid,p_candidate_hash text,p_shortfall uuid,p_source_hash text) RETURNS jsonb
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE d public.settlement_diagnostic_revisions%ROWTYPE; x public.settlement_v11_allocation_candidates%ROWTYPE;
 p public.settlement_preparation_evidence%ROWTYPE; e public.settlement_expense_liability_evidence%ROWTYPE;
 l public.listings%ROWTYPE; ss public.settlement_v11_shortfall_sources%ROWTYPE; sr public.settlement_v11_shortfall_source_reviews%ROWTYPE;
 fresh jsonb; live_source jsonb; calc jsonb; plan jsonb; body jsonb; reviewer uuid; prep_reviewer uuid;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 IF current_setting('transaction_isolation') NOT IN ('repeatable read','serializable')
 THEN RAISE EXCEPTION 'consistent shortfall preview transaction required' USING ERRCODE='25001'; END IF;
 IF p_candidate_hash IS NULL OR p_candidate_hash !~ '^[0-9a-f]{64}$' OR p_source_hash IS NULL OR p_source_hash !~ '^[0-9a-f]{64}$'
 THEN RAISE EXCEPTION 'invalid shortfall preview digest' USING ERRCODE='22023'; END IF;
 SELECT * INTO STRICT d FROM public.settlement_diagnostic_revisions WHERE id=p_diagnostic;
 SELECT * INTO STRICT l FROM public.listings WHERE id=d.listing_id FOR UPDATE;
 SELECT * INTO STRICT x FROM public.settlement_v11_allocation_candidates WHERE diagnostic_id=d.id;
 SELECT * INTO STRICT p FROM public.settlement_preparation_evidence WHERE diagnostic_id=d.id;
 SELECT * INTO STRICT e FROM public.settlement_expense_liability_evidence WHERE diagnostic_id=d.id;
 IF x.maker_id=p_actor OR x.maker_id<>d.captured_by
 THEN RAISE EXCEPTION 'independent shortfall preview reviewer required' USING ERRCODE='42501'; END IF;
 IF x.candidate_hash IS DISTINCT FROM p_candidate_hash THEN RAISE EXCEPTION 'shortfall preview candidate mismatch' USING ERRCODE='40001'; END IF;
 SELECT * INTO ss FROM public.settlement_v11_shortfall_sources WHERE shortfall_id=p_shortfall AND source_hash=p_source_hash;
 IF NOT FOUND OR ss.listing_id IS DISTINCT FROM l.id OR ss.listing_version_id IS DISTINCT FROM d.listing_version_id
 THEN RAISE EXCEPTION 'shortfall preview source mismatch' USING ERRCODE='40001'; END IF;
 SELECT * INTO sr FROM public.settlement_v11_shortfall_source_reviews WHERE shortfall_id=p_shortfall AND source_hash=p_source_hash;
 IF NOT FOUND OR sr.disposition<>'evidence_examined' OR sr.reviewer_id=ss.maker_id
 THEN RAISE EXCEPTION 'independently examined shortfall source required' USING ERRCODE='42501'; END IF;
 PERFORM public.treasury_require_permission(sr.reviewer_id);
 live_source:=public.v11_approved_shortfall_source(p_actor,l.id,p_shortfall);
 IF live_source->>'sourceHash' IS DISTINCT FROM p_source_hash OR live_source->'source' IS DISTINCT FROM ss.source
 THEN RAISE EXCEPTION 'shortfall preview source changed' USING ERRCODE='40001'; END IF;
 SELECT reviewer_id INTO reviewer FROM public.settlement_v11_candidate_reviews WHERE diagnostic_id=d.id AND candidate_hash=p_candidate_hash AND disposition='calculation_checked';
 SELECT reviewed_by INTO prep_reviewer FROM public.settlement_preparation_evidence_reviews WHERE diagnostic_id=d.id AND evidence_hash=p.evidence_hash AND disposition='examined';
 IF reviewer IS NULL OR prep_reviewer IS NULL OR reviewer=x.maker_id OR prep_reviewer=x.maker_id
 THEN RAISE EXCEPTION 'independent source and calculation reviews required' USING ERRCODE='42501'; END IF;
 PERFORM public.treasury_require_permission(reviewer);PERFORM public.treasury_require_permission(prep_reviewer);
 fresh:=public.build_settlement_v11_candidate(d.id);
 IF encode(sha256(convert_to(fresh::text,'UTF8')),'hex') IS DISTINCT FROM p_candidate_hash OR fresh IS DISTINCT FROM x.candidate
 THEN RAISE EXCEPTION 'stale shortfall preview candidate' USING ERRCODE='40001'; END IF;
 PERFORM public.assert_v11_settlement_approval_source(l.id,d.listing_version_id,p.evidence->'snapshot');
 calc:=fresh->'calculation';
 -- Intentionally narrow reference scope: one original approved partial
 -- shortfall, no unpaid expense, refund, shareholder or exceptional loss.
 IF l.status<>'live' OR l.approved_version_id IS DISTINCT FROM d.listing_version_id
 OR (e.evidence->>'pendingExpenseCount')::integer<>0 OR (e.evidence->>'invalidEvidenceCount')::integer<>0
 OR e.evidence->>'unpaidCostCents' IS DISTINCT FROM '0'
 OR p.evidence#>'{snapshot,listing,shareholder_listing}' IS DISTINCT FROM 'false'::jsonb
 OR coalesce(calc->>'state','') NOT IN ('calculated','zero_distribution_independent_approval_required')
 OR EXISTS(SELECT 1 FROM public.settlements WHERE listing_id=l.id)
 OR (SELECT count(*) FROM public.shipment_sale_shortfalls f JOIN public.shipment_sales a ON a.id=f.sale_id JOIN public.shipments h ON h.id=a.shipment_id
 WHERE h.listing_version_id=d.listing_version_id AND f.status IN ('proposed','approved'))<>1
 OR ss.source#>>'{reconciliation,capitalCents}' IS DISTINCT FROM calc->>'capital'
 OR ss.source#>>'{reconciliation,actualEscrowCents}' IS DISTINCT FROM calc->>'escrow'
 OR ss.source#>>'{reconciliation,receivedCents}' IS DISTINCT FROM d.evidence->>'receiptCents'
 THEN RAISE EXCEPTION 'unsupported shortfall reference scope' USING ERRCODE='23514'; END IF;
 PERFORM public.v11_legacy_recovery_receipt_source((a->>'id')::uuid) FROM jsonb_array_elements(p.evidence#>'{snapshot,receipts}') a;
 plan:=public.v11_general_settlement_distribution_plan(calc,l.manager_party_id,(e.evidence->>'escrowAccountId')::uuid);
 body:=jsonb_build_object('diagnosticId',d.id,'listingId',l.id,'listingVersionId',d.listing_version_id,
 'candidateHash',p_candidate_hash,'sourceHash',p_source_hash,'preparationHash',p.evidence_hash,'liabilityHash',e.evidence_hash,
 'financialRuleVersionId',x.financial_rule_version_id,'shortfallId',p_shortfall,'shortfallSource',ss.source,
 'calculation',calc,'referenceDistribution',plan,'blockers',fresh->'blockers'||jsonb_build_array('specialized_shortfall_posting_policy_required'),
 'policyDecisionRequired',true,'financialApproval',false,'postingAuthorized',false,'executionEnabled',false,'sourceFrozen',false,
 'receivableRecognized',false,'settlementStateChanged',false);
 RETURN jsonb_build_object('preview',body,'previewHash',encode(sha256(convert_to(body::text,'UTF8')),'hex'));
END $$;
REVOKE ALL ON FUNCTION public.preview_v11_shortfall_settlement(uuid,uuid,text,uuid,text) FROM PUBLIC,shehnat_api_trade;

-- Owner instructed development to proceed on the proposed narrow shortfall
-- policy. This is not rule publication or live activation. A separate
-- disabled gate and a typed immutable decision are mandatory.
INSERT INTO public.system_settings(key,value,value_type,category,is_editable)
 VALUES('finance.v11_shortfall_settlement_approval_enabled','false','boolean','finance',false);
CREATE FUNCTION public.v11_shortfall_settlement_approval_enabled() RETURNS boolean
LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT coalesce((SELECT value='true'::jsonb FROM public.system_settings WHERE key='finance.v11_shortfall_settlement_approval_enabled'),false)
$$;
REVOKE ALL ON FUNCTION public.v11_shortfall_settlement_approval_enabled() FROM PUBLIC,shehnat_api_trade;

CREATE FUNCTION public.prepare_v11_shortfall_financial_decision(p_actor uuid,p_diagnostic uuid,p_candidate_hash text,p_shortfall uuid,p_source_hash text,p_preview_hash text) RETURNS jsonb
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE v jsonb; body jsonb; prep public.settlement_preparation_evidence%ROWTYPE;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 IF NOT public.v11_shortfall_settlement_approval_enabled() THEN RAISE EXCEPTION 'shortfall settlement approval disabled' USING ERRCODE='55000'; END IF;
 IF p_preview_hash IS NULL OR p_preview_hash !~ '^[0-9a-f]{64}$' THEN RAISE EXCEPTION 'invalid shortfall preview digest' USING ERRCODE='22023'; END IF;
 v:=public.preview_v11_shortfall_settlement(p_actor,p_diagnostic,p_candidate_hash,p_shortfall,p_source_hash);
 IF v->>'previewHash' IS DISTINCT FROM p_preview_hash THEN RAISE EXCEPTION 'shortfall financial preview changed' USING ERRCODE='40001'; END IF;
 body:=v->'preview';
 IF EXISTS(SELECT 1 FROM public.settlement_v11_shortfall_sources s WHERE s.shortfall_id=p_shortfall AND s.source_hash=p_source_hash AND s.maker_id=p_actor)
 THEN RAISE EXCEPTION 'independent shortfall financial approver required' USING ERRCODE='42501'; END IF;
 SELECT * INTO STRICT prep FROM public.settlement_preparation_evidence WHERE diagnostic_id=p_diagnostic;
 -- Approve only the exact narrow plan. Retain original preview blockers as
 -- evidence; the approval itself cannot post, freeze or complete anything.
 RETURN (body->'referenceDistribution')||jsonb_build_object(
 'diagnosticId',p_diagnostic,'candidateHash',p_candidate_hash,'listingId',body->>'listingId','listingVersionId',body->>'listingVersionId',
 'sourceHash',prep.source_hash,'preparationHash',body->>'preparationHash','liabilityHash',body->>'liabilityHash',
 'financialRuleVersionId',body->>'financialRuleVersionId','decision','approve_settlement','settlementScope','approved_original_partial_shortfall',
 'shortfallId',p_shortfall,'shortfallSourceHash',p_source_hash,'previewHash',p_preview_hash,
 'referenceBlockers',body->'blockers','financialApproval',true,'sourceFrozen',false,'postingAuthorized',false,
 'executionEnabled',false,'receivableRecognized',false,'listingClosureAuthorized',false);
END $$;
REVOKE ALL ON FUNCTION public.prepare_v11_shortfall_financial_decision(uuid,uuid,text,uuid,text,text) FROM PUBLIC,shehnat_api_trade;

-- Reuse the immutable financial decision envelope and exact candidate FK,
-- but discriminate the authorized specialized scope in the insert guard.
-- Ordinary decisions cannot claim or replay this scope.
CREATE OR REPLACE FUNCTION public.guard_v11_general_settlement_decision() RETURNS trigger
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE expected jsonb;
BEGIN
 IF NEW.plan ? 'settlementScope' THEN
  IF NEW.plan->>'settlementScope' IS DISTINCT FROM 'approved_original_partial_shortfall' OR NEW.decision<>'approve_settlement'
  THEN RAISE EXCEPTION 'invalid specialized settlement scope' USING ERRCODE='23514'; END IF;
  expected:=public.prepare_v11_shortfall_financial_decision(NEW.decided_by,NEW.diagnostic_id,NEW.candidate_hash,
   (NEW.plan->>'shortfallId')::uuid,NEW.plan->>'shortfallSourceHash',NEW.plan->>'previewHash');
 ELSE
  expected:=public.prepare_v11_general_settlement_decision(NEW.decided_by,NEW.diagnostic_id,NEW.candidate_hash,NEW.decision);
 END IF;
 IF NEW.plan IS DISTINCT FROM expected OR NEW.plan_hash IS DISTINCT FROM encode(sha256(convert_to(expected::text,'UTF8')),'hex')
 THEN RAISE EXCEPTION 'settlement financial decision plan mismatch' USING ERRCODE='23514'; END IF;
 RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION public.guard_v11_general_settlement_decision() FROM PUBLIC,shehnat_api_trade;

CREATE FUNCTION public.approve_v11_shortfall_settlement(p_actor uuid,p_diagnostic uuid,p_candidate_hash text,p_shortfall uuid,p_source_hash text,p_preview_hash text,p_reason text) RETURNS jsonb
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE d public.settlement_diagnostic_revisions%ROWTYPE; saved public.settlement_v11_financial_decisions%ROWTYPE; plan jsonb;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 IF NOT public.v11_shortfall_settlement_approval_enabled() THEN RAISE EXCEPTION 'shortfall settlement approval disabled' USING ERRCODE='55000'; END IF;
 IF current_setting('transaction_isolation') NOT IN ('repeatable read','serializable') THEN RAISE EXCEPTION 'consistent shortfall approval transaction required' USING ERRCODE='25001'; END IF;
 IF p_diagnostic IS NULL OR p_shortfall IS NULL OR p_candidate_hash IS NULL OR p_candidate_hash !~ '^[0-9a-f]{64}$'
 OR p_source_hash IS NULL OR p_source_hash !~ '^[0-9a-f]{64}$' OR p_preview_hash IS NULL OR p_preview_hash !~ '^[0-9a-f]{64}$'
 OR length(btrim(coalesce(p_reason,''))) NOT BETWEEN 1 AND 1000 THEN RAISE EXCEPTION 'invalid shortfall financial decision' USING ERRCODE='22023'; END IF;
 SELECT * INTO STRICT d FROM public.settlement_diagnostic_revisions WHERE id=p_diagnostic;
 PERFORM 1 FROM public.listings WHERE id=d.listing_id FOR UPDATE;
 -- Revalidate even on replay; a stale original closure cannot be approved.
 plan:=public.prepare_v11_shortfall_financial_decision(p_actor,p_diagnostic,p_candidate_hash,p_shortfall,p_source_hash,p_preview_hash);
 SELECT * INTO saved FROM public.settlement_v11_financial_decisions WHERE diagnostic_id=p_diagnostic;
 IF FOUND THEN
  IF saved.candidate_hash<>p_candidate_hash OR saved.decided_by<>p_actor OR saved.decision<>'approve_settlement'
  OR saved.reason<>btrim(p_reason) OR saved.plan IS DISTINCT FROM plan
  THEN RAISE EXCEPTION 'shortfall financial decision conflict' USING ERRCODE='40001'; END IF;
 ELSE
  INSERT INTO public.settlement_v11_financial_decisions(diagnostic_id,candidate_hash,listing_id,listing_version_id,source_hash,decided_by,decision,reason,plan,plan_hash)
  VALUES(d.id,p_candidate_hash,d.listing_id,d.listing_version_id,plan->>'sourceHash',p_actor,'approve_settlement',btrim(p_reason),plan,encode(sha256(convert_to(plan::text,'UTF8')),'hex')) RETURNING * INTO saved;
  INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details)
  VALUES(p_actor,'user','settlement.v11.shortfall_financial_approval','listing',d.listing_id,
  jsonb_build_object('diagnosticId',d.id,'shortfallId',p_shortfall,'previewHash',p_preview_hash,'planHash',saved.plan_hash));
 END IF;
 RETURN jsonb_build_object('diagnosticId',saved.diagnostic_id,'candidateHash',saved.candidate_hash,'planHash',saved.plan_hash,
 'shortfallId',p_shortfall,'shortfallSourceHash',p_source_hash,'previewHash',p_preview_hash,'decidedBy',saved.decided_by,'decidedAt',saved.decided_at,
 'financialApproval',true,'postingAuthorized',false,'executionEnabled',false,'sourceFrozen',false,'listingClosureAuthorized',false);
END $$;
REVOKE ALL ON FUNCTION public.approve_v11_shortfall_settlement(uuid,uuid,text,uuid,text,text,text) FROM PUBLIC,shehnat_api_trade;
COMMIT;
