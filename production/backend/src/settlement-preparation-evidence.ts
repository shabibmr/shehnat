import type {Pool,PoolClient} from 'pg';
import {readSettlementSnapshotInTransaction} from './settlement-snapshot.js';
const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;
const hash=/^[0-9a-f]{64}$/;
type DiagnosticReceipt={id:string;revision:number;evidenceHash:string;executionEnabled:false;eligibleForApproval:false};
type ReviewDisposition='examined'|'needs_correction';
async function transaction<T>(pool:Pick<Pool,'connect'>,work:(client:PoolClient)=>Promise<T>){
 const c=await pool.connect();let broken=false,committing=false;
 try{
  await c.query('BEGIN ISOLATION LEVEL REPEATABLE READ');
  const result=await work(c);
  committing=true;
  if((await c.query('COMMIT')).command!=='COMMIT')throw Error('preparation transaction did not commit');
  return result;
 }catch(e){if(committing)broken=true;try{await c.query('ROLLBACK')}catch{broken=true}throw e}finally{c.release(broken)}
}
/** Operator-only: persist a database-derived detailed diagnostic and existing aggregate
 * revision together. No caller-supplied source data, financial proposal or writer freeze. */
export async function capturePreparationEvidence(pool:Pick<Pool,'connect'>,actorId:string,listingId:string,expectedRevision:number){
 if(!uuid.test(actorId)||!uuid.test(listingId)||!Number.isSafeInteger(expectedRevision)||expectedRevision<0||expectedRevision>=2147483647)throw Error('invalid preparation identity');
 return transaction(pool,async c=>{
  const {rows}=await c.query<{result:DiagnosticReceipt}>('SELECT public.capture_settlement_diagnostic($1,$2,$3) result',[actorId,listingId,expectedRevision]);
  const d=rows[0]?.result;
  if(rows.length!==1||!d||!uuid.test(d.id)||!hash.test(d.evidenceHash)||d.revision!==expectedRevision+1||d.executionEnabled!==false||d.eligibleForApproval!==false)throw Error('invalid diagnostic receipt');
  const evidence=await readSettlementSnapshotInTransaction(c,listingId);
  const bytes=JSON.stringify(evidence);
  if(Buffer.byteLength(bytes,'utf8')>16777216)throw Error('preparation evidence exceeds capacity');
  const {rows:saved}=await c.query<{evidence_hash:string}>(`INSERT INTO public.settlement_preparation_evidence
  (diagnostic_id,diagnostic_hash,listing_id,listing_version_id,source_hash,evidence,evidence_hash)
  VALUES($1,$2,$3,$4,$5,$6::jsonb,encode(sha256(convert_to(($6::jsonb)::text,'UTF8')),'hex')) RETURNING evidence_hash`,
  [d.id,d.evidenceHash,listingId,evidence.snapshot.listing.approved_version_id,evidence.inputHash,bytes]);
  if(saved.length!==1||!hash.test(saved[0].evidence_hash))throw Error('invalid preparation receipt');
  const {rows:liabilities}=await c.query<{result:{diagnosticId:string;liabilityHash:string;executionEnabled:false;retentionEnforced:false}}>('SELECT public.capture_settlement_expense_liability_evidence($1,$2,$3) result',[actorId,d.id,saved[0].evidence_hash]);
  const liability=liabilities[0]?.result;
  if(liabilities.length!==1||!liability||liability.diagnosticId!==d.id||!hash.test(liability.liabilityHash)||liability.executionEnabled!==false||liability.retentionEnforced!==false)throw Error('invalid liability evidence receipt');
  return {diagnosticId:d.id,revision:d.revision,diagnosticHash:d.evidenceHash,evidenceHash:saved[0].evidence_hash,liabilityHash:liability.liabilityHash,sourceHash:evidence.inputHash,blockers:evidence.blockers,sourceFrozen:false as const,executionEnabled:false as const,eligibleForApproval:false as const};
 });
}
/** Independent nonfinancial examination of the current detailed evidence revision.
 * Listing share lock serializes with diagnostic capture; it does NOT freeze all financial writers.
 * An examined result is not approval or permission to post. */
