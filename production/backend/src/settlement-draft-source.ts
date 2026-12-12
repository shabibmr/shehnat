import type {Pool} from 'pg';
import {buildSettlementPostingPreview,type PostingPreviewInput} from './settlement-posting-preview.js';
const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;
/** Operator-only snapshot of existing draft records. No persistence, grant or approval. */
export async function previewExistingSettlementDraft(pool:Pick<Pool,'query'>,versionId:string){
 if(typeof versionId!=='string'||!uuid.test(versionId))throw Error('invalid settlement version');
 // Single statement gives one MVCC snapshot; LIMIT+1 makes oversized source sets fail closed.
 const {rows}=await pool.query<{input:PostingPreviewInput;draft_status:string;current_revision:number;revision:number;approved_listing_version_id:string|null;actual_escrow_cents:string|null;source_rule_current:boolean;stored_totals_match:boolean;treasury_result_matches:boolean}>(`
 SELECT (sv.allocation_totals_match AND sv.distribution_total_matches AND sv.category_totals_match) stored_totals_match,
 (v.treasury_profit_cents::numeric=(SELECT coalesce(sum(a.profit_loss_cents),0) FROM public.settlement_allocations a JOIN public.contributions c ON c.id=a.contribution_id WHERE a.settlement_version_id=v.id AND c.source='treasury')) treasury_result_matches,
 s.status draft_status,s.current_revision,v.revision,l.approved_version_id approved_listing_version_id,b.balance_cents::text actual_escrow_cents,
 (l.status='live' AND v.financial_rule_version_id=lv.financial_rule_version_id AND r.status='approved' AND r.effective_from<=transaction_timestamp() AND (r.effective_to IS NULL OR r.effective_to>transaction_timestamp()) AND v.calculation_version=r.calculation_version) source_rule_current,
 jsonb_build_object('listingId',l.id,'listingVersionId',s.listing_version_id,'settlementVersionId',v.id,'sourceEvidenceHash',v.input_hash,
 'managerPartyId',l.manager_party_id,'shareholderListing',v.shareholder_share_cents<>0 OR v.reserve_share_cents<>0 OR EXISTS(SELECT 1 FROM public.listing_parties p WHERE p.listing_version_id=s.listing_version_id AND p.is_shareholder),
 'escrowAccount',jsonb_build_object('id',esc.id,'kind',esc.kind,'partyId',esc.party_id,'listingId',esc.listing_id),
 'escrowCents',v.escrow_balance_cents::text,'capitalCents',v.capital_cents::text,'poolCents',v.pool_cents::text,'feeCents',v.fee_cents::text,'managerShareCents',v.manager_share_cents::text,
 'contributions',coalesce((SELECT jsonb_agg(jsonb_build_object('id',c.id,'source',c.source,'partyId',c.party_id,'capitalCents',c.amount_cents::text,'refunded',EXISTS(SELECT 1 FROM public.contribution_refunds r WHERE r.contribution_id=c.id),'listingVersionId',c.listing_version_id)) FROM (SELECT * FROM public.contributions WHERE listing_id=l.id ORDER BY id LIMIT 10001) c),'[]'::jsonb),
 'allocations',coalesce((SELECT jsonb_agg(jsonb_build_object('contributionId',a.contribution_id,'capitalCents',a.capital_cents::text,'profitLossCents',a.profit_loss_cents::text,'payoutCents',a.payout_cents::text)) FROM (SELECT * FROM public.settlement_allocations WHERE settlement_version_id=v.id ORDER BY id LIMIT 10001) a),'[]'::jsonb),
 'distributions',coalesce((SELECT jsonb_agg(jsonb_build_object('id',d.id,'kind',d.distribution_kind,'contributionId',a.contribution_id,'beneficiaryPartyId',d.beneficiary_party_id,'destinationAccountId',d.destination_account_id,'amountCents',d.amount_cents::text)) FROM (SELECT * FROM public.settlement_distributions WHERE settlement_version_id=v.id ORDER BY id LIMIT 10001) d LEFT JOIN public.settlement_allocations a ON a.id=d.allocation_id),'[]'::jsonb),
 'destinationAccounts',coalesce((SELECT jsonb_agg(jsonb_build_object('id',a.id,'kind',a.kind,'partyId',a.party_id,'listingId',a.listing_id)) FROM (SELECT DISTINCT destination_account_id FROM public.settlement_distributions WHERE settlement_version_id=v.id ORDER BY destination_account_id LIMIT 10001) d JOIN public.ledger_accounts a ON a.id=d.destination_account_id),'[]'::jsonb)) input
 FROM public.settlement_versions v JOIN public.settlement_validation sv ON sv.settlement_version_id=v.id JOIN public.settlements s ON s.id=v.settlement_id JOIN public.listings l ON l.id=v.listing_id
 JOIN public.listing_versions lv ON lv.id=s.listing_version_id AND lv.listing_id=l.id JOIN public.financial_rule_versions r ON r.id=v.financial_rule_version_id
 LEFT JOIN public.ledger_accounts esc ON esc.listing_id=l.id AND esc.kind='escrow' LEFT JOIN public.ledger_balances b ON b.account_id=esc.id WHERE v.id=$1`,[versionId]);
 const row=rows[0];
 if(rows.length!==1||!row?.input||row.input.settlementVersionId!==versionId||row.draft_status!=='draft'||row.source_rule_current!==true||row.stored_totals_match!==true||row.treasury_result_matches!==true||!Number.isInteger(row.revision)||row.revision<1||row.current_revision!==row.revision||typeof row.approved_listing_version_id!=='string'||!uuid.test(row.approved_listing_version_id)||row.approved_listing_version_id!==row.input.listingVersionId||typeof row.actual_escrow_cents!=='string'||!(/^(0|[1-9][0-9]{0,18})$/).test(row.actual_escrow_cents)||row.actual_escrow_cents!==row.input.escrowCents)throw Error('draft unavailable or stale');
 return buildSettlementPostingPreview(row.input);
}

/** Re-read the current draft in one snapshot and reject a changed review candidate.
 * This is an operator comparison, not a durable freeze or authorization to post.
 */
export async function revalidateSettlementDraftReview(pool:Pick<Pool,'query'>,versionId:string,reviewedPreviewHash:string){
 if(typeof reviewedPreviewHash!=='string'||!/^[0-9a-f]{64}$/.test(reviewedPreviewHash))throw Error('invalid reviewed preview hash');
 const preview=await previewExistingSettlementDraft(pool,versionId);
 if(preview.previewHash!==reviewedPreviewHash)throw Error('reviewed settlement draft changed');
 return {preview,reviewMatched:true as const,sourceFrozen:false as const,approvalEnabled:false as const,executionEnabled:false as const};
}
