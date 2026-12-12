import {createHash} from 'node:crypto';
import type {Pool} from 'pg';
/** Internal operator-only diagnostics. Never authorizes a proposal or posting. */
export async function readSettlementSnapshot(pool:Pick<Pool,'connect'>,listingId:string){
 if(!/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/.test(listingId))throw Error('invalid listing');
 const c=await pool.connect();let broken=false;
 try{
  await c.query('BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY');
  const {rows:[listing]}=await c.query(`SELECT l.id,l.status,l.version,l.approved_version_id,v.financial_rule_version_id,r.status rule_status,r.calculation_version,r.effective_from,r.effective_to,(r.effective_from<=transaction_timestamp() AND (r.effective_to IS NULL OR r.effective_to>transaction_timestamp())) rule_effective,
  (v.investor_profit_pct*10000)::bigint::text pool_pct_millionths,
  (EXISTS(SELECT 1 FROM public.listing_parties p WHERE p.listing_version_id=v.id AND p.is_shareholder) OR EXISTS(SELECT 1 FROM public.listing_shareholder_approvals x WHERE x.listing_version_id=v.id)) shareholder_listing,
  (SELECT b.balance_cents::text FROM public.ledger_accounts a JOIN public.ledger_balances b ON b.account_id=a.id WHERE a.listing_id=l.id AND a.kind='escrow') escrow_cents
  FROM public.listings l JOIN public.listing_versions v ON v.id=l.approved_version_id JOIN public.financial_rule_versions r ON r.id=v.financial_rule_version_id WHERE l.id=$1`,[listingId]);
  if(!listing)throw Error('approved listing not found');
  const {rows:shipments}=await c.query(`SELECT s.id,p.derived_stage,
  EXISTS(SELECT 1 FROM public.shipment_sales z WHERE z.shipment_id=s.id AND z.status='confirmed') has_confirmed_sale,
  EXISTS(SELECT 1 FROM public.shipment_resolutions r WHERE r.shipment_id=s.id AND r.resolution_type='write_off' AND r.status='executed') has_executed_writeoff,
  EXISTS(SELECT 1 FROM public.shipment_sales z WHERE z.shipment_id=s.id AND (z.status IN ('draft','proposed','returned') OR (z.status='confirmed' AND z.amount_cents<>(SELECT coalesce(sum(x.amount_cents),0) FROM public.shipment_sale_receipts x WHERE x.sale_id=z.id)))) unresolved_sale,
  EXISTS(SELECT 1 FROM public.shipment_expenses e WHERE e.shipment_id=s.id AND (e.status IN ('planned','proposed','approved') OR (e.status='closed' AND e.actual_amount_cents IS DISTINCT FROM (SELECT coalesce(sum(p.amount_cents),0) FROM public.expense_payments p WHERE p.expense_id=e.id)))) unresolved_expense
  FROM public.shipments s JOIN public.shipment_progress p ON p.shipment_id=s.id WHERE s.listing_version_id=$1 ORDER BY s.id LIMIT 5001`,[listing.approved_version_id]);
  const {rows:contributions}=await c.query(`SELECT c.id,c.listing_version_id,c.source,c.amount_cents::text,c.ledger_transaction_id,
  (EXISTS(SELECT 1 FROM public.ledger_transactions t WHERE t.id=c.ledger_transaction_id AND t.status='posted' AND t.kind='listing_'||c.source||'_funding' AND t.reference=CASE WHEN c.source='treasury' THEN c.funding_request_id::text ELSE c.listing_id::text END AND t.created_by=c.created_by AND t.reverses_transaction_id IS NULL) AND (SELECT count(*) FROM public.ledger_entries x WHERE x.transaction_id=c.ledger_transaction_id)=2 AND EXISTS(SELECT 1 FROM public.ledger_entries x WHERE x.transaction_id=c.ledger_transaction_id AND x.account_id=c.source_account_id AND x.amount_cents=-c.amount_cents) AND EXISTS(SELECT 1 FROM public.ledger_entries x WHERE x.transaction_id=c.ledger_transaction_id AND x.account_id=a.id AND x.amount_cents=c.amount_cents) AND NOT EXISTS(SELECT 1 FROM public.ledger_transactions t WHERE t.reverses_transaction_id=c.ledger_transaction_id AND t.status='posted')) journal_valid,
  EXISTS(SELECT 1 FROM public.contribution_refunds r WHERE r.contribution_id=c.id) refunded FROM public.contributions c LEFT JOIN public.ledger_accounts a ON a.listing_id=c.listing_id AND a.kind='escrow' WHERE c.listing_id=$1 ORDER BY c.id LIMIT 5001`,[listingId]);
  const {rows:receipts}=await c.query(`SELECT r.id,r.shipment_id,r.amount_cents::text,r.ledger_transaction_id,
  (EXISTS(SELECT 1 FROM public.ledger_transactions t WHERE t.id=r.ledger_transaction_id AND t.status='posted' AND t.kind='shipment_sale_receipt' AND t.reference=q.id::text AND t.created_by=r.created_by AND t.reverses_transaction_id IS NULL) AND (SELECT count(*) FROM public.ledger_entries x WHERE x.transaction_id=r.ledger_transaction_id)=2 AND EXISTS(SELECT 1 FROM public.ledger_entries x WHERE x.transaction_id=r.ledger_transaction_id AND x.account_id=r.external_account_id AND x.amount_cents=-r.amount_cents) AND EXISTS(SELECT 1 FROM public.ledger_entries x WHERE x.transaction_id=r.ledger_transaction_id AND x.account_id=a.id AND x.amount_cents=r.amount_cents) AND NOT EXISTS(SELECT 1 FROM public.ledger_transactions t WHERE t.reverses_transaction_id=r.ledger_transaction_id AND t.status='posted')) journal_valid
  FROM public.shipment_sale_receipts r JOIN public.shipments s ON s.id=r.shipment_id JOIN public.listing_versions v ON v.id=s.listing_version_id LEFT JOIN public.ledger_accounts a ON a.listing_id=v.listing_id AND a.kind='escrow' LEFT JOIN public.shipment_receipt_requests q ON q.posted_receipt_id=r.id AND q.status='confirmed' WHERE s.listing_version_id=$1 ORDER BY r.id LIMIT 5001`,[listing.approved_version_id]);
  const {rows:payments}=await c.query(`SELECT p.id,e.shipment_id,p.amount_cents::text,p.ledger_transaction_id,
  (EXISTS(SELECT 1 FROM public.ledger_transactions t WHERE t.id=p.ledger_transaction_id AND t.status='posted' AND t.kind='shipment_expense_payment' AND t.reference=p.expense_id::text AND t.created_by=p.created_by AND t.reverses_transaction_id IS NULL) AND (SELECT count(*) FROM public.ledger_entries x WHERE x.transaction_id=p.ledger_transaction_id)=2 AND EXISTS(SELECT 1 FROM public.ledger_entries x WHERE x.transaction_id=p.ledger_transaction_id AND x.account_id=a.id AND x.amount_cents=-p.amount_cents) AND EXISTS(SELECT 1 FROM public.ledger_entries x WHERE x.transaction_id=p.ledger_transaction_id AND x.account_id=p.external_account_id AND x.amount_cents=p.amount_cents) AND NOT EXISTS(SELECT 1 FROM public.ledger_transactions t WHERE t.reverses_transaction_id=p.ledger_transaction_id AND t.status='posted')) journal_valid
  FROM public.expense_payments p JOIN public.shipment_expenses e ON e.id=p.expense_id JOIN public.shipments s ON s.id=e.shipment_id JOIN public.listing_versions v ON v.id=s.listing_version_id LEFT JOIN public.ledger_accounts a ON a.listing_id=v.listing_id AND a.kind='escrow' WHERE s.listing_version_id=$1 ORDER BY p.id LIMIT 5001`,[listing.approved_version_id]);
  const {rows:[pending]}=await c.query(`SELECT EXISTS(SELECT 1 FROM public.funding_requests WHERE listing_id=$1 AND status IN ('proposed','approved')) funding,
  EXISTS(SELECT 1 FROM public.listing_cancellations WHERE listing_id=$1 AND status IN ('proposed','approved','executed')) cancellation,
  EXISTS(SELECT 1 FROM public.expense_overrun_requests WHERE listing_id=$1 AND status IN ('proposed','approved')) overrun,
  EXISTS(SELECT 1 FROM public.sale_proceeds_utilizations u JOIN public.shipment_sale_receipts r ON r.id=u.receipt_id JOIN public.shipments s ON s.id=r.shipment_id WHERE s.listing_version_id=$2 AND u.status IN ('proposed','approved')) proceeds,
  EXISTS(SELECT 1 FROM public.shipment_receipt_requests q JOIN public.shipment_sales z ON z.id=q.sale_id JOIN public.shipments s ON s.id=z.shipment_id WHERE s.listing_version_id=$2 AND q.status IN ('pending','returned')) receipt_requests,
  EXISTS(SELECT 1 FROM public.shipment_sale_shortfalls q JOIN public.shipment_sales z ON z.id=q.sale_id JOIN public.shipments s ON s.id=z.shipment_id WHERE s.listing_version_id=$2 AND q.status IN ('proposed','approved')) shortfall_policy_review,
  EXISTS(SELECT 1 FROM public.shipment_resolutions q JOIN public.shipments s ON s.id=q.shipment_id WHERE s.listing_version_id=$2 AND q.status IN ('proposed','approved')) pending_resolution,
  EXISTS(SELECT 1 FROM public.sale_payment_exceptions e JOIN public.shipment_receipt_requests q ON q.id=e.request_id JOIN public.shipment_sales z ON z.id=e.sale_id JOIN public.shipments s ON s.id=z.shipment_id WHERE s.listing_version_id=$2 AND q.status<>'rejected') payment_exception,
  EXISTS(SELECT 1 FROM public.settlements WHERE listing_id=$1) existing_settlement`,[listingId,listing.approved_version_id]);
  if([shipments,contributions,receipts,payments].some(rows=>rows.length>5000))throw Error('snapshot exceeds bounded diagnostic capacity');
  const blockers:string[]=[];
  if(listing.status!=='live')blockers.push('listing_not_live');
  if(listing.rule_status!=='approved'||listing.rule_effective!==true)blockers.push('rule_not_approved');
  if(listing.shareholder_listing)blockers.push('shareholder_policy_unresolved');
  if(!shipments.length||shipments.some(s=>s.unresolved_sale!==false||s.unresolved_expense!==false||s.derived_stage!==5||!((s.has_confirmed_sale===true&&s.has_executed_writeoff===false)||(s.has_confirmed_sale===false&&s.has_executed_writeoff===true))))blockers.push('shipment_resolution_incomplete');
  if(!contributions.length||contributions.some(r=>r.refunded!==false||r.listing_version_id!==listing.approved_version_id))blockers.push('contribution_review_required');
  const movements=[...contributions,...receipts,...payments];
  if(movements.some(r=>r.journal_valid!==true)||new Set(movements.map(r=>r.ledger_transaction_id)).size!==movements.length)blockers.push('source_journal_mismatch');
  if(!pending||["funding","cancellation","overrun","proceeds","receipt_requests","shortfall_policy_review","pending_resolution","payment_exception","existing_settlement"].some(key=>pending[key]!==false))blockers.push('outstanding_obligations');
  const total=(rows:{amount_cents:string}[])=>rows.reduce((n,r)=>n+BigInt(r.amount_cents),0n);
  const expected=total(contributions)+total(receipts)-total(payments);
  if(listing.escrow_cents!==expected.toString())blockers.push('escrow_mismatch');
  const snapshot={listing,shipments,contributions,receipts,payments,pending};
  await c.query('COMMIT');
  return {snapshot,inputHash:createHash('sha256').update(JSON.stringify(snapshot)).digest('hex'),expectedEscrowCents:expected.toString(),blockers,executionEnabled:false,eligibleForApproval:false,limitations:['full_source_and_destination_policy_validation_pending','amendment_overlay_validation_pending','effective_rule_and_policy_validation_pending','settlement_persistence_pending']};
 }catch(e){try{await c.query('ROLLBACK')}catch{broken=true}throw e}finally{c.release(broken)}
}
