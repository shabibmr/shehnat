import {createHash} from 'node:crypto';
import type {Pool,PoolClient} from 'pg';
/** Internal operator-only diagnostics. Never authorizes a proposal or posting. */
export async function readSettlementSnapshot(pool:Pick<Pool,'connect'>,listingId:string){
 if(!/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/.test(listingId))throw Error('invalid listing');
 const c=await pool.connect();let broken=false;
 try{
  await c.query('BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY');
  const result=await readSettlementSnapshotInTransaction(c,listingId);
  await c.query('COMMIT');
  return result;
 }catch(e){try{await c.query('ROLLBACK')}catch{broken=true}throw e}finally{c.release(broken)}
}

/** Caller owns the repeatable-read transaction. Never use with a runtime connection. */
export async function readSettlementSnapshotInTransaction(c:Pick<PoolClient,'query'>,listingId:string){
 if(!/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/.test(listingId))throw Error('invalid listing');
  const {rows:[listing]}=await c.query(`SELECT l.id,l.status,l.version,l.approved_version_id,v.financial_rule_version_id,l.manager_party_id,encode(sha256(convert_to(v.terms_snapshot::text,'UTF8')),'hex') terms_hash,encode(sha256(convert_to(r.parameters::text,'UTF8')),'hex') rule_parameters_hash,r.status rule_status,r.calculation_version,r.effective_from,r.effective_to,(r.effective_from<=transaction_timestamp() AND (r.effective_to IS NULL OR r.effective_to>transaction_timestamp())) rule_effective,
  (v.investor_profit_pct*10000)::bigint::text pool_pct_millionths,
  (EXISTS(SELECT 1 FROM public.listing_parties p WHERE p.listing_version_id=v.id AND p.is_shareholder) OR EXISTS(SELECT 1 FROM public.listing_shareholder_approvals x WHERE x.listing_version_id=v.id)) shareholder_listing,
  (SELECT b.balance_cents::text FROM public.ledger_accounts a JOIN public.ledger_balances b ON b.account_id=a.id WHERE a.listing_id=l.id AND a.kind='escrow') escrow_cents
  FROM public.listings l JOIN public.listing_versions v ON v.id=l.approved_version_id JOIN public.financial_rule_versions r ON r.id=v.financial_rule_version_id WHERE l.id=$1`,[listingId]);
  if(!listing)throw Error('approved listing not found');
  const {rows:shipments}=await c.query(`SELECT s.id,p.derived_stage,public.shipment_plan_revision(s.id) plan_revision,
  coalesce((SELECT x.version FROM public.shipment_execution_runs x WHERE x.shipment_id=s.id),0) execution_version,
  EXISTS(SELECT 1 FROM public.shipment_sales z WHERE z.shipment_id=s.id AND z.status='confirmed') has_confirmed_sale,
  EXISTS(SELECT 1 FROM public.shipment_resolutions r WHERE r.shipment_id=s.id AND r.resolution_type='write_off' AND r.status='executed') has_executed_writeoff,
  EXISTS(SELECT 1 FROM public.shipment_sales z WHERE z.shipment_id=s.id AND (z.status IN ('draft','proposed','returned') OR (z.status='confirmed' AND z.amount_cents<>(SELECT coalesce(sum(x.amount_cents),0) FROM public.shipment_sale_receipts x WHERE x.sale_id=z.id)))) unresolved_sale,
  EXISTS(SELECT 1 FROM public.shipment_expenses e WHERE e.shipment_id=s.id AND (e.status IN ('planned','proposed','approved') OR (e.status='closed' AND e.actual_amount_cents IS DISTINCT FROM (SELECT coalesce(sum(p.amount_cents),0) FROM public.expense_payments p WHERE p.expense_id=e.id)))) unresolved_expense
  FROM public.shipments s JOIN public.shipment_progress p ON p.shipment_id=s.id WHERE s.listing_version_id=$1 ORDER BY s.id LIMIT 5001`,[listing.approved_version_id]);
  const {rows:contributions}=await c.query(`SELECT c.id,c.listing_version_id,c.source,c.party_id,c.source_account_id,c.funding_request_id,c.created_by,c.amount_cents::text,c.ledger_transaction_id,
  (EXISTS(SELECT 1 FROM public.ledger_transactions t WHERE t.id=c.ledger_transaction_id AND t.status='posted' AND t.kind='listing_'||c.source||'_funding' AND t.reference=CASE WHEN c.source='treasury' THEN c.funding_request_id::text ELSE c.listing_id::text END AND t.created_by=c.created_by AND t.reverses_transaction_id IS NULL) AND (SELECT count(*) FROM public.ledger_entries x WHERE x.transaction_id=c.ledger_transaction_id)=2 AND EXISTS(SELECT 1 FROM public.ledger_entries x WHERE x.transaction_id=c.ledger_transaction_id AND x.account_id=c.source_account_id AND x.amount_cents=-c.amount_cents) AND EXISTS(SELECT 1 FROM public.ledger_entries x WHERE x.transaction_id=c.ledger_transaction_id AND x.account_id=a.id AND x.amount_cents=c.amount_cents) AND NOT EXISTS(SELECT 1 FROM public.ledger_transactions t WHERE t.reverses_transaction_id=c.ledger_transaction_id AND t.status='posted')) journal_valid,
  EXISTS(SELECT 1 FROM public.contribution_refunds r WHERE r.contribution_id=c.id) refunded FROM public.contributions c LEFT JOIN public.ledger_accounts a ON a.listing_id=c.listing_id AND a.kind='escrow' WHERE c.listing_id=$1 ORDER BY c.id LIMIT 5001`,[listingId]);
  const {rows:receipts}=await c.query(`SELECT r.id,r.shipment_id,r.sale_id,q.id receipt_request_id,r.external_account_id,r.created_by,r.amount_cents::text,r.ledger_transaction_id,
  (EXISTS(SELECT 1 FROM public.ledger_transactions t WHERE t.id=r.ledger_transaction_id AND t.status='posted' AND t.kind='shipment_sale_receipt' AND t.reference=q.id::text AND t.created_by=r.created_by AND t.reverses_transaction_id IS NULL) AND (SELECT count(*) FROM public.ledger_entries x WHERE x.transaction_id=r.ledger_transaction_id)=2 AND EXISTS(SELECT 1 FROM public.ledger_entries x WHERE x.transaction_id=r.ledger_transaction_id AND x.account_id=r.external_account_id AND x.amount_cents=-r.amount_cents) AND EXISTS(SELECT 1 FROM public.ledger_entries x WHERE x.transaction_id=r.ledger_transaction_id AND x.account_id=a.id AND x.amount_cents=r.amount_cents) AND NOT EXISTS(SELECT 1 FROM public.ledger_transactions t WHERE t.reverses_transaction_id=r.ledger_transaction_id AND t.status='posted')) journal_valid
  FROM public.shipment_sale_receipts r JOIN public.shipments s ON s.id=r.shipment_id JOIN public.listing_versions v ON v.id=s.listing_version_id LEFT JOIN public.ledger_accounts a ON a.listing_id=v.listing_id AND a.kind='escrow' LEFT JOIN public.shipment_receipt_requests q ON q.posted_receipt_id=r.id AND q.status='confirmed' WHERE s.listing_version_id=$1 ORDER BY r.id LIMIT 5001`,[listing.approved_version_id]);
  const {rows:payments}=await c.query(`SELECT p.id,e.shipment_id,p.expense_id,p.external_account_id,p.created_by,p.amount_cents::text,p.ledger_transaction_id,
  (EXISTS(SELECT 1 FROM public.ledger_transactions t WHERE t.id=p.ledger_transaction_id AND t.status='posted' AND t.kind='shipment_expense_payment' AND t.reference=p.expense_id::text AND t.created_by=p.created_by AND t.reverses_transaction_id IS NULL) AND (SELECT count(*) FROM public.ledger_entries x WHERE x.transaction_id=p.ledger_transaction_id)=2 AND EXISTS(SELECT 1 FROM public.ledger_entries x WHERE x.transaction_id=p.ledger_transaction_id AND x.account_id=a.id AND x.amount_cents=-p.amount_cents) AND EXISTS(SELECT 1 FROM public.ledger_entries x WHERE x.transaction_id=p.ledger_transaction_id AND x.account_id=p.external_account_id AND x.amount_cents=p.amount_cents) AND NOT EXISTS(SELECT 1 FROM public.ledger_transactions t WHERE t.reverses_transaction_id=p.ledger_transaction_id AND t.status='posted')) journal_valid
  FROM public.expense_payments p JOIN public.shipment_expenses e ON e.id=p.expense_id JOIN public.shipments s ON s.id=e.shipment_id JOIN public.listing_versions v ON v.id=s.listing_version_id LEFT JOIN public.ledger_accounts a ON a.listing_id=v.listing_id AND a.kind='escrow' WHERE s.listing_version_id=$1 ORDER BY p.id LIMIT 5001`,[listing.approved_version_id]);
  // Bind exact operational revision identities and immutable before/after evidence in the
  // same MVCC snapshot. The effective view is reused rather than recalculating plan rules.
  const {rows:amendments}=await c.query(`SELECT a.change_id,p.shipment_id,a.step_id,a.kind,a.status,a.version,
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
  WHERE sh.listing_version_id=$1 ORDER BY p.shipment_id,a.change_id LIMIT 5001`,[listing.approved_version_id]);
  const {rows:effectiveSteps}=await c.query(`SELECT st.id,st.shipment_id,st.status,st.amendment_origin_id,st.effective_stage_id,
  st.effective_sequence_no,st.effective_owner_kind,st.effective_owner_user_id,
  st.effective_duration_days,st.effective_cost_cents::text
  FROM public.shipment_effective_steps st JOIN public.shipments sh ON sh.id=st.shipment_id
  WHERE sh.listing_version_id=$1 ORDER BY st.shipment_id,st.id LIMIT 5001`,[listing.approved_version_id]);
  const {rows:[pending]}=await c.query(`SELECT EXISTS(SELECT 1 FROM public.funding_requests WHERE listing_id=$1 AND status IN ('proposed','approved')) funding,
  EXISTS(SELECT 1 FROM public.listing_cancellations WHERE listing_id=$1 AND status IN ('proposed','approved','executed')) cancellation,
  EXISTS(SELECT 1 FROM public.expense_overrun_requests WHERE listing_id=$1 AND status IN ('proposed','approved')) overrun,
  EXISTS(SELECT 1 FROM public.sale_proceeds_utilizations u JOIN public.shipment_sale_receipts r ON r.id=u.receipt_id JOIN public.shipments s ON s.id=r.shipment_id WHERE s.listing_version_id=$2 AND u.status IN ('proposed','approved')) proceeds,
  EXISTS(SELECT 1 FROM public.shipment_receipt_requests q JOIN public.shipment_sales z ON z.id=q.sale_id JOIN public.shipments s ON s.id=z.shipment_id WHERE s.listing_version_id=$2 AND q.status IN ('pending','returned')) receipt_requests,
  EXISTS(SELECT 1 FROM public.shipment_sale_shortfalls q JOIN public.shipment_sales z ON z.id=q.sale_id JOIN public.shipments s ON s.id=z.shipment_id WHERE s.listing_version_id=$2 AND q.status IN ('proposed','approved')) shortfall_policy_review,
  EXISTS(SELECT 1 FROM public.shipment_resolutions q JOIN public.shipments s ON s.id=q.shipment_id WHERE s.listing_version_id=$2 AND q.status IN ('proposed','approved')) pending_resolution,
  EXISTS(SELECT 1 FROM public.sale_payment_exceptions e JOIN public.shipment_receipt_requests q ON q.id=e.request_id JOIN public.shipment_sales z ON z.id=e.sale_id JOIN public.shipments s ON s.id=z.shipment_id WHERE s.listing_version_id=$2 AND q.status<>'rejected') payment_exception,
  EXISTS(SELECT 1 FROM public.sale_proceeds_utilizations u JOIN public.shipment_expenses e ON e.id=u.target_expense_id JOIN public.shipments sh ON sh.id=e.shipment_id WHERE sh.listing_version_id=$2 AND u.status IN ('proposed','approved')) incoming_proceeds,
  EXISTS(SELECT 1 FROM public.shipment_incident_reports i JOIN public.shipments sh ON sh.id=i.shipment_id WHERE sh.listing_version_id=$2 AND i.status IN ('reported','reviewed')) pending_incident,
  EXISTS(SELECT 1 FROM public.settlements WHERE listing_id=$1) existing_settlement`,[listingId,listing.approved_version_id]);
  if([shipments,contributions,receipts,payments,amendments,effectiveSteps].some(rows=>rows.length>5000))throw Error('snapshot exceeds bounded diagnostic capacity');
  const blockers:string[]=[];
  if(listing.status!=='live')blockers.push('listing_not_live');
  if(listing.rule_status!=='approved'||listing.rule_effective!==true)blockers.push('rule_not_approved');
  if(listing.shareholder_listing)blockers.push('shareholder_policy_unresolved');
  if(!shipments.length||shipments.some(s=>s.unresolved_sale!==false||s.unresolved_expense!==false||s.derived_stage!==5||!((s.has_confirmed_sale===true&&s.has_executed_writeoff===false)||(s.has_confirmed_sale===false&&s.has_executed_writeoff===true))))blockers.push('shipment_resolution_incomplete');
  if(!contributions.length||contributions.some(r=>r.refunded!==false||r.listing_version_id!==listing.approved_version_id))blockers.push('contribution_review_required');
  if(amendments.some(a=>a.status==='proposed'||a.status==='reviewed'))blockers.push('pending_amendment_review');
  // Only applied amendments affect the effective plan. Preserve historical non-applied
  // records in the fingerprint, but never interpret them as approved plan revisions.
  const applied=amendments.filter(a=>a.status==='applied');
  const shipmentIds=new Set(shipments.map(sh=>sh.id));
  const invalidApplied=applied.some(a=>!shipmentIds.has(a.shipment_id)||!Number.isSafeInteger(a.base_revision)||a.base_revision<0||
    !Number.isSafeInteger(a.applied_revision)||a.applied_revision!==a.base_revision+1||
    a.evidence_valid!==true||!a.latest_event_id||!a.reviewer_id||a.reviewer_id===a.requested_by||
    a.event_version!==a.version||a.event_actor_id!==a.last_actor_id||a.event_action!==a.last_action||
    (a.changes_cost===true?(!a.finance_id||a.finance_id===a.requested_by||a.finance_id===a.reviewer_id||a.last_actor_id!==a.finance_id||a.last_action!=='finance_approve'):
     (a.changes_cost!==false||a.last_actor_id!==a.reviewer_id||a.last_action!=='approve')));
  const revisionMismatch=shipments.some(sh=>{
    const revisions=applied.filter(a=>a.shipment_id===sh.id).map(a=>a.applied_revision).sort((a,b)=>a-b);
    return !Number.isSafeInteger(sh.plan_revision)||sh.plan_revision!==revisions.length||revisions.some((rev,index)=>rev!==index+1);
  });
  if(invalidApplied||revisionMismatch||new Set(amendments.map(a=>a.change_id)).size!==amendments.length)blockers.push('amendment_evidence_mismatch');
  if(new Set(effectiveSteps.map(st=>st.id)).size!==effectiveSteps.length||effectiveSteps.some(st=>!shipmentIds.has(st.shipment_id)||
    (st.amendment_origin_id!==null&&!applied.some(a=>a.change_id===st.amendment_origin_id&&a.shipment_id===st.shipment_id)))||
    shipments.some(sh=>!effectiveSteps.some(st=>st.shipment_id===sh.id)))blockers.push('effective_plan_evidence_mismatch');
  const movements=[...contributions,...receipts,...payments];
  if(movements.some(r=>r.journal_valid!==true)||new Set(movements.map(r=>r.ledger_transaction_id)).size!==movements.length)blockers.push('source_journal_mismatch');
  if(!pending||["funding","cancellation","overrun","proceeds","receipt_requests","shortfall_policy_review","pending_resolution","payment_exception","incoming_proceeds","pending_incident","existing_settlement"].some(key=>pending[key]!==false))blockers.push('outstanding_obligations');
  const total=(rows:{amount_cents:string}[])=>rows.reduce((n,r)=>n+BigInt(r.amount_cents),0n);
  const expected=total(contributions)+total(receipts)-total(payments);
  if(listing.escrow_cents!==expected.toString())blockers.push('escrow_mismatch');
  const snapshot={listing,shipments,contributions,receipts,payments,amendments,effectiveSteps,pending};
  return {snapshot,inputHash:createHash('sha256').update(JSON.stringify(snapshot)).digest('hex'),expectedEscrowCents:expected.toString(),blockers,executionEnabled:false,eligibleForApproval:false,limitations:['full_source_and_destination_policy_validation_pending','amendment_overlay_validation_pending','effective_rule_and_policy_validation_pending','settlement_persistence_pending']};
}

/** Re-read the operator snapshot before relying on a previous diagnostic. This comparison
 * is not a durable source freeze, financial approval, or a writer-locking protocol. */
export async function revalidateSettlementSnapshot(pool:Pick<Pool,'connect'>,listingId:string,expectedInputHash:string){
 if(typeof expectedInputHash!=='string'||!/^[0-9a-f]{64}$/.test(expectedInputHash))throw Error('invalid snapshot hash');
 const result=await readSettlementSnapshot(pool,listingId);
 if(result.inputHash!==expectedInputHash)throw Error('settlement source snapshot changed');
 return {...result,sourceFrozen:false as const,reviewMatched:true as const};
}
