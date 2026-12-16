import {request} from './client';
import {uuid} from './overrun';
const invalid=():never=>{throw Error('Invalid settlement diagnostic evidence');};
const obj=(v:unknown):Record<string,unknown>=>v&&typeof v==='object'&&!Array.isArray(v)?v as Record<string,unknown>:invalid();
const id=(v:unknown):string=>typeof v==='string'&&uuid(v)?v:invalid();
const text=(v:unknown):string=>typeof v==='string'&&v.length>0?v:invalid();
const version=(v:unknown):number=>typeof v==='number'&&Number.isSafeInteger(v)&&v>0&&v<=2147483647?v:invalid();
const cents=(v:unknown):string=>typeof v==='string'&&/^-?[0-9]+$/.test(v)?v:invalid();
const timestamp=(v:unknown):string=>typeof v==='string'&&Number.isFinite(Date.parse(v))?v:invalid();
function nonfinancial(o:Record<string,unknown>){if(o.executionEnabled!==false||o.eligibleForApproval!==false)return invalid();}
export function decodeSettlementDiagnostics(v:unknown,listingId:string,before:number|null){
 const o=obj(v);nonfinancial(o);if(!uuid(listingId)||!Array.isArray(o.items)||o.items.length>50)return invalid();
 let previous=before;const seen=new Set<string>();
 const items=o.items.map(x=>{
  const r=obj(x),e=obj(r.evidence);nonfinancial(e);
  const revision=version(r.revision),diagnosticId=id(r.id),listingVersionId=id(r.listingVersionId),evidenceHash=text(r.evidenceHash),disposition=r.reviewDisposition;
  if(previous!==null&&revision>=previous||seen.has(diagnosticId)||id(e.listingId)!==listingId||id(e.listingVersionId)!==listingVersionId||e.coverage!=='aggregate_diagnostic_only'||! /^[0-9a-f]{64}$/.test(evidenceHash)||disposition!==null&&disposition!=='examined'&&disposition!=='needs_correction')return invalid();
  previous=revision;seen.add(diagnosticId);
  return {id:diagnosticId,revision,listingVersionId,evidenceHash,capturedAt:timestamp(r.capturedAt),reviewDisposition:disposition,listingVersion:version(e.listingVersion),listingStatus:text(e.listingStatus),financialRuleVersionId:id(e.financialRuleVersionId),ruleStatus:text(e.ruleStatus),capitalCents:cents(e.capitalCents),refundCents:cents(e.refundCents),receiptCents:cents(e.receiptCents),expenseCents:cents(e.expenseCents),escrowCents:e.escrowCents===null?null:cents(e.escrowCents)};
 });
 const nextBefore=o.nextBefore===null?null:version(o.nextBefore);
 if(nextBefore!==null&&(items.length!==50||nextBefore!==previous))return invalid();
 return {items,nextBefore};
}
export async function readSettlementDiagnostics(listingId:string,before:number|null){
 if(!uuid(listingId)||before!==null&&version(before)!==before)return invalid();
 const q=new URLSearchParams({limit:'50'});if(before!==null)q.set('before',String(before));
 return decodeSettlementDiagnostics(await request<unknown>('GET',`/api/v1/staff/listings/${listingId}/settlement-diagnostics?`+q),listingId,before);
}
