import type {Pool} from 'pg';
import {revalidateSettlementDraftReview} from './settlement-draft-source.js';
const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;
const digest=/^[0-9a-f]{64}$/;
/** Requires BE-21 migrations 078/083/092 in a consolidated candidate.
 * Compare persisted, independently examined aggregate diagnostics in the same read snapshot.
 * This never freezes financial sources or establishes posting authority.
 */
export async function bindSettlementReview(pool:Pick<Pool,'connect'>,versionId:string,previewHash:string,diagnosticId:string,diagnosticHash:string){
 if(!uuid.test(versionId)||!uuid.test(diagnosticId)||!digest.test(previewHash)||!digest.test(diagnosticHash))throw Error('invalid review binding');
 const client=await pool.connect();let broken=false;
 try{
  await client.query('BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY');
  const review=await revalidateSettlementDraftReview(client,versionId,previewHash);
  const {rows}=await client.query<{matched:boolean}>(`
   SELECT (d.evidence_hash=$2 AND d.evidence_hash=encode(sha256(convert_to(d.evidence::text,'UTF8')),'hex')
   AND r.evidence_hash=d.evidence_hash AND r.disposition='examined' AND r.reviewed_by<>d.captured_by
   AND d.listing_id=s.listing_id AND d.listing_version_id=s.listing_version_id AND l.approved_version_id=d.listing_version_id
   AND d.evidence->>'listingVersion'=l.version::text AND d.evidence->>'listingStatus'=l.status
   AND d.evidence->>'financialRuleVersionId'=v.financial_rule_version_id::text AND d.evidence->>'ruleStatus'='approved'
   AND d.evidence->>'capitalCents'=v.capital_cents::text AND d.evidence->>'refundCents'='0'
   AND d.evidence->>'receiptCents'=v.received_sale_cents::text AND d.evidence->>'expenseCents'=v.paid_cost_cents::text
   AND d.evidence->>'escrowCents'=v.escrow_balance_cents::text
   AND d.evidence->>'coverage'='aggregate_diagnostic_only' AND d.evidence->'executionEnabled'='false'::jsonb
   AND d.evidence->'eligibleForApproval'='false'::jsonb
   AND NOT EXISTS(SELECT 1 FROM public.settlement_diagnostic_revisions newer WHERE newer.listing_id=d.listing_id AND newer.revision>d.revision)) matched
   FROM public.settlement_diagnostic_revisions d JOIN public.settlement_diagnostic_reviews r ON r.diagnostic_id=d.id
   JOIN public.settlement_versions v ON v.id=$3 JOIN public.settlements s ON s.id=v.settlement_id
   JOIN public.listings l ON l.id=s.listing_id WHERE d.id=$1`,[diagnosticId,diagnosticHash,versionId]);
  if(rows.length!==1||rows[0].matched!==true)throw Error('diagnostic review mismatch');
  await client.query('COMMIT');
  return {...review,diagnosticId,diagnosticHash,aggregateReviewMatched:true as const,sourceAttested:false as const};
 }catch(e){try{await client.query('ROLLBACK')}catch{broken=true}throw e}finally{client.release(broken)}
}
