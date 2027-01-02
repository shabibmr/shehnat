BEGIN;
SET LOCAL search_path=public,pg_catalog;

-- Payout from escrow: operations proposes, a different finance person or the owner
-- approves and the money moves, or sends it back with a reason. These commands only
-- put the existing v1.1 settlement engine (198-210) behind the restricted runtime:
-- its calculation, independence, reconciliation, locking and journal checks all still
-- decide, and its approval, execution and internal funding switches stay off by default.

-- Owner, operations and finance work on every deal; reviewers only on their own (owner decision 2027-01-02).
CREATE FUNCTION public.deal_staff(p_actor uuid) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT coalesce((c->>'operations')::boolean,false) OR coalesce((c->>'finance')::boolean,false) FROM (SELECT public.overrun_staff_capabilities(p_actor) c) x
$$;
REVOKE ALL ON FUNCTION public.deal_staff(uuid) FROM PUBLIC;

-- The evidence that settlement-snapshot.ts builds for operators, read inside the database
-- so that the restricted runtime never supplies it. assert_v11_settlement_approval_source
-- (208) re-reads and compares every part before an approval and again before payment.
CREATE FUNCTION public.payout_source(p_listing uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE l public.listings%ROWTYPE; listing jsonb; shipments jsonb; contributions jsonb; receipts jsonb; payments jsonb; amendments jsonb; steps jsonb; pending jsonb;
 snapshot jsonb; expected numeric; blockers text[]:=ARRAY[]::text[];
BEGIN
 SELECT * INTO l FROM public.listings WHERE id=p_listing AND approved_version_id IS NOT NULL;
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 SELECT to_jsonb(q) INTO listing FROM (SELECT l.id,l.status,l.version,l.approved_version_id,v.financial_rule_version_id,l.manager_party_id,encode(sha256(convert_to(v.terms_snapshot::text,'UTF8')),'hex') terms_hash,encode(sha256(convert_to(r.parameters::text,'UTF8')),'hex') rule_parameters_hash,r.status rule_status,r.calculation_version,r.effective_from,r.effective_to,(r.effective_from<=transaction_timestamp() AND (r.effective_to IS NULL OR r.effective_to>transaction_timestamp())) rule_effective,
  (v.investor_profit_pct*10000)::bigint::text pool_pct_millionths,
  (EXISTS(SELECT 1 FROM public.listing_parties p WHERE p.listing_version_id=v.id AND p.is_shareholder) OR EXISTS(SELECT 1 FROM public.listing_shareholder_approvals x WHERE x.listing_version_id=v.id)) shareholder_listing,
  (SELECT b.balance_cents::text FROM public.ledger_accounts a JOIN public.ledger_balances b ON b.account_id=a.id WHERE a.listing_id=l.id AND a.kind='escrow') escrow_cents
  FROM public.listing_versions v JOIN public.financial_rule_versions r ON r.id=v.financial_rule_version_id WHERE v.id=l.approved_version_id) q;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.id),'[]'::jsonb) INTO shipments FROM (SELECT s.id,p.derived_stage,public.shipment_plan_revision(s.id) plan_revision,
  coalesce((SELECT x.version FROM public.shipment_execution_runs x WHERE x.shipment_id=s.id),0) execution_version,
  EXISTS(SELECT 1 FROM public.shipment_sales z WHERE z.shipment_id=s.id AND z.status='confirmed') has_confirmed_sale,
  EXISTS(SELECT 1 FROM public.shipment_resolutions r WHERE r.shipment_id=s.id AND r.resolution_type='write_off' AND r.status='executed') has_executed_writeoff,
  EXISTS(SELECT 1 FROM public.shipment_sales z WHERE z.shipment_id=s.id AND (z.status IN ('draft','proposed','returned') OR (z.status='confirmed' AND z.amount_cents<>(SELECT coalesce(sum(x.amount_cents),0) FROM public.shipment_sale_receipts x WHERE x.sale_id=z.id)))) unresolved_sale,
  EXISTS(SELECT 1 FROM public.shipment_expenses e WHERE e.shipment_id=s.id AND (e.status IN ('planned','proposed','approved') OR (e.status='closed' AND e.actual_amount_cents IS DISTINCT FROM (SELECT coalesce(sum(p.amount_cents),0) FROM public.expense_payments p WHERE p.expense_id=e.id)))) unresolved_expense
  FROM public.shipments s JOIN public.shipment_progress p ON p.shipment_id=s.id WHERE s.listing_version_id=l.approved_version_id ORDER BY s.id LIMIT 5001) q;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.id),'[]'::jsonb) INTO contributions FROM (SELECT c.id,c.listing_version_id,c.source,c.party_id,c.source_account_id,c.funding_request_id,c.created_by,c.amount_cents::text,c.ledger_transaction_id,
  (EXISTS(SELECT 1 FROM public.ledger_transactions t WHERE t.id=c.ledger_transaction_id AND t.status='posted' AND t.kind='listing_'||c.source||'_funding' AND t.reference=CASE WHEN c.source='treasury' THEN c.funding_request_id::text ELSE c.listing_id::text END AND t.created_by=c.created_by AND t.reverses_transaction_id IS NULL) AND (SELECT count(*) FROM public.ledger_entries x WHERE x.transaction_id=c.ledger_transaction_id)=2 AND EXISTS(SELECT 1 FROM public.ledger_entries x WHERE x.transaction_id=c.ledger_transaction_id AND x.account_id=c.source_account_id AND x.amount_cents=-c.amount_cents) AND EXISTS(SELECT 1 FROM public.ledger_entries x WHERE x.transaction_id=c.ledger_transaction_id AND x.account_id=a.id AND x.amount_cents=c.amount_cents) AND NOT EXISTS(SELECT 1 FROM public.ledger_transactions t WHERE t.reverses_transaction_id=c.ledger_transaction_id AND t.status='posted')) journal_valid,
  EXISTS(SELECT 1 FROM public.contribution_refunds r WHERE r.contribution_id=c.id) refunded FROM public.contributions c LEFT JOIN public.ledger_accounts a ON a.listing_id=c.listing_id AND a.kind='escrow' WHERE c.listing_id=p_listing ORDER BY c.id LIMIT 5001) q;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.id),'[]'::jsonb) INTO receipts FROM (SELECT r.id,r.shipment_id,r.sale_id,q.id receipt_request_id,r.external_account_id,r.created_by,r.amount_cents::text,r.ledger_transaction_id,
  (EXISTS(SELECT 1 FROM public.ledger_transactions t WHERE t.id=r.ledger_transaction_id AND t.status='posted' AND t.kind='shipment_sale_receipt' AND t.reference=q.id::text AND t.created_by=r.created_by AND t.reverses_transaction_id IS NULL) AND (SELECT count(*) FROM public.ledger_entries x WHERE x.transaction_id=r.ledger_transaction_id)=2 AND EXISTS(SELECT 1 FROM public.ledger_entries x WHERE x.transaction_id=r.ledger_transaction_id AND x.account_id=r.external_account_id AND x.amount_cents=-r.amount_cents) AND EXISTS(SELECT 1 FROM public.ledger_entries x WHERE x.transaction_id=r.ledger_transaction_id AND x.account_id=a.id AND x.amount_cents=r.amount_cents) AND NOT EXISTS(SELECT 1 FROM public.ledger_transactions t WHERE t.reverses_transaction_id=r.ledger_transaction_id AND t.status='posted')) journal_valid
  FROM public.shipment_sale_receipts r JOIN public.shipments s ON s.id=r.shipment_id JOIN public.listing_versions v ON v.id=s.listing_version_id LEFT JOIN public.ledger_accounts a ON a.listing_id=v.listing_id AND a.kind='escrow' LEFT JOIN public.shipment_receipt_requests q ON q.posted_receipt_id=r.id AND q.status='confirmed' WHERE s.listing_version_id=l.approved_version_id ORDER BY r.id LIMIT 5001) q;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.id),'[]'::jsonb) INTO payments FROM (SELECT p.id,e.shipment_id,p.expense_id,p.external_account_id,p.created_by,p.amount_cents::text,p.ledger_transaction_id,
  (EXISTS(SELECT 1 FROM public.ledger_transactions t WHERE t.id=p.ledger_transaction_id AND t.status='posted' AND t.kind='shipment_expense_payment' AND t.reference=p.expense_id::text AND t.created_by=p.created_by AND t.reverses_transaction_id IS NULL) AND (SELECT count(*) FROM public.ledger_entries x WHERE x.transaction_id=p.ledger_transaction_id)=2 AND EXISTS(SELECT 1 FROM public.ledger_entries x WHERE x.transaction_id=p.ledger_transaction_id AND x.account_id=a.id AND x.amount_cents=-p.amount_cents) AND EXISTS(SELECT 1 FROM public.ledger_entries x WHERE x.transaction_id=p.ledger_transaction_id AND x.account_id=p.external_account_id AND x.amount_cents=p.amount_cents) AND NOT EXISTS(SELECT 1 FROM public.ledger_transactions t WHERE t.reverses_transaction_id=p.ledger_transaction_id AND t.status='posted')) journal_valid
  FROM public.expense_payments p JOIN public.shipment_expenses e ON e.id=p.expense_id JOIN public.shipments s ON s.id=e.shipment_id JOIN public.listing_versions v ON v.id=s.listing_version_id LEFT JOIN public.ledger_accounts a ON a.listing_id=v.listing_id AND a.kind='escrow' WHERE s.listing_version_id=l.approved_version_id ORDER BY p.id LIMIT 5001) q;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.shipment_id,q.change_id),'[]'::jsonb) INTO amendments FROM (SELECT a.change_id,p.shipment_id,a.step_id,a.kind,a.status,a.version,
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
  WHERE sh.listing_version_id=l.approved_version_id ORDER BY p.shipment_id,a.change_id LIMIT 5001) q;
 SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.shipment_id,q.id),'[]'::jsonb) INTO steps FROM (SELECT st.id,st.shipment_id,st.status,st.amendment_origin_id,st.effective_stage_id,
  st.effective_sequence_no,st.effective_owner_kind,st.effective_owner_user_id,
  st.effective_duration_days,st.effective_cost_cents::text
  FROM public.shipment_effective_steps st JOIN public.shipments sh ON sh.id=st.shipment_id
  WHERE sh.listing_version_id=l.approved_version_id ORDER BY st.shipment_id,st.id LIMIT 5001) q;
 SELECT to_jsonb(q) INTO pending FROM (SELECT EXISTS(SELECT 1 FROM public.funding_requests WHERE listing_id=p_listing AND status IN ('proposed','approved')) funding,
  EXISTS(SELECT 1 FROM public.listing_cancellations WHERE listing_id=p_listing AND status IN ('proposed','approved','executed')) cancellation,
  EXISTS(SELECT 1 FROM public.expense_overrun_requests WHERE listing_id=p_listing AND status IN ('proposed','approved')) overrun,
  EXISTS(SELECT 1 FROM public.sale_proceeds_utilizations u JOIN public.shipment_sale_receipts r ON r.id=u.receipt_id JOIN public.shipments s ON s.id=r.shipment_id WHERE s.listing_version_id=l.approved_version_id AND u.status IN ('proposed','approved')) proceeds,
  EXISTS(SELECT 1 FROM public.shipment_receipt_requests q JOIN public.shipment_sales z ON z.id=q.sale_id JOIN public.shipments s ON s.id=z.shipment_id WHERE s.listing_version_id=l.approved_version_id AND q.status IN ('pending','returned')) receipt_requests,
  EXISTS(SELECT 1 FROM public.shipment_sale_shortfalls q JOIN public.shipment_sales z ON z.id=q.sale_id JOIN public.shipments s ON s.id=z.shipment_id WHERE s.listing_version_id=l.approved_version_id AND q.status IN ('proposed','approved')) shortfall_policy_review,
  EXISTS(SELECT 1 FROM public.shipment_resolutions q JOIN public.shipments s ON s.id=q.shipment_id WHERE s.listing_version_id=l.approved_version_id AND q.status IN ('proposed','approved')) pending_resolution,
  EXISTS(SELECT 1 FROM public.sale_payment_exceptions e JOIN public.shipment_receipt_requests q ON q.id=e.request_id JOIN public.shipment_sales z ON z.id=e.sale_id JOIN public.shipments s ON s.id=z.shipment_id WHERE s.listing_version_id=l.approved_version_id AND q.status<>'rejected') payment_exception,
  EXISTS(SELECT 1 FROM public.sale_proceeds_utilizations u JOIN public.shipment_expenses e ON e.id=u.target_expense_id JOIN public.shipments sh ON sh.id=e.shipment_id WHERE sh.listing_version_id=l.approved_version_id AND u.status IN ('proposed','approved')) incoming_proceeds,
  EXISTS(SELECT 1 FROM public.shipment_incident_reports i JOIN public.shipments sh ON sh.id=i.shipment_id WHERE sh.listing_version_id=l.approved_version_id AND i.status IN ('reported','reviewed')) pending_incident,
  EXISTS(SELECT 1 FROM public.settlements WHERE listing_id=p_listing) existing_settlement) q;
 IF greatest(jsonb_array_length(shipments),jsonb_array_length(contributions),jsonb_array_length(receipts),jsonb_array_length(payments),jsonb_array_length(amendments),jsonb_array_length(steps))>5000 THEN RAISE EXCEPTION 'payout source exceeds capacity' USING ERRCODE='22023'; END IF;
 IF listing->>'status'<>'live' THEN blockers:=blockers||'listing_not_live'::text; END IF;
 IF listing->>'rule_status'<>'approved' OR listing->'rule_effective' IS DISTINCT FROM 'true'::jsonb THEN blockers:=blockers||'rule_not_approved'::text; END IF;
 IF listing->'shareholder_listing' IS DISTINCT FROM 'false'::jsonb THEN blockers:=blockers||'shareholder_policy_unresolved'::text; END IF;
 IF shipments='[]'::jsonb OR EXISTS(SELECT 1 FROM jsonb_array_elements(shipments) s WHERE s->'unresolved_sale' IS DISTINCT FROM 'false'::jsonb OR s->'unresolved_expense' IS DISTINCT FROM 'false'::jsonb OR s->>'derived_stage' IS DISTINCT FROM '5' OR s->'has_confirmed_sale' IS NOT DISTINCT FROM s->'has_executed_writeoff') THEN blockers:=blockers||'shipment_resolution_incomplete'::text; END IF;
 IF contributions='[]'::jsonb OR EXISTS(SELECT 1 FROM jsonb_array_elements(contributions) c WHERE c->'refunded' IS DISTINCT FROM 'false'::jsonb OR c->>'listing_version_id' IS DISTINCT FROM l.approved_version_id::text) THEN blockers:=blockers||'contribution_review_required'::text; END IF;
 IF EXISTS(SELECT 1 FROM jsonb_array_elements(amendments) a WHERE a->>'status' IN ('proposed','reviewed')) THEN blockers:=blockers||'pending_amendment_review'::text; END IF;
 -- Applied amendments must be evidenced, independently decided and numbered without a gap.
 IF EXISTS(SELECT 1 FROM jsonb_array_elements(amendments) a WHERE a->>'status'='applied' AND (
   coalesce((a->>'base_revision')::integer<0,true) OR (a->>'applied_revision')::integer IS DISTINCT FROM (a->>'base_revision')::integer+1
   OR a->'evidence_valid' IS DISTINCT FROM 'true'::jsonb OR a->>'latest_event_id' IS NULL OR a->>'reviewer_id' IS NULL OR a->>'reviewer_id'=a->>'requested_by'
   OR a->'event_version' IS DISTINCT FROM a->'version' OR a->'event_actor_id' IS DISTINCT FROM a->'last_actor_id' OR a->'event_action' IS DISTINCT FROM a->'last_action'
   OR CASE WHEN a->'changes_cost'='true'::jsonb THEN a->>'finance_id' IS NULL OR a->>'finance_id' IN (a->>'requested_by',a->>'reviewer_id') OR a->'last_actor_id' IS DISTINCT FROM a->'finance_id' OR a->>'last_action' IS DISTINCT FROM 'finance_approve'
      ELSE a->'changes_cost' IS DISTINCT FROM 'false'::jsonb OR a->'last_actor_id' IS DISTINCT FROM a->'reviewer_id' OR a->>'last_action' IS DISTINCT FROM 'approve' END))
  OR EXISTS(SELECT 1 FROM jsonb_array_elements(shipments) s WHERE (SELECT coalesce(array_agg((a->>'applied_revision')::integer ORDER BY (a->>'applied_revision')::integer),'{}') FROM jsonb_array_elements(amendments) a WHERE a->>'status'='applied' AND a->>'shipment_id'=s->>'id')
   IS DISTINCT FROM ARRAY(SELECT generate_series(1,(s->>'plan_revision')::integer))) THEN blockers:=blockers||'amendment_evidence_mismatch'::text; END IF;
 IF EXISTS(SELECT 1 FROM jsonb_array_elements(steps) st WHERE st->>'amendment_origin_id' IS NOT NULL AND NOT EXISTS(SELECT 1 FROM jsonb_array_elements(amendments) a WHERE a->>'status'='applied' AND a->>'change_id'=st->>'amendment_origin_id' AND a->>'shipment_id'=st->>'shipment_id'))
  OR EXISTS(SELECT 1 FROM jsonb_array_elements(shipments) s WHERE NOT EXISTS(SELECT 1 FROM jsonb_array_elements(steps) st WHERE st->>'shipment_id'=s->>'id')) THEN blockers:=blockers||'effective_plan_evidence_mismatch'::text; END IF;
 IF EXISTS(SELECT 1 FROM jsonb_array_elements(contributions||receipts||payments) m WHERE m->'journal_valid' IS DISTINCT FROM 'true'::jsonb)
  OR (SELECT count(*)<>count(DISTINCT m->>'ledger_transaction_id') FROM jsonb_array_elements(contributions||receipts||payments) m) THEN blockers:=blockers||'source_journal_mismatch'::text; END IF;
 IF EXISTS(SELECT 1 FROM jsonb_each(pending) p WHERE p.value IS DISTINCT FROM 'false'::jsonb) THEN blockers:=blockers||'outstanding_obligations'::text; END IF;
 SELECT coalesce(sum((m->>'amount_cents')::numeric),0) INTO expected FROM jsonb_array_elements(contributions||receipts) m;
 expected:=expected-(SELECT coalesce(sum((m->>'amount_cents')::numeric),0) FROM jsonb_array_elements(payments) m);
 IF listing->>'escrow_cents' IS DISTINCT FROM expected::text THEN blockers:=blockers||'escrow_mismatch'::text; END IF;
 snapshot:=jsonb_build_object('listing',listing,'shipments',shipments,'contributions',contributions,'receipts',receipts,'payments',payments,'amendments',amendments,'effectiveSteps',steps,'pending',pending);
 RETURN jsonb_build_object('snapshot',snapshot,'inputHash',encode(sha256(convert_to(snapshot::text,'UTF8')),'hex'),'expectedEscrowCents',expected::text,'blockers',to_jsonb(blockers),'executionEnabled',false,'eligibleForApproval',false,
  'limitations',jsonb_build_array('full_source_and_destination_policy_validation_pending','amendment_overlay_validation_pending','effective_rule_and_policy_validation_pending','settlement_persistence_pending'));