export async function reviewPreparationEvidence(pool:Pick<Pool,'connect'>,actorId:string,diagnosticId:string,evidenceHash:string,disposition:ReviewDisposition,reason:string){
 if(!uuid.test(actorId)||!uuid.test(diagnosticId)||!hash.test(evidenceHash)||!['examined','needs_correction'].includes(disposition)||typeof reason!=='string'||reason.trim().length<1||reason.trim().length>1000)throw Error('invalid preparation review');
 return transaction(pool,async c=>{
  await c.query('SELECT public.treasury_require_permission($1)',[actorId]);
  const {rows}=await c.query<{listing_id:string;captured_by:string;evidence_hash:string;source_hash:string;latest:boolean;digest_valid:boolean}>(`SELECT p.listing_id,d.captured_by,p.evidence_hash,p.source_hash,
   p.evidence_hash=encode(sha256(convert_to(p.evidence::text,'UTF8')),'hex') digest_valid,
   NOT EXISTS(SELECT 1 FROM public.settlement_diagnostic_revisions n WHERE n.listing_id=d.listing_id AND n.revision>d.revision) latest
   FROM public.settlement_preparation_evidence p JOIN public.settlement_diagnostic_revisions d ON d.id=p.diagnostic_id
   JOIN public.listings l ON l.id=p.listing_id WHERE p.diagnostic_id=$1 FOR SHARE OF l`,[diagnosticId]);
  const d=rows[0];
  if(rows.length!==1||!d||d.evidence_hash!==evidenceHash||d.digest_valid!==true||d.latest!==true)throw Error('stale preparation evidence');
  if(d.captured_by===actorId)throw Error('independent reviewer required');
  const current=await readSettlementSnapshotInTransaction(c,d.listing_id);
  if(current.inputHash!==d.source_hash)throw Error('settlement source snapshot changed');
  // Existing pre-154 records remain historical aggregate/detailed diagnostics.
  // New evidence is independently revalidated, without asserting protected cash or posting permission.
  const {rows:liabilities}=await c.query<{matched:boolean}>(`SELECT e.evidence_hash=encode(sha256(convert_to(public.settlement_expense_liability_snapshot(p.listing_id,p.listing_version_id)::text,'UTF8')),'hex') matched
   FROM public.settlement_expense_liability_evidence e JOIN public.settlement_preparation_evidence p ON p.diagnostic_id=e.diagnostic_id
   WHERE e.diagnostic_id=$1`,[diagnosticId]);
  if(liabilities.length>1||(liabilities.length===1&&liabilities[0].matched!==true))throw Error('settlement liability evidence changed');
  await c.query(`INSERT INTO public.settlement_preparation_evidence_reviews(diagnostic_id,evidence_hash,reviewed_by,disposition,reason)
   VALUES($1,$2,$3,$4,$5) ON CONFLICT(diagnostic_id) DO NOTHING`,[diagnosticId,evidenceHash,actorId,disposition,reason.trim()]);
  const {rows:reviews}=await c.query<{reviewed_by:string;disposition:string;reason:string;evidence_hash:string;reviewed_at:string}>(`SELECT reviewed_by,disposition,reason,evidence_hash,reviewed_at::text FROM public.settlement_preparation_evidence_reviews WHERE diagnostic_id=$1`,[diagnosticId]);
  const saved=reviews[0];
  if(reviews.length!==1||!saved||saved.reviewed_by!==actorId||saved.disposition!==disposition||saved.reason!==reason.trim()||saved.evidence_hash!==evidenceHash)throw Error('preparation already reviewed');
  return {diagnosticId,evidenceHash,disposition,reviewedAt:saved.reviewed_at,sourceFrozen:false as const,executionEnabled:false as const,eligibleForApproval:false as const};
 });
}

/** The listing lock is acquired before reading live inputs, and no child-row
 * or ledger locks are added to the mixed-order financial writer graph. */
