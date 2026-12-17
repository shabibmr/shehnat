import type {PoolClient} from 'pg';
/** Operator diagnostics only: draft source coverage and structural comparison of persisted posted records.
 * No approval, source attestation, policy validation or release certification. */
export async function readSettlementReconciliationDiagnostics(c:Pick<PoolClient,'query'>,limit:number,after?:{settlement_id:string;settlement_version_id:string|null;reason:string}){
 if(!Number.isInteger(limit)||limit<1||limit>200)throw Error('invalid limit');
 const {rows}=await c.query<{settlement_id:string;settlement_version_id:string|null;status:string;reason:string}>(`WITH posted AS (
 SELECT s.id settlement_id,s.status,s.listing_id,s.ledger_transaction_id,v.id settlement_version_id,v.escrow_balance_cents,
 r.diagnostic_id receipt_id,r.candidate_hash receipt_candidate_hash,
 cand.candidate_hash persisted_candidate_hash,cand.candidate approved_candidate,d.plan approved_plan,
 (r.diagnostic_id IS NOT NULL AND r.listing_id=s.listing_id AND r.settlement_version_id=v.id
 AND v.listing_id=s.listing_id AND r.journal_id IS NOT DISTINCT FROM s.ledger_transaction_id AND r.executed_at=s.posted_at
 AND r.zero_distribution=(s.ledger_transaction_id IS NULL)
 AND d.decision='approve_settlement' AND d.listing_id=s.listing_id AND d.listing_version_id=s.listing_version_id
 AND d.candidate_hash=r.candidate_hash AND d.plan_hash=r.plan_hash
 AND d.plan->'financialApproval'='true'::jsonb AND d.plan->'zeroDistribution'=to_jsonb(r.zero_distribution)) IS TRUE receipt_matches,
 (s.ledger_transaction_id IS NULL AND r.zero_distribution IS TRUE AND v.escrow_balance_cents=0
 AND EXISTS(SELECT 1 FROM public.settlement_allocations a WHERE a.settlement_version_id=v.id)
 AND NOT EXISTS(SELECT 1 FROM public.settlement_allocations a WHERE a.settlement_version_id=v.id
  AND (a.payout_cents IS DISTINCT FROM 0 OR a.capital_cents::numeric+a.profit_loss_cents::numeric IS DISTINCT FROM 0))
 AND NOT EXISTS(SELECT 1 FROM public.settlement_distributions a WHERE a.settlement_version_id=v.id)) IS TRUE zero_shape
 FROM public.settlements s JOIN public.settlement_versions v ON v.id=s.approved_version_id AND v.settlement_id=s.id
 LEFT JOIN public.settlement_v11_execution_receipts r ON r.settlement_id=s.id
 LEFT JOIN public.settlement_v11_financial_decisions d ON d.diagnostic_id=r.diagnostic_id
 LEFT JOIN public.settlement_v11_allocation_candidates cand ON cand.diagnostic_id=r.diagnostic_id
 WHERE s.status='posted'
 ), expected_lines AS (
 SELECT p.settlement_id,a.id account_id,-p.escrow_balance_cents::numeric amount_cents
 FROM posted p JOIN public.ledger_accounts a ON a.listing_id=p.listing_id AND a.kind='escrow'
 WHERE p.escrow_balance_cents>0
 UNION ALL
 SELECT p.settlement_id,d.destination_account_id,d.amount_cents::numeric
 FROM posted p JOIN public.settlement_distributions d ON d.settlement_version_id=p.settlement_version_id
 ), expected AS (
 SELECT settlement_id,account_id,sum(amount_cents) amount_cents FROM expected_lines GROUP BY settlement_id,account_id
 ), observed AS (
 SELECT p.settlement_id,e.account_id,sum(e.amount_cents::numeric) amount_cents
 FROM posted p JOIN public.ledger_entries e ON e.transaction_id=p.ledger_transaction_id GROUP BY p.settlement_id,e.account_id
 ), journal_differences AS (
 SELECT DISTINCT coalesce(x.settlement_id,y.settlement_id) settlement_id
 FROM expected x FULL OUTER JOIN observed y USING(settlement_id,account_id)
 WHERE x.amount_cents IS DISTINCT FROM y.amount_cents
 ), findings AS (
 SELECT s.id settlement_id,v.id settlement_version_id,s.status,'draft_allocation_totals_incomplete' reason FROM public.settlements s JOIN public.settlement_versions v ON v.settlement_id=s.id JOIN public.settlement_validation a ON a.settlement_version_id=v.id WHERE s.status='draft' AND v.revision=s.current_revision AND NOT (a.allocation_totals_match AND a.distribution_total_matches AND a.category_totals_match)
 UNION ALL SELECT s.id,v.id,s.status,'draft_missing_contribution_allocation'
 FROM public.settlements s JOIN public.settlement_versions v ON v.settlement_id=s.id AND v.revision=s.current_revision
 WHERE s.status='draft' AND EXISTS (
 SELECT 1 FROM public.contributions c WHERE c.listing_id=s.listing_id
 AND NOT EXISTS(SELECT 1 FROM public.contribution_refunds r WHERE r.contribution_id=c.id)
 AND NOT EXISTS(SELECT 1 FROM public.settlement_allocations a WHERE a.settlement_version_id=v.id AND a.contribution_id=c.id))
 UNION ALL SELECT s.id,v.id,s.status,'draft_allocation_source_mismatch'
 FROM public.settlements s JOIN public.settlement_versions v ON v.settlement_id=s.id AND v.revision=s.current_revision
 WHERE s.status='draft' AND EXISTS (
 SELECT 1 FROM public.settlement_allocations a LEFT JOIN public.contributions c ON c.id=a.contribution_id
 WHERE a.settlement_version_id=v.id AND (c.id IS NULL OR c.listing_id IS DISTINCT FROM s.listing_id
 OR c.amount_cents IS DISTINCT FROM a.capital_cents OR EXISTS(SELECT 1 FROM public.contribution_refunds r WHERE r.contribution_id=c.id)))
 UNION ALL SELECT s.id,NULL::uuid,s.status,'missing_current_revision' FROM public.settlements s WHERE s.current_revision>0 AND NOT EXISTS(SELECT 1 FROM public.settlement_versions v WHERE v.settlement_id=s.id AND v.revision=s.current_revision)
 UNION ALL SELECT s.id,s.approved_version_id,s.status,'posting_requires_separate_acceptance' FROM public.settlements s WHERE s.status='posted'
 UNION ALL SELECT p.settlement_id,p.settlement_version_id,p.status,'posted_allocation_totals_incomplete'
 FROM posted p LEFT JOIN public.settlement_validation a ON a.settlement_version_id=p.settlement_version_id
 WHERE (a.allocation_totals_match AND a.distribution_total_matches AND a.category_totals_match) IS DISTINCT FROM true
 UNION ALL SELECT p.settlement_id,p.settlement_version_id,p.status,'posted_escrow_identity_mismatch'
 FROM posted p WHERE (SELECT count(*) FROM public.ledger_accounts a WHERE a.listing_id=p.listing_id AND a.kind='escrow')<>1
 UNION ALL SELECT s.id,s.approved_version_id,s.status,'posted_approved_version_missing'
 FROM public.settlements s WHERE s.status='posted' AND NOT EXISTS(SELECT 1 FROM public.settlement_versions v WHERE v.id=s.approved_version_id AND v.settlement_id=s.id)
 UNION ALL SELECT p.settlement_id,p.settlement_version_id,p.status,'posted_receipt_identity_mismatch'
 FROM posted p LEFT JOIN public.ledger_transactions t ON t.id=p.ledger_transaction_id
 WHERE (p.receipt_id IS NOT NULL OR p.ledger_transaction_id IS NULL OR t.kind='settlement_v11_distribution')
 AND (NOT p.receipt_matches OR (p.ledger_transaction_id IS NULL AND NOT p.zero_shape)
  OR (p.ledger_transaction_id IS NOT NULL AND t.kind IS DISTINCT FROM 'settlement_v11_distribution'))
 UNION ALL SELECT p.settlement_id,p.settlement_version_id,p.status,'posted_journal_state_mismatch'
 FROM posted p LEFT JOIN public.ledger_transactions t ON t.id=p.ledger_transaction_id
 WHERE NOT (p.receipt_matches AND p.zero_shape)
 AND (t.status IS DISTINCT FROM 'posted' OR t.reverses_transaction_id IS NOT NULL)
 UNION ALL SELECT p.settlement_id,p.settlement_version_id,p.status,'posted_journal_reversed'
 FROM posted p WHERE EXISTS(SELECT 1 FROM public.ledger_transactions t WHERE t.reverses_transaction_id=p.ledger_transaction_id AND t.status='posted')
 UNION ALL SELECT p.settlement_id,p.settlement_version_id,p.status,'posted_distribution_journal_mismatch'
 FROM posted p JOIN journal_differences d ON d.settlement_id=p.settlement_id
 -- The structural totals and account-level journal can agree even when an
 -- allocation or destination differs from the independently approved plan.
 -- Reuse the exact canonical ordering and integer-string shape in 209.
 UNION ALL SELECT p.settlement_id,p.settlement_version_id,p.status,'posted_approved_allocation_mismatch'
 FROM posted p WHERE p.receipt_matches AND (
 p.persisted_candidate_hash IS DISTINCT FROM p.receipt_candidate_hash
 OR p.approved_candidate->>'diagnosticId' IS DISTINCT FROM p.receipt_id::text
 OR p.approved_candidate->>'listingId' IS DISTINCT FROM p.listing_id::text
 OR (SELECT coalesce(jsonb_agg(jsonb_build_object('id',al.contribution_id,'capital',al.capital_cents::text,
 'result',al.profit_loss_cents::text,'payout',al.payout_cents::text,'source',c.source,'partyId',c.party_id) ORDER BY al.contribution_id),'[]'::jsonb)
 FROM public.settlement_allocations al LEFT JOIN public.contributions c ON c.id=al.contribution_id
 WHERE al.settlement_version_id=p.settlement_version_id) IS DISTINCT FROM p.approved_candidate#>'{calculation,allocations}')
 UNION ALL SELECT p.settlement_id,p.settlement_version_id,p.status,'posted_approved_distribution_mismatch'
 FROM posted p WHERE p.receipt_matches AND
 (SELECT coalesce(jsonb_agg(jsonb_build_object('kind',d.distribution_kind,'contributionId',al.contribution_id,
 'partyId',d.beneficiary_party_id,'accountId',d.destination_account_id,'amountCents',d.amount_cents::text)
 ORDER BY d.distribution_kind,al.contribution_id,d.destination_account_id),'[]'::jsonb)
 FROM public.settlement_distributions d LEFT JOIN public.settlement_allocations al ON al.id=d.allocation_id
 WHERE d.settlement_version_id=p.settlement_version_id) IS DISTINCT FROM p.approved_plan->'distributions'
 UNION ALL SELECT p.settlement_id,p.settlement_version_id,p.status,'posted_approved_journal_mismatch'
 FROM posted p WHERE p.receipt_matches AND
 (SELECT coalesce(jsonb_agg(jsonb_build_object('account_id',e.account_id,'amount_cents',e.amount_cents::text) ORDER BY e.account_id),'[]'::jsonb)
 FROM public.ledger_entries e WHERE e.transaction_id=p.ledger_transaction_id) IS DISTINCT FROM p.approved_plan->'journalLines' ) SELECT * FROM findings ${after?'WHERE (settlement_id,coalesce(settlement_version_id,\'00000000-0000-0000-0000-000000000000\'::uuid),reason COLLATE "C")>($2::uuid,coalesce($3::uuid,\'00000000-0000-0000-0000-000000000000\'::uuid),$4::text COLLATE "C")':''} ORDER BY settlement_id,coalesce(settlement_version_id,'00000000-0000-0000-0000-000000000000'::uuid),reason COLLATE "C" LIMIT $1`,after?[limit+1,after.settlement_id,after.settlement_version_id,after.reason]:[limit+1]);
 return {exceptions:rows.slice(0,limit),truncated:rows.length>limit,postingCertified:false,coverage:'draft_diagnostics_only'};
}
