import type {Pool,PoolClient} from 'pg';
export type LedgerException={transaction_id:string;status:string;entry_count:string;net_cents:string};
export type EscrowCheck={listing_id:string;status:string;capital_cents:string;refund_cents:string;receipt_cents:string;expense_cents:string;expected_cents:string;actual_cents:string|null;result:'matched'|'mismatch'|'post_settlement_unsupported'|'no_escrow'};
/** Offline/operator service only. Do not expose through API or grant raw reads to API runtime. */
export async function reconcileFinancialSnapshotOnClient(c:Pick<PoolClient,'query'>,afterListingId:string|null,limit:number){
 if(!Number.isInteger(limit)||limit<1||limit>200)throw Error('invalid limit');

  const journals=await c.query<LedgerException>(`SELECT t.id transaction_id,t.status,count(e.id)::text entry_count,coalesce(sum(e.amount_cents),0)::text net_cents
 FROM public.ledger_transactions t LEFT JOIN public.ledger_entries e ON e.transaction_id=t.id GROUP BY t.id,t.status
 HAVING t.status<>'posted' OR count(e.id)<2 OR coalesce(sum(e.amount_cents),0)<>0 ORDER BY t.id LIMIT 201`);
  const accounts=await c.query<{account_id:string;kind:string;balance_cents:string}>(`SELECT a.id account_id,a.kind,coalesce(sum(e.amount_cents) FILTER(WHERE t.status='posted'),0)::text balance_cents
 FROM public.ledger_accounts a LEFT JOIN public.ledger_entries e ON e.account_id=a.id LEFT JOIN public.ledger_transactions t ON t.id=e.transaction_id
 WHERE NOT a.allow_negative GROUP BY a.id,a.kind HAVING coalesce(sum(e.amount_cents) FILTER(WHERE t.status='posted'),0)<0 ORDER BY a.id LIMIT 201`);
  const page=await reconcileEscrowPage(c,afterListingId,limit);
  return {journalExceptions:journals.rows.slice(0,200),journalExceptionsTruncated:journals.rows.length>200,negativeAccounts:accounts.rows.slice(0,200),negativeAccountsTruncated:accounts.rows.length>200,...page};
}
export async function reconcileFinancialSnapshot(pool:Pick<Pool,'connect'>,afterListingId:string|null,limit=100){
 if(!Number.isInteger(limit)||limit<1||limit>200)throw Error('invalid limit');
 const c=await pool.connect();let broken=false;
 try{await c.query('BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY');const result=await reconcileFinancialSnapshotOnClient(c,afterListingId,limit);await c.query('COMMIT');return result}catch(e){try{await c.query('ROLLBACK')}catch{broken=true}throw e}finally{c.release(broken)}
}

export async function reconcileEscrowPage(c:Pick<PoolClient,'query'>,afterListingId:string|null,limit:number){
 if(!Number.isInteger(limit)||limit<1||limit>200)throw Error('invalid limit');
  const listings=await c.query<EscrowCheck>(`WITH page AS (SELECT id,status,approved_version_id FROM public.listings WHERE approved_version_id IS NOT NULL AND ($1::uuid IS NULL OR id>$1::uuid) ORDER BY id LIMIT $2),
 amounts AS (SELECT p.id,p.status,
 coalesce((SELECT sum(amount_cents) FROM public.contributions WHERE listing_id=p.id),0) capital,
 coalesce((SELECT sum(amount_cents) FROM public.contribution_refunds WHERE listing_id=p.id),0) refunds,
 coalesce((SELECT sum(r.amount_cents) FROM public.shipment_sale_receipts r JOIN public.shipments s ON s.id=r.shipment_id WHERE s.listing_version_id=p.approved_version_id),0) receipts,
 coalesce((SELECT sum(e.amount_cents) FROM public.expense_payments e JOIN public.shipment_expenses x ON x.id=e.expense_id JOIN public.shipments s ON s.id=x.shipment_id WHERE s.listing_version_id=p.approved_version_id),0) expenses,
 (SELECT coalesce(sum(e.amount_cents) FILTER(WHERE t.status='posted'),0) FROM public.ledger_accounts a LEFT JOIN public.ledger_entries e ON e.account_id=a.id LEFT JOIN public.ledger_transactions t ON t.id=e.transaction_id WHERE a.listing_id=p.id AND a.kind='escrow' GROUP BY a.id) actual
 FROM page p)
 SELECT id listing_id,status,capital::text capital_cents,refunds::text refund_cents,receipts::text receipt_cents,expenses::text expense_cents,(capital-refunds+receipts-expenses)::text expected_cents,actual::text actual_cents,
 CASE WHEN status='completed' THEN 'post_settlement_unsupported' WHEN actual IS NULL THEN 'no_escrow' WHEN actual=capital-refunds+receipts-expenses THEN 'matched' ELSE 'mismatch' END result FROM amounts ORDER BY id`,[afterListingId,limit+1]);
  const rows=listings.rows.slice(0,limit);
  return {listings:rows,nextListingId:listings.rows.length>limit?rows.at(-1)!.listing_id:null};
}

export async function reconcileJournalPage(c:Pick<PoolClient,'query'>,after:string|null,limit:number){
 if(!Number.isInteger(limit)||limit<1||limit>200)throw Error('invalid limit');
  const result=await c.query<LedgerException>(`SELECT t.id transaction_id,t.status,count(e.id)::text entry_count,coalesce(sum(e.amount_cents),0)::text net_cents
 FROM public.ledger_transactions t LEFT JOIN public.ledger_entries e ON e.transaction_id=t.id WHERE ($1::uuid IS NULL OR t.id>$1::uuid) GROUP BY t.id,t.status
 HAVING t.status<>'posted' OR count(e.id)<2 OR coalesce(sum(e.amount_cents),0)<>0 ORDER BY t.id LIMIT $2`,[after,limit+1]);
 return {exceptions:result.rows.slice(0,limit),truncated:result.rows.length>limit};
}
export async function reconcileNegativeAccountPage(c:Pick<PoolClient,'query'>,after:string|null,limit:number){
 if(!Number.isInteger(limit)||limit<1||limit>200)throw Error('invalid limit');
  const result=await c.query<{account_id:string;kind:string;balance_cents:string}>(`SELECT a.id account_id,a.kind,coalesce(sum(e.amount_cents) FILTER(WHERE t.status='posted'),0)::text balance_cents
 FROM public.ledger_accounts a LEFT JOIN public.ledger_entries e ON e.account_id=a.id LEFT JOIN public.ledger_transactions t ON t.id=e.transaction_id
 WHERE NOT a.allow_negative AND ($1::uuid IS NULL OR a.id>$1::uuid) GROUP BY a.id,a.kind HAVING coalesce(sum(e.amount_cents) FILTER(WHERE t.status='posted'),0)<0 ORDER BY a.id LIMIT $2`,[after,limit+1]);
 return {exceptions:result.rows.slice(0,limit),truncated:result.rows.length>limit};
}