async function verifyV11Source(c:PoolClient,diagnosticId:string){
 const {rows}=await c.query<{listing_id:string;source_hash:string}>(`SELECT p.listing_id,p.source_hash FROM public.settlement_preparation_evidence p
 JOIN public.listings l ON l.id=p.listing_id WHERE p.diagnostic_id=$1 FOR UPDATE OF l`,[diagnosticId]);
 if(rows.length!==1)throw Error('preparation not found');
 const current=await readSettlementSnapshotInTransaction(c,rows[0].listing_id);
 if(current.inputHash!==rows[0].source_hash)throw Error('settlement source snapshot changed');
}
export async function captureV11AllocationCandidate(pool:Pick<Pool,'connect'>,actorId:string,diagnosticId:string,preparationHash:string,liabilityHash:string){
 if(!uuid.test(actorId)||!uuid.test(diagnosticId)||!hash.test(preparationHash)||!hash.test(liabilityHash))throw Error('invalid allocation candidate identity');
 return transaction(pool,async c=>{
  await verifyV11Source(c,diagnosticId);
  const {rows}=await c.query('SELECT public.capture_settlement_v11_candidate($1,$2,$3,$4) result',[actorId,diagnosticId,preparationHash,liabilityHash]);
  const result=rows[0]?.result;
  if(rows.length!==1||result?.diagnosticId!==diagnosticId||!hash.test(result.candidateHash)||result.executionEnabled!==false||result.eligibleForApproval!==false)throw Error('invalid allocation candidate receipt');
  return result;
 });
}
export async function reviewV11AllocationCandidate(pool:Pick<Pool,'connect'>,actorId:string,diagnosticId:string,candidateHash:string,disposition:'calculation_checked'|'return_for_correction',reason:string){
 if(!uuid.test(actorId)||!uuid.test(diagnosticId)||!hash.test(candidateHash)||!['calculation_checked','return_for_correction'].includes(disposition)||typeof reason!=='string'||reason.trim().length<1||reason.trim().length>1000)throw Error('invalid allocation candidate review');
 return transaction(pool,async c=>{
  await verifyV11Source(c,diagnosticId);
  const {rows}=await c.query('SELECT public.review_settlement_v11_candidate($1,$2,$3,$4,$5) result',[actorId,diagnosticId,candidateHash,disposition,reason.trim()]);
  const result=rows[0]?.result;
  if(rows.length!==1||result?.diagnosticId!==diagnosticId||result.candidateHash!==candidateHash||result.disposition!==disposition||result.financialApproval!==false||result.executionEnabled!==false||result.eligibleForApproval!==false)throw Error('invalid allocation review receipt');
  return result;
 });
}

/** Operator-only typed financial decision. The database reconstructs source
 * rows independently and persists a hash-bound decision. No state transition,
 * runtime grant, source freeze or posting authorization is exposed. */
export async function decideV11GeneralSettlement(pool:Pick<Pool,'connect'>,actorId:string,diagnosticId:string,candidateHash:string,decision:'approve_settlement'|'return_for_correction',reason:string){
 if(!uuid.test(actorId)||!uuid.test(diagnosticId)||!hash.test(candidateHash)||!['approve_settlement','return_for_correction'].includes(decision)||typeof reason!=='string'||reason.trim().length<1||reason.trim().length>1000)throw Error('invalid settlement financial decision');
 return transaction(pool,async c=>{
  await verifyV11Source(c,diagnosticId);
  const {rows}=await c.query('SELECT public.decide_v11_general_settlement($1,$2,$3,$4,$5) result',[actorId,diagnosticId,candidateHash,decision,reason.trim()]);
  const result=rows[0]?.result;
  if(rows.length!==1||result?.diagnosticId!==diagnosticId||result.candidateHash!==candidateHash||!hash.test(result.planHash)||result.decision!==decision||result.financialApproval!==(decision==='approve_settlement')||result.postingAuthorized!==false||result.sourceFrozen!==false||result.executionEnabled!==false||result.settlementStateChanged!==false)throw Error('invalid settlement financial decision receipt');
  return result;
 });
}
