import type {Pool,PoolClient} from 'pg';
/** Read-only operator diagnostics; deliberately not exposed to runtime API. */
export async function reconcileFinancialLifecycleOnClient(c:Pick<PoolClient,'query'>,limit:number,after?:{domain:string;entity_id:string;reason:string}){
 if(!Number.isInteger(limit)||limit<1||limit>200)throw Error('invalid limit');

  const {rows}=await c.query<{domain:string;entity_id:string;reason:string}>(`WITH errors AS (
 SELECT 'treasury' domain,f.id entity_id,'request_contribution_mismatch' reason FROM public.funding_requests f LEFT JOIN public.contributions x ON x.funding_request_id=f.id LEFT JOIN public.ledger_accounts a ON a.id=x.source_account_id
 WHERE (f.status='executed' AND (x.id IS NULL OR x.source<>'treasury' OR x.amount_cents<>f.amount_cents OR x.listing_id<>f.listing_id OR x.listing_version_id<>f.listing_version_id OR a.kind IS DISTINCT FROM 'treasury')) OR (f.status<>'executed' AND x.id IS NOT NULL)
 UNION ALL SELECT 'withdrawal',w.id,'hold_lifecycle_mismatch' FROM public.withdrawals w LEFT JOIN public.fund_holds h ON h.id=w.fund_hold_id WHERE h.id IS NULL OR h.party_id<>w.party_id OR h.amount_cents<>w.amount_cents OR h.hold_type<>'withdrawal' OR (w.status IN ('pending','review','approved','processing') AND h.status<>'held') OR (w.status IN ('rejected','failed','cancelled') AND h.status<>'released') OR (w.status='paid' AND h.status<>'consumed')
 UNION ALL SELECT 'withdrawal',w.id,'independent_approval_missing' FROM public.withdrawals w WHERE w.status IN ('approved','processing','paid') AND (w.finance_approved_by IS NULL OR (w.amount_cents>=1000000 AND (w.owner_approved_by IS NULL OR w.owner_approved_by=w.finance_approved_by)))
 UNION ALL SELECT 'withdrawal',h.id,'orphan_withdrawal_hold' FROM public.fund_holds h WHERE h.hold_type='withdrawal' AND NOT EXISTS(SELECT 1 FROM public.withdrawals w WHERE w.fund_hold_id=h.id)
 UNION ALL SELECT 'hold',h.id,'consumed_journal_mismatch' FROM public.fund_holds h LEFT JOIN public.ledger_transactions t ON t.id=h.resolution_transaction_id WHERE h.status='consumed' AND (h.hold_type<>'withdrawal' OR t.status IS DISTINCT FROM 'posted' OR t.kind IS DISTINCT FROM 'withdrawal_payout' OR (SELECT count(*) FROM public.ledger_entries e WHERE e.transaction_id=t.id)<>2 OR NOT EXISTS(SELECT 1 FROM public.ledger_entries e WHERE e.transaction_id=t.id AND e.account_id=h.hold_account_id AND e.amount_cents=-h.amount_cents) OR NOT EXISTS(SELECT 1 FROM public.ledger_entries e JOIN public.ledger_accounts a ON a.id=e.account_id WHERE e.transaction_id=t.id AND a.kind='external' AND a.code='external:clearing' AND a.currency_code='USD' AND e.amount_cents=h.amount_cents))
 UNION ALL SELECT 'proceeds',e.id,'expense_overallocated' FROM public.shipment_expenses e WHERE (SELECT coalesce(sum(u.amount_cents),0) FROM public.sale_proceeds_utilizations u WHERE u.target_expense_id=e.id AND u.status IN ('approved','consumed'))>coalesce(e.actual_amount_cents,0)
 UNION ALL SELECT 'refund',r.id,'refund_source_mismatch' FROM public.contribution_refunds r JOIN public.contributions c ON c.id=r.contribution_id JOIN public.ledger_transactions t ON t.id=r.ledger_transaction_id WHERE r.amount_cents<>c.amount_cents OR r.listing_id<>c.listing_id OR t.kind<>'listing_contribution_refund' OR t.reverses_transaction_id IS DISTINCT FROM c.ledger_transaction_id
 UNION ALL SELECT 'payment_request',p.id,'credit_present_while_adapter_gated' FROM public.payment_requests p WHERE p.status='credited' AND NOT EXISTS(SELECT 1 FROM public.manual_topups m WHERE p.provider_code='manual_bank' AND p.merchant_reference='manual_bank:'||m.id AND m.status='approved' AND m.party_id=p.party_id AND m.amount_cents=p.amount_cents)
 UNION ALL SELECT 'payment_transaction',p.id,'credit_present_while_adapter_gated' FROM public.payment_transactions p WHERE (p.status='credited' OR p.ledger_transaction_id IS NOT NULL) AND NOT EXISTS(SELECT 1 FROM public.manual_topups m JOIN public.payment_requests r ON r.merchant_reference='manual_bank:'||m.id JOIN public.ledger_transactions t ON t.id=m.ledger_transaction_id WHERE p.provider_code='manual_bank' AND r.id=p.payment_request_id AND m.status='approved' AND m.amount_cents=p.amount_cents AND p.fee_cents=0 AND p.status='credited' AND p.ledger_transaction_id=m.ledger_transaction_id AND p.receiving_account_ref=m.receiving_account_ref AND p.verified_external_reference=m.bank_reference AND t.status='posted' AND t.kind='wallet_topup' AND (SELECT count(*) FROM public.ledger_entries e WHERE e.transaction_id=t.id)=2 AND EXISTS(SELECT 1 FROM public.ledger_entries e JOIN public.ledger_accounts a ON a.id=e.account_id WHERE e.transaction_id=t.id AND a.kind='wallet' AND a.party_id=m.party_id AND a.currency_code='USD' AND e.amount_cents=m.amount_cents) AND EXISTS(SELECT 1 FROM public.ledger_entries e JOIN public.ledger_accounts a ON a.id=e.account_id WHERE e.transaction_id=t.id AND a.kind='external' AND a.code='external:clearing' AND a.currency_code='USD' AND e.amount_cents=-m.amount_cents))
 UNION ALL SELECT 'payment_transaction',p.id,'incoming_claim_missing' FROM public.payment_transactions p WHERE p.provider_code='manual_bank' AND p.status='credited' AND NOT EXISTS(SELECT 1 FROM public.external_incoming_payment_claims c WHERE c.source_kind='wallet_topup' AND c.source_id=p.id AND c.journal_id=p.ledger_transaction_id AND c.account_namespace=p.receiving_account_ref AND c.normalized_reference=lower(btrim(p.verified_external_reference))) AND NOT EXISTS(SELECT 1 FROM public.external_incoming_payment_recredits c JOIN public.external_incoming_payment_claims original ON original.account_namespace=c.account_namespace AND original.normalized_reference=c.normalized_reference AND original.source_kind='wallet_topup' WHERE c.source_id=p.id AND c.journal_id=p.ledger_transaction_id AND c.account_namespace=p.receiving_account_ref AND c.normalized_reference=lower(btrim(p.verified_external_reference)))
 UNION ALL SELECT 'manual_topup',m.id,'approved_payment_link_mismatch' FROM public.manual_topups m WHERE m.status='approved' AND NOT EXISTS(
   SELECT 1 FROM public.payment_requests r JOIN public.payment_transactions p ON p.payment_request_id=r.id
   WHERE r.provider_code='manual_bank' AND r.merchant_reference='manual_bank:'||m.id
     AND r.party_id=m.party_id AND r.amount_cents=m.amount_cents AND r.currency_code='USD' AND r.status='credited'
     AND p.provider_code='manual_bank' AND p.currency_code=r.currency_code AND p.amount_cents=r.amount_cents
     AND p.status='credited' AND p.ledger_transaction_id=m.ledger_transaction_id)
 UNION ALL SELECT 'manual_topup',m.id,'reversal_state_mismatch' FROM public.manual_topups m
   WHERE (m.reversed_at IS NOT NULL) IS DISTINCT FROM EXISTS(SELECT 1 FROM public.manual_topup_reversals v WHERE v.topup_id=m.id AND v.status='approved')
 UNION ALL SELECT 'manual_topup',m.id,'reversal_journal_mismatch' FROM public.manual_topups m WHERE m.reversed_at IS NOT NULL AND NOT EXISTS(
   SELECT 1 FROM public.manual_topup_reversals v JOIN public.ledger_transactions t ON t.id=v.ledger_transaction_id
   WHERE v.topup_id=m.id AND v.status='approved' AND t.status='posted' AND t.kind='wallet_topup_reversal'
     AND t.reverses_transaction_id=m.ledger_transaction_id
     AND (SELECT count(*) FROM public.ledger_entries e WHERE e.transaction_id=t.id)=2
     AND EXISTS(SELECT 1 FROM public.ledger_entries e JOIN public.ledger_accounts a ON a.id=e.account_id
       WHERE e.transaction_id=t.id AND a.kind='wallet' AND a.party_id=m.party_id AND a.currency_code='USD' AND e.amount_cents=-m.amount_cents)
     AND EXISTS(SELECT 1 FROM public.ledger_entries e JOIN public.ledger_accounts a ON a.id=e.account_id
       WHERE e.transaction_id=t.id AND a.kind='external' AND a.code='external:clearing' AND a.currency_code='USD' AND e.amount_cents=m.amount_cents))
 UNION ALL SELECT 'payment_transaction',p.id,'request_identity_mismatch' FROM public.payment_transactions p JOIN public.payment_requests q ON q.id=p.payment_request_id WHERE p.provider_code<>q.provider_code OR p.currency_code<>q.currency_code
 UNION ALL SELECT 'payment_transaction',p.id,'confirmed_amount_requires_review' FROM public.payment_transactions p JOIN public.payment_requests q ON q.id=p.payment_request_id WHERE p.status IN ('confirmed','credited') AND p.amount_cents<>q.amount_cents
 UNION ALL SELECT 'payment_transaction',p.id,'credited_journal_not_posted' FROM public.payment_transactions p LEFT JOIN public.ledger_transactions t ON t.id=p.ledger_transaction_id WHERE p.status='credited' AND t.status IS DISTINCT FROM 'posted'
 UNION ALL SELECT 'payment_request',p.id,'credit_state_mismatch' FROM public.payment_requests p WHERE (p.status='credited') IS DISTINCT FROM EXISTS(SELECT 1 FROM public.payment_transactions t WHERE t.payment_request_id=p.id AND t.status='credited')
 UNION ALL SELECT 'payment_webhook',w.id,'provider_identity_mismatch' FROM public.payment_webhook_events w JOIN public.payment_transactions p ON p.id=w.payment_transaction_id WHERE w.provider_code<>p.provider_code
 UNION ALL SELECT 'withdrawal',w.id,'payout_present_while_adapter_gated' FROM public.withdrawals w WHERE w.provider_payout_ref IS NOT NULL
 UNION ALL SELECT 'withdrawal',w.id,'manual_payout_state_mismatch' FROM public.withdrawals w LEFT JOIN public.withdrawal_payouts p ON p.withdrawal_id=w.id
 WHERE (w.status IN ('processing','paid','failed')) IS DISTINCT FROM (p.withdrawal_id IS NOT NULL)
 OR (p.withdrawal_id IS NOT NULL AND (
   (p.sent_by IS NOT NULL AND p.sent_by IS DISTINCT FROM p.claimed_by)
   OR (w.status='processing' AND p.confirmed_by IS NOT NULL)
   OR (w.status IN ('paid','failed') AND (p.sent_by IS NULL OR p.confirmed_by IS NULL OR p.confirmed_at IS NULL
       OR p.confirmed_by=coalesce(p.failed_by,p.sent_by)
       OR (w.status='failed') IS DISTINCT FROM (p.failed_by IS NOT NULL)))))
 UNION ALL SELECT 'withdrawal',p.withdrawal_id,'manual_payout_history_mismatch' FROM public.withdrawal_payouts p
 WHERE p.sent_by IS NOT NULL AND NOT EXISTS(SELECT 1 FROM public.withdrawal_payout_history v WHERE v.withdrawal_id=p.withdrawal_id
   AND (v.bank_reference,v.sent_on,v.proof_document_version_id,v.sent_by,v.sent_at) IS NOT DISTINCT FROM (p.bank_reference,p.sent_on,p.proof_document_version_id,p.sent_by,p.sent_at))
 UNION ALL SELECT 'withdrawal',w.id,'manual_payout_journal_identity_mismatch' FROM public.withdrawals w
 JOIN public.withdrawal_payouts p ON p.withdrawal_id=w.id JOIN public.fund_holds h ON h.id=w.fund_hold_id
 LEFT JOIN public.ledger_transactions t ON t.id=h.resolution_transaction_id
 WHERE w.status IN ('paid','failed') AND (t.status IS DISTINCT FROM 'posted' OR t.reference IS DISTINCT FROM w.id::text
   OR t.created_by IS DISTINCT FROM p.confirmed_by OR t.kind IS DISTINCT FROM (CASE WHEN w.status='paid' THEN 'withdrawal_payout' ELSE 'withdrawal_release' END)
   OR t.reverses_transaction_id IS DISTINCT FROM (CASE WHEN w.status='failed' THEN h.hold_transaction_id ELSE NULL END))
 UNION ALL SELECT 'withdrawal',w.id,'hold_journal_kind_mismatch' FROM public.withdrawals w JOIN public.fund_holds h ON h.id=w.fund_hold_id LEFT JOIN public.ledger_transactions t ON t.id=h.hold_transaction_id WHERE t.status IS DISTINCT FROM 'posted' OR t.kind IS DISTINCT FROM 'withdrawal_hold' OR t.created_by IS DISTINCT FROM w.requested_by OR t.reverses_transaction_id IS NOT NULL
 UNION ALL SELECT 'withdrawal',w.id,'release_journal_reference_mismatch' FROM public.withdrawals w JOIN public.fund_holds h ON h.id=w.fund_hold_id LEFT JOIN public.ledger_transactions t ON t.id=h.resolution_transaction_id WHERE h.status='released' AND (t.status IS DISTINCT FROM 'posted' OR t.kind IS DISTINCT FROM 'withdrawal_release' OR t.reference IS DISTINCT FROM w.id::text OR t.reverses_transaction_id IS DISTINCT FROM h.hold_transaction_id)
 UNION ALL SELECT 'withdrawal',w.id,'hold_journal_legs_mismatch' FROM public.withdrawals w JOIN public.fund_holds h ON h.id=w.fund_hold_id
 WHERE (SELECT count(*) FROM public.ledger_entries e WHERE e.transaction_id=h.hold_transaction_id)<>2
 OR NOT EXISTS(SELECT 1 FROM public.ledger_entries e JOIN public.ledger_accounts a ON a.id=e.account_id WHERE e.transaction_id=h.hold_transaction_id AND e.account_id=h.wallet_account_id AND a.kind='wallet' AND a.party_id=w.party_id AND a.currency_code='USD' AND e.amount_cents=-h.amount_cents)
 OR NOT EXISTS(SELECT 1 FROM public.ledger_entries e JOIN public.ledger_accounts a ON a.id=e.account_id WHERE e.transaction_id=h.hold_transaction_id AND e.account_id=h.hold_account_id AND a.kind='withdrawal_hold' AND a.party_id=w.party_id AND a.currency_code='USD' AND e.amount_cents=h.amount_cents)
 UNION ALL SELECT 'withdrawal',w.id,'release_journal_legs_mismatch' FROM public.withdrawals w JOIN public.fund_holds h ON h.id=w.fund_hold_id WHERE h.status='released' AND (
 (SELECT count(*) FROM public.ledger_entries e WHERE e.transaction_id=h.resolution_transaction_id)<>2
 OR NOT EXISTS(SELECT 1 FROM public.ledger_entries e JOIN public.ledger_accounts a ON a.id=e.account_id WHERE e.transaction_id=h.resolution_transaction_id AND e.account_id=h.hold_account_id AND a.kind='withdrawal_hold' AND a.party_id=w.party_id AND a.currency_code='USD' AND e.amount_cents=-h.amount_cents)
 OR NOT EXISTS(SELECT 1 FROM public.ledger_entries e JOIN public.ledger_accounts a ON a.id=e.account_id WHERE e.transaction_id=h.resolution_transaction_id AND e.account_id=h.wallet_account_id AND a.kind='wallet' AND a.party_id=w.party_id AND a.currency_code='USD' AND e.amount_cents=h.amount_cents))
 ) SELECT DISTINCT domain COLLATE "C" domain,entity_id,reason COLLATE "C" reason FROM errors ${after?'WHERE (domain COLLATE "C",entity_id,reason COLLATE "C")>($2::text COLLATE "C",$3::uuid,$4::text COLLATE "C")':''} ORDER BY domain,entity_id,reason LIMIT $1`,after?[limit+1,after.domain,after.entity_id,after.reason]:[limit+1]);
  return {exceptions:rows.slice(0,limit),truncated:rows.length>limit,coverage:'partial' as const,limitations:['external_provider_finality','settlement_posting','provider_receipt_authenticity','external_fee_and_partial_payment_policy','gated_adapter_contract_only']};
}
export async function reconcileFinancialLifecycle(pool:Pick<Pool,'connect'>,limit=100){
 if(!Number.isInteger(limit)||limit<1||limit>200)throw Error('invalid limit');
 const c=await pool.connect();let broken=false;
 try{await c.query('BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY');const result=await reconcileFinancialLifecycleOnClient(c,limit);await c.query('COMMIT');return result}catch(e){try{await c.query('ROLLBACK')}catch{broken=true}throw e}finally{c.release(broken)}
}
