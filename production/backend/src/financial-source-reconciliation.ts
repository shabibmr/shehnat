import type {Pool,PoolClient} from 'pg';
/** Internal operator diagnostics, no API exposure. All money uses database exact numeric. */
export async function reconcileFinancialSourcesOnClient(c:Pick<PoolClient,'query'>,limit:number,after?:{domain:string;entity_id:string;reason:string}){
 if(!Number.isInteger(limit)||limit<1||limit>200)throw Error('invalid limit');

  const {rows}=await c.query<{domain:string;entity_id:string;reason:string}>(`WITH movements AS (
 SELECT 'contribution' domain,c.id entity_id,c.ledger_transaction_id journal,c.source_account_id debit,a.id credit,c.amount_cents amount FROM public.contributions c LEFT JOIN public.ledger_accounts a ON a.listing_id=c.listing_id AND a.kind='escrow'
 UNION ALL SELECT 'refund',r.id,r.ledger_transaction_id,a.id,c.source_account_id,r.amount_cents FROM public.contribution_refunds r JOIN public.contributions c ON c.id=r.contribution_id LEFT JOIN public.ledger_accounts a ON a.listing_id=r.listing_id AND a.kind='escrow'
 UNION ALL SELECT 'receipt',r.id,r.ledger_transaction_id,r.external_account_id,a.id,r.amount_cents FROM public.shipment_sale_receipts r JOIN public.shipments s ON s.id=r.shipment_id JOIN public.listing_versions v ON v.id=s.listing_version_id LEFT JOIN public.ledger_accounts a ON a.listing_id=v.listing_id AND a.kind='escrow'
 UNION ALL SELECT 'expense',p.id,p.ledger_transaction_id,a.id,p.external_account_id,p.amount_cents FROM public.expense_payments p JOIN public.shipment_expenses e ON e.id=p.expense_id JOIN public.shipments s ON s.id=e.shipment_id JOIN public.listing_versions v ON v.id=s.listing_version_id LEFT JOIN public.ledger_accounts a ON a.listing_id=v.listing_id AND a.kind='escrow'
 UNION ALL SELECT 'hold',h.id,h.hold_transaction_id,h.wallet_account_id,h.hold_account_id,h.amount_cents FROM public.fund_holds h
 UNION ALL SELECT 'hold_release',h.id,h.resolution_transaction_id,h.hold_account_id,h.wallet_account_id,h.amount_cents FROM public.fund_holds h WHERE h.status='released'
 ), errors AS (
 SELECT m.domain,m.entity_id,'source_journal_mismatch' reason FROM movements m LEFT JOIN public.ledger_transactions t ON t.id=m.journal
 WHERE t.status IS DISTINCT FROM 'posted' OR m.debit IS NULL OR m.credit IS NULL OR m.debit=m.credit
 OR (SELECT count(*) FROM public.ledger_entries e WHERE e.transaction_id=m.journal)<>2
 OR NOT EXISTS(SELECT 1 FROM public.ledger_entries e WHERE e.transaction_id=m.journal AND e.account_id=m.debit AND e.amount_cents=-m.amount)
 OR NOT EXISTS(SELECT 1 FROM public.ledger_entries e WHERE e.transaction_id=m.journal AND e.account_id=m.credit AND e.amount_cents=m.amount)
 UNION ALL SELECT m.domain,m.entity_id,'journal_reused' FROM movements m JOIN (SELECT journal FROM movements GROUP BY journal HAVING count(*)>1) d ON d.journal=m.journal
 UNION ALL SELECT 'hold_balance',a.id,'held_amount_mismatch' FROM public.ledger_accounts a JOIN public.ledger_balances b ON b.account_id=a.id WHERE a.kind IN ('withdrawal_hold','compliance_hold') AND b.balance_cents<>(SELECT coalesce(sum(h.amount_cents),0) FROM public.fund_holds h WHERE h.hold_account_id=a.id AND h.status='held')
 UNION ALL SELECT 'proceeds',r.id,'receipt_overallocated' FROM public.shipment_sale_receipts r WHERE r.amount_cents<(SELECT coalesce(sum(u.amount_cents),0) FROM public.sale_proceeds_utilizations u WHERE u.receipt_id=r.id AND u.status IN ('approved','consumed'))
 UNION ALL SELECT 'proceeds',u.id,'consumed_payment_mismatch' FROM public.sale_proceeds_utilizations u LEFT JOIN public.expense_payments p ON p.id=u.expense_payment_id WHERE u.status='consumed' AND (p.id IS NULL OR p.expense_id<>u.target_expense_id OR p.amount_cents<u.amount_cents)
 UNION ALL SELECT 'overrun',o.id,'executed_contribution_mismatch' FROM public.expense_overrun_requests o WHERE o.status='executed' AND ((o.shortfall_cents>0 AND NOT EXISTS(SELECT 1 FROM public.funding_requests f JOIN public.contributions c ON c.funding_request_id=f.id WHERE f.overrun_request_id=o.id AND f.status='executed' AND c.source='treasury' AND c.listing_id=o.listing_id AND c.amount_cents=o.shortfall_cents)) OR (o.shortfall_cents=0 AND EXISTS(SELECT 1 FROM public.funding_requests f JOIN public.contributions c ON c.funding_request_id=f.id WHERE f.overrun_request_id=o.id)))
 ) SELECT DISTINCT domain COLLATE "C" domain,entity_id,reason COLLATE "C" reason FROM errors ${after?'WHERE (domain COLLATE "C",entity_id,reason COLLATE "C")>($2::text COLLATE "C",$3::uuid,$4::text COLLATE "C")':''} ORDER BY domain,entity_id,reason LIMIT $1`,after?[limit+1,after.domain,after.entity_id,after.reason]:[limit+1]);
  return {exceptions:rows.slice(0,limit),truncated:rows.length>limit,coverage:'partial' as const,limitations:['consumed_withdrawals_and_external_payouts','approved_reservation_cross_expense_totals','journal_kind_and_reference_validation','settlement_distribution_reconciliation']};
}
export async function reconcileFinancialSources(pool:Pick<Pool,'connect'>,limit=100){
 if(!Number.isInteger(limit)||limit<1||limit>200)throw Error('invalid limit');
 const c=await pool.connect();let broken=false;
 try{await c.query('BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY');const result=await reconcileFinancialSourcesOnClient(c,limit);await c.query('COMMIT');return result}catch(e){try{await c.query('ROLLBACK')}catch{broken=true}throw e}finally{c.release(broken)}
}