END $$;
REVOKE ALL ON FUNCTION public.payout_source(uuid) FROM PUBLIC;

-- What stands between this deal and a payout, as short codes. Empty means ready to propose.
CREATE FUNCTION public.payout_blockers(p_actor uuid,p_listing uuid,p_source jsonb) RETURNS text[]
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE recon jsonb; liability jsonb; blockers text[];
BEGIN
 recon:=public.sale_listing_reconciliation(p_actor,p_listing);
 liability:=public.settlement_expense_liability_snapshot(p_listing,(p_source#>>'{snapshot,listing,approved_version_id}')::uuid);
 SELECT array_agg(DISTINCT x ORDER BY x) INTO blockers FROM (
  SELECT jsonb_array_elements_text(p_source->'blockers') x
  UNION ALL SELECT jsonb_array_elements_text(recon->'blockers')
  UNION ALL SELECT 'unresolved_expense' WHERE liability->>'unpaidCostCents'<>'0' OR liability->>'pendingExpenseCount'<>'0'
  UNION ALL SELECT 'expense_evidence_invalid' WHERE liability->>'invalidEvidenceCount'<>'0'
  UNION ALL SELECT 'rule_not_payable' WHERE NOT EXISTS(SELECT 1 FROM public.financial_rule_versions r WHERE r.id=(p_source#>>'{snapshot,listing,financial_rule_version_id}')::uuid AND r.calculation_version='SHEHNAT-FBR-001-v1.1' AND r.parameters->>'policy'='SHEHNAT-FBR-001-v1.1')
 ) q;
 RETURN coalesce(blockers,ARRAY[]::text[]);
END $$;
REVOKE ALL ON FUNCTION public.payout_blockers(uuid,uuid,jsonb) FROM PUBLIC;

-- State of the newest proposal. 'stale' means the deal changed after it: propose again.
CREATE FUNCTION public.payout_state(p_diagnostic uuid,p_current_hash text) RETURNS text
LANGUAGE sql STABLE SET search_path=pg_catalog,public,pg_temp AS $$
 SELECT CASE WHEN EXISTS(SELECT 1 FROM public.settlement_v11_execution_receipts WHERE diagnostic_id=p_diagnostic) THEN 'paid'
  WHEN EXISTS(SELECT 1 FROM public.settlement_v11_candidate_reviews WHERE diagnostic_id=p_diagnostic AND disposition='return_for_correction')
   OR EXISTS(SELECT 1 FROM public.settlement_v11_financial_decisions WHERE diagnostic_id=p_diagnostic AND decision='return_for_correction') THEN 'returned'
  WHEN (SELECT source_hash FROM public.settlement_preparation_evidence WHERE diagnostic_id=p_diagnostic) IS DISTINCT FROM p_current_hash THEN 'stale'
  WHEN EXISTS(SELECT 1 FROM public.settlement_v11_financial_decisions WHERE diagnostic_id=p_diagnostic AND decision='approve_settlement') THEN 'approved'
  ELSE 'proposed' END
$$;
REVOKE ALL ON FUNCTION public.payout_state(uuid,text) FROM PUBLIC;

CREATE FUNCTION public.payout_read(p_actor uuid,p_listing uuid) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE src jsonb; blockers text[]; caps jsonb; d public.settlement_diagnostic_revisions%ROWTYPE; cand public.settlement_v11_allocation_candidates%ROWTYPE;
 dec public.settlement_v11_financial_decisions%ROWTYPE; rec public.settlement_v11_execution_receipts%ROWTYPE; rev public.settlement_v11_candidate_reviews%ROWTYPE;
 state text; calc jsonb; plan jsonb; proposal jsonb; approvals boolean; payments boolean; open_proposal boolean;
BEGIN
 IF NOT public.deal_staff(p_actor) THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 caps:=public.overrun_staff_capabilities(p_actor);
 src:=public.payout_source(p_listing);
 blockers:=CASE WHEN src#>>'{snapshot,listing,status}'='completed' THEN ARRAY[]::text[] ELSE public.payout_blockers(p_actor,p_listing,src) END;
 approvals:=public.v11_general_settlement_approval_enabled();
 payments:=approvals AND public.v11_general_settlement_execution_enabled() AND public.internal_funding_enabled();
 SELECT x.* INTO d FROM public.settlement_diagnostic_revisions x JOIN public.settlement_v11_allocation_candidates c ON c.diagnostic_id=x.id WHERE x.listing_id=p_listing ORDER BY x.revision DESC LIMIT 1;
 IF FOUND THEN
  SELECT * INTO STRICT cand FROM public.settlement_v11_allocation_candidates WHERE diagnostic_id=d.id;
  SELECT * INTO dec FROM public.settlement_v11_financial_decisions WHERE diagnostic_id=d.id;
  SELECT * INTO rec FROM public.settlement_v11_execution_receipts WHERE diagnostic_id=d.id;
  SELECT * INTO rev FROM public.settlement_v11_candidate_reviews WHERE diagnostic_id=d.id;
  state:=public.payout_state(d.id,src->>'inputHash');
  calc:=cand.candidate->'calculation';
  -- The approved plan is the record; before approval, the plan approval would fix.
  IF dec.decision='approve_settlement' THEN plan:=dec.plan;
  ELSIF state='proposed' THEN plan:=public.v11_general_settlement_distribution_plan(calc,(src#>>'{snapshot,listing,manager_party_id}')::uuid,(SELECT id FROM public.ledger_accounts WHERE listing_id=p_listing AND kind='escrow')); END IF;
  proposal:=jsonb_build_object('id',d.id,'revision',d.revision,'candidateHash',cand.candidate_hash,'state',state,
   'proposedAt',cand.created_at,'proposedByYou',cand.maker_id=p_actor,'proposedByName',(SELECT coalesce(staff_display_name,email) FROM public.users WHERE id=cand.maker_id),
   'decidedAt',coalesce(dec.decided_at,rev.reviewed_at),'decidedByName',(SELECT coalesce(staff_display_name,email) FROM public.users WHERE id=coalesce(dec.decided_by,rev.reviewer_id)),
   'decisionReason',coalesce(dec.reason,rev.reason),'paidAt',rec.executed_at,'paidByName',(SELECT coalesce(staff_display_name,email) FROM public.users WHERE id=rec.executed_by),'journalId',rec.journal_id,
   'payees',(SELECT jsonb_agg(jsonb_build_object('kind',p->>'kind','partyId',p->>'partyId','name',(SELECT display_name FROM public.parties WHERE id=(p->>'partyId')::uuid),
     'capitalCents',a->>'capital','resultCents',a->>'result','amountCents',p->>'amountCents') ORDER BY o)
    FROM jsonb_array_elements(plan->'distributions') WITH ORDINALITY e(p,o) LEFT JOIN jsonb_array_elements(calc->'allocations') a ON a->>'id'=p->>'contributionId'));
 END IF;
 open_proposal:=coalesce(state IN ('proposed','approved','paid'),false);
 IF NOT open_proposal THEN calc:=NULL; END IF;
 IF calc IS NULL AND cardinality(blockers)=0 AND src#>>'{snapshot,listing,status}'='live' THEN
  calc:=public.calculate_settlement_v11_reference(src#>'{snapshot,contributions}',
   (SELECT coalesce(sum((r->>'amount_cents')::numeric),0) FROM jsonb_array_elements(src#>'{snapshot,receipts}') r),
   (SELECT coalesce(sum((r->>'amount_cents')::numeric),0) FROM jsonb_array_elements(src#>'{snapshot,payments}') r),
   0,(src#>>'{snapshot,listing,escrow_cents}')::numeric,(src#>>'{snapshot,listing,pool_pct_millionths}')::numeric,NULL,NULL,NULL);
 END IF;
 RETURN jsonb_build_object('listingId',p_listing,'listingStatus',src#>>'{snapshot,listing,status}','blockers',to_jsonb(blockers),'proposal',proposal,
  'revision',(SELECT coalesce(max(revision),0) FROM public.settlement_diagnostic_revisions WHERE listing_id=p_listing),
  'calculation',CASE WHEN calc->>'state' IN ('calculated','zero_distribution_independent_approval_required') THEN jsonb_build_object('capitalCents',calc->>'capital','salesReceivedCents',src_r.received::text,'expensesPaidCents',src_r.paid::text,
   'grossCents',calc->>'gross','feeCents',calc->>'fee','netCents',calc->>'net','brokerShareCents',calc->>'manager','investorPoolCents',calc->>'pool','payoutCents',calc->>'distributable') END,
  'approvalEnabled',approvals,'paymentEnabled',payments,
  'canPropose',(caps->>'operations')::boolean AND NOT open_proposal AND cardinality(blockers)=0 AND src#>>'{snapshot,listing,status}'='live',
  'canDecide',coalesce((caps->>'finance')::boolean AND state='proposed' AND cand.maker_id<>p_actor,false),
  'canPay',coalesce((caps->>'finance')::boolean AND payments AND state='approved' AND cand.maker_id<>p_actor,false))
 FROM (SELECT (SELECT coalesce(sum((r->>'amount_cents')::numeric),0) FROM jsonb_array_elements(src#>'{snapshot,receipts}') r) received,
  (SELECT coalesce(sum((r->>'amount_cents')::numeric),0) FROM jsonb_array_elements(src#>'{snapshot,payments}') r) paid) src_r;
END $$;

-- Operations proposes. Needs REPEATABLE READ so that every part of the evidence is one moment.
CREATE FUNCTION public.payout_propose(p_actor uuid,p_listing uuid,p_revision integer) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE src jsonb; d jsonb; prior uuid; evidence_digest text; liability jsonb; candidate jsonb;
BEGIN
 IF (public.overrun_staff_capabilities(p_actor)->>'operations')::boolean IS DISTINCT FROM true THEN RAISE EXCEPTION 'forbidden' USING ERRCODE='42501'; END IF;
 PERFORM 1 FROM public.listings WHERE id=p_listing FOR UPDATE;
 src:=public.payout_source(p_listing);
 IF src#>>'{snapshot,listing,status}'<>'live' OR cardinality(public.payout_blockers(p_actor,p_listing,src))>0 THEN RAISE EXCEPTION 'payout_not_ready' USING ERRCODE='23514'; END IF;
 SELECT x.id INTO prior FROM public.settlement_diagnostic_revisions x JOIN public.settlement_v11_allocation_candidates c ON c.diagnostic_id=x.id WHERE x.listing_id=p_listing ORDER BY x.revision DESC LIMIT 1;
 IF prior IS NOT NULL AND public.payout_state(prior,src->>'inputHash') NOT IN ('returned','stale') THEN RAISE EXCEPTION 'payout_already_proposed' USING ERRCODE='40001'; END IF;
 d:=public.capture_settlement_diagnostic(p_actor,p_listing,p_revision);
 INSERT INTO public.settlement_preparation_evidence(diagnostic_id,diagnostic_hash,listing_id,listing_version_id,source_hash,evidence,evidence_hash)
 VALUES((d->>'id')::uuid,d->>'evidenceHash',p_listing,(src#>>'{snapshot,listing,approved_version_id}')::uuid,src->>'inputHash',src,encode(sha256(convert_to(src::text,'UTF8')),'hex')) RETURNING evidence_hash INTO evidence_digest;
 liability:=public.capture_settlement_expense_liability_evidence(p_actor,(d->>'id')::uuid,evidence_digest);
 candidate:=public.capture_settlement_v11_candidate(p_actor,(d->>'id')::uuid,evidence_digest,liability->>'liabilityHash');
 IF candidate#>>'{candidate,calculation,state}' NOT IN ('calculated','zero_distribution_independent_approval_required') THEN RAISE EXCEPTION 'payout_not_ready' USING ERRCODE='23514'; END IF;
 INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details)
 VALUES(p_actor,'user','payout.propose','listing',p_listing,jsonb_build_object('diagnosticId',d->>'id','candidateHash',candidate->>'candidateHash'));
 RETURN jsonb_build_object('id',d->>'id','revision',(d->>'revision')::integer,'candidateHash',candidate->>'candidateHash');
END $$;

-- The newest proposal of this deal, unchanged since it was made.
CREATE FUNCTION public.payout_current(p_listing uuid,p_proposal uuid) RETURNS void
LANGUAGE plpgsql SET search_path=pg_catalog,public,pg_temp AS $$
BEGIN
 IF NOT EXISTS(SELECT 1 FROM public.settlement_diagnostic_revisions d JOIN public.settlement_v11_allocation_candidates c ON c.diagnostic_id=d.id WHERE d.id=p_proposal AND d.listing_id=p_listing) THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 IF EXISTS(SELECT 1 FROM public.settlement_diagnostic_revisions n JOIN public.settlement_diagnostic_revisions d ON d.listing_id=n.listing_id WHERE d.id=p_proposal AND n.revision>d.revision)
  OR (SELECT source_hash FROM public.settlement_preparation_evidence WHERE diagnostic_id=p_proposal) IS DISTINCT FROM public.payout_source(p_listing)->>'inputHash' THEN RAISE EXCEPTION 'payout_changed' USING ERRCODE='40001'; END IF;
END $$;
REVOKE ALL ON FUNCTION public.payout_current(uuid,uuid) FROM PUBLIC;

-- A different person decides. Approval records the evidence examination, the calculation
-- check and the financial approval together; money moves in payout_pay. REPEATABLE READ.
CREATE FUNCTION public.payout_decide(p_actor uuid,p_listing uuid,p_proposal uuid,p_hash text,p_action text,p_reason text) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE maker uuid; note text:=btrim(coalesce(p_reason,''));
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 IF p_action IS NULL OR p_action NOT IN ('approve','return') OR length(note) NOT BETWEEN 1 AND 1000 THEN RAISE EXCEPTION 'invalid payout decision' USING ERRCODE='22023'; END IF;
 PERFORM 1 FROM public.listings WHERE id=p_listing FOR UPDATE;
 PERFORM public.payout_current(p_listing,p_proposal);
 SELECT maker_id INTO STRICT maker FROM public.settlement_v11_allocation_candidates WHERE diagnostic_id=p_proposal;
 IF maker=p_actor THEN RAISE EXCEPTION 'independent_approval_required' USING ERRCODE='42501'; END IF;
 IF p_action='return' THEN
  PERFORM public.review_settlement_v11_candidate(p_actor,p_proposal,p_hash,'return_for_correction',note);
  INSERT INTO public.audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES(p_actor,'user','payout.return','listing',p_listing,jsonb_build_object('diagnosticId',p_proposal,'candidateHash',p_hash));
  RETURN jsonb_build_object('id',p_proposal,'state','returned');
 END IF;
 INSERT INTO public.settlement_preparation_evidence_reviews(diagnostic_id,evidence_hash,reviewed_by,disposition,reason)
 SELECT diagnostic_id,evidence_hash,p_actor,'examined',note FROM public.settlement_preparation_evidence WHERE diagnostic_id=p_proposal ON CONFLICT(diagnostic_id) DO NOTHING;
 PERFORM public.review_settlement_v11_candidate(p_actor,p_proposal,p_hash,'calculation_checked',note);
 PERFORM public.decide_v11_general_settlement(p_actor,p_proposal,p_hash,'approve_settlement',note);
 RETURN jsonb_build_object('id',p_proposal,'state','approved');
END $$;

-- Move the money of an approved payout. READ COMMITTED; any finance person but the proposer.
CREATE FUNCTION public.payout_pay(p_actor uuid,p_listing uuid,p_proposal uuid) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,pg_temp AS $$
DECLARE dec public.settlement_v11_financial_decisions%ROWTYPE; paid jsonb;
BEGIN
 PERFORM public.treasury_require_permission(p_actor);
 SELECT * INTO dec FROM public.settlement_v11_financial_decisions WHERE diagnostic_id=p_proposal AND listing_id=p_listing AND decision='approve_settlement';
 IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE='P0002'; END IF;
 paid:=public.execute_v11_general_settlement(p_actor,p_proposal,dec.candidate_hash,dec.plan_hash);
 RETURN jsonb_build_object('id',p_proposal,'state','paid','journalId',paid->>'journalId','paidAt',paid->>'executedAt');
END $$;

-- This check fires at commit, after payout_pay has returned to the restricted runtime.
-- Its sibling journal checks (ledger_transactions) already run with definer rights.
ALTER FUNCTION public.check_v11_execution_commit() SECURITY DEFINER;

REVOKE ALL ON FUNCTION public.payout_read(uuid,uuid),public.payout_propose(uuid,uuid,integer),public.payout_decide(uuid,uuid,uuid,text,text,text),public.payout_pay(uuid,uuid,uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.payout_read(uuid,uuid),public.payout_propose(uuid,uuid,integer),public.payout_decide(uuid,uuid,uuid,text,text,text),public.payout_pay(uuid,uuid,uuid) TO shehnat_api_staff_review;
COMMIT;
