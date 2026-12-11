import type {Pool,PoolClient} from 'pg';
/** Read-only operator diagnostics; deliberately not exposed to runtime API. */
export async function reconcileFinancialLifecycleOnClient(c:Pick<PoolClient,'query'>,limit:number,after?:{domain:string;entity_id:string;reason:string}){
 if(!Number.isInteger(limit)||limit<1||limit>200)throw Error('invalid limit');

  const {rows}=await c.query<{domain:string;entity_id:string;reason:string}>(`WITH errors AS (
 SELECT 'treasury' domain,f.id entity_id,'request_contribution_mismatch' reason FROM public.funding_requests f LEFT JOIN public.contributions x ON x.funding_request_id=f.id LEFT JOIN public.ledger_accounts a ON a.id=x.source_account_id
 WHERE (f.status='executed' AND (x.id IS NULL OR x.source<>'treasury' OR x.amount_cents<>f.amount_cents OR x.listing_id<>f.listing_id OR x.listing_version_id<>f.listing_version_id OR a.kind IS DISTINCT FROM 'treasury')) OR (f.status<>'executed' AND x.id IS NOT NULL)
 UNION ALL SELECT 'withdrawal',w.id,'hold_lifecycle_mismatch' FROM public.withdrawals w LEFT JOIN public.fund_holds h ON h.id=w.fund_hold_id WHERE h.id IS NULL OR h.party_id<>w.party_id OR h.amount_cents<>w.amount_cents OR h.hold_type<>'withdrawal' OR (w.status IN ('pending','review','approved') AND h.status<>'held') OR (w.status IN ('rejected','cancelled') AND h.status<>'released') OR (w.status='paid' AND h.status<>'consumed')
 UNION ALL SELECT 'withdrawal',w.id,'independent_approval_missing' FROM public.withdrawals w WHERE w.status IN ('approved','processing','paid') AND (w.finance_approved_by IS NULL OR (w.amount_cents>=1000000 AND (w.owner_approved_by IS NULL OR w.owner_approved_by=w.finance_approved_by)))
 UNION ALL SELECT 'withdrawal',h.id,'orphan_withdrawal_hold' FROM public.fund_holds h WHERE h.hold_type='withdrawal' AND NOT EXISTS(SELECT 1 FROM public.withdrawals w WHERE w.fund_hold_id=h.id)
 UNION ALL SELECT 'hold',h.id,'consumed_journal_mismatch' FROM public.fund_holds h LEFT JOIN public.ledger_transactions t ON t.id=h.resolution_transaction_id WHERE h.status='consumed' AND (h.hold_type<>'withdrawal' OR t.status IS DISTINCT FROM 'posted' OR (SELECT count(*) FROM public.ledger_entries e WHERE e.transaction_id=t.id)<>2 OR NOT EXISTS(SELECT 1 FROM public.ledger_entries e WHERE e.transaction_id=t.id AND e.account_id=h.hold_account_id AND e.amount_cents=-h.amount_cents) OR NOT EXISTS(SELECT 1 FROM public.ledger_entries e JOIN public.ledger_accounts a ON a.id=e.account_id WHERE e.transaction_id=t.id AND a.kind='external' AND e.amount_cents=h.amount_cents))
 UNION ALL SELECT 'proceeds',e.id,'expense_overallocated' FROM public.shipment_expenses e WHERE (SELECT coalesce(sum(u.amount_cents),0) FROM public.sale_proceeds_utilizations u WHERE u.target_expense_id=e.id AND u.status IN ('approved','consumed'))>coalesce(e.actual_amount_cents,0)
 UNION ALL SELECT 'refund',r.id,'refund_source_mismatch' FROM public.contribution_refunds r JOIN public.contributions c ON c.id=r.contribution_id JOIN public.ledger_transactions t ON t.id=r.ledger_transaction_id WHERE r.amount_cents<>c.amount_cents OR r.listing_id<>c.listing_id OR t.kind<>'listing_contribution_refund' OR t.reverses_transaction_id IS DISTINCT FROM c.ledger_transaction_id
 ) SELECT DISTINCT domain COLLATE "C" domain,entity_id,reason COLLATE "C" reason FROM errors ${after?'WHERE (domain COLLATE "C",entity_id,reason COLLATE "C")>($2::text COLLATE "C",$3::uuid,$4::text COLLATE "C")':''} ORDER BY domain,entity_id,reason LIMIT $1`,after?[limit+1,after.domain,after.entity_id,after.reason]:[limit+1]);
  return {exceptions:rows.slice(0,limit),truncated:rows.length>limit,coverage:'partial' as const,limitations:['external_provider_finality','settlement_posting','combined_snapshot','durable_report_persistence']};
}
export async function reconcileFinancialLifecycle(pool:Pick<Pool,'connect'>,limit=100){
 if(!Number.isInteger(limit)||limit<1||limit>200)throw Error('invalid limit');
 const c=await pool.connect();let broken=false;
 try{await c.query('BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY');const result=await reconcileFinancialLifecycleOnClient(c,limit);await c.query('COMMIT');return result}catch(e){try{await c.query('ROLLBACK')}catch{broken=true}throw e}finally{c.release(broken)}
}
