import {request} from './client';
import {uuid} from './overrun';
import type {paths} from './schema';
const invalid=():never=>{throw Error('Invalid Admin review response');};
const obj=(v:unknown):Record<string,unknown>=>v&&typeof v==='object'&&!Array.isArray(v)?v as Record<string,unknown>:invalid();
const str=(v:unknown):string=>typeof v==='string'?v:invalid();
const id=(v:unknown):string=>typeof v==='string'&&uuid(v)?v:invalid();
const optionalId=(v:unknown)=>v===null?null:id(v);
const optionalText=(v:unknown)=>v===null?null:str(v);
const money=(v:unknown,signed=false):string=>typeof v==='string'&&(signed?/^-?\d+$/:/^\d+$/).test(v)?v:invalid();
const optionalMoney=(v:unknown,signed=false)=>v===null?null:money(v,signed);
const bool=(v:unknown):boolean=>typeof v==='boolean'?v:invalid();
const version=(v:unknown):number=>typeof v==='number'&&Number.isSafeInteger(v)&&v>0&&v<=2147483647?v:invalid();
const date=(v:unknown):string=>typeof v==='string'&&Number.isFinite(Date.parse(v))?v:invalid();
const optionalDate=(v:unknown)=>v===null?null:date(v);
const list=(v:unknown):unknown[]=>Array.isArray(v)&&v.length<=100?v:invalid();
function offsetQuery(offset:number){if(!Number.isSafeInteger(offset)||offset<0||offset>100000)return invalid();return '?offset='+offset;}
export function decodeCancellation(v:unknown,listingId:string){
 const o=obj(v);if(id(o.listingId)!==listingId)return invalid();
 const rr=o.request===null?null:obj(o.request),a=obj(o.actions),r=rr?{id:id(rr.id),version:version(rr.version),listingVersion:version(rr.listingVersion),status:str(rr.status),requestedBy:id(rr.requestedBy),decidedBy:optionalId(rr.decidedBy),reason:str(rr.reason),decisionReason:optionalText(rr.decisionReason),createdAt:date(rr.createdAt),executedAt:optionalDate(rr.executedAt)}:null;
 if(r&&!['proposed','approved','rejected','executed'].includes(r.status))return invalid();
 const actions={propose:bool(a.propose),approve:bool(a.approve),reject:bool(a.reject),execute:bool(a.execute)},executionEnabled=bool(o.executionEnabled),listingVersion=version(o.listingVersion);
 const grossCents=money(o.grossCents),refundedCents=money(o.refundedCents),escrowCents=optionalMoney(o.escrowCents,true),contributionCount=money(o.contributionCount),refundCount=money(o.refundCount),unmatchedCount=money(o.unmatchedCount);
 if(BigInt(refundCount)>BigInt(contributionCount)||BigInt(unmatchedCount)>BigInt(contributionCount)||BigInt(refundedCents)>BigInt(grossCents)||actions.execute&&(!executionEnabled||r?.status!=='approved'||r.listingVersion!==listingVersion||unmatchedCount!=='0'||refundCount!=='0'||escrowCents!==grossCents)||actions.approve&&r?.status!=='proposed'||actions.reject&&r?.status!=='proposed'||actions.propose&&r!==null&&r.status!=='rejected')return invalid();
 const items=list(o.items).map(x=>{const e=obj(x),source=str(e.source),refundId=optionalId(e.refundId),refundCents=optionalMoney(e.refundCents),refundJournalId=optionalId(e.refundJournalId),refundMatched=e.refundMatched===null?null:bool(e.refundMatched);if(!['investor','manager','treasury'].includes(source)||refundId===null&&(refundCents!==null||refundJournalId!==null||refundMatched!==null)||refundId!==null&&(refundCents===null||refundJournalId===null||refundMatched===null))return invalid();return {contributionId:id(e.contributionId),source,sourceAccountId:id(e.sourceAccountId),amountCents:money(e.amountCents),originalJournalId:id(e.originalJournalId),originalMatched:bool(e.originalMatched),refundId,refundCents,refundJournalId,refundMatched};});
 if(new Set(items.map(e=>e.contributionId)).size!==items.length||BigInt(items.length)>BigInt(contributionCount))return invalid();
 return {listingId,listingVersion,listingStatus:str(o.listingStatus),executionEnabled,request:r,grossCents,refundedCents,escrowCents,contributionCount,refundCount,unmatchedCount,actions,items,hasMore:bool(o.hasMore),asOf:date(o.asOf)};
}
export type CancellationReview=ReturnType<typeof decodeCancellation>;
export type CancellationAction=keyof CancellationReview['actions'];
export async function readCancellation(listingId:string,offset:number){if(!uuid(listingId))return invalid();return decodeCancellation(await request<unknown>('GET',`/api/v1/staff/listings/${listingId}/cancellation`+offsetQuery(offset)),listingId);}
export async function readCancellationDiscovery(offset:number){const o=obj(await request<unknown>('GET','/api/v1/staff/cancellations'+offsetQuery(offset)));return {items:list(o.items).map(x=>{const e=obj(x);return {listingId:id(e.listingId),listingNumber:str(e.listingNumber),listingName:str(e.listingName),listingStatus:str(e.listingStatus),requestStatus:optionalText(e.requestStatus)};}),hasMore:bool(o.hasMore)};}
export function cancellationFingerprint(review:CancellationReview){const {asOf,...rest}=review;return JSON.stringify(rest);}
type Command=paths['/api/v1/staff/listings/{id}/cancellation']['post']['requestBody']['content']['application/json'];
export async function submitCancellation(review:CancellationReview,action:CancellationAction,reason:string){
 if(!review.actions[action]||!uuid(review.listingId)||!reason||reason!==reason.trim()||reason.length>1000||action!=='propose'&&!review.request)return invalid();
 const body:Command={action,version:action==='propose'?review.listingVersion:review.request!.version,reason,...(action==='propose'?{}:{requestId:review.request!.id})};
 const o=obj(await request<unknown>('POST',`/api/v1/staff/listings/${review.listingId}/cancellation`,body));
 const expected=action==='propose'?'proposed':action==='approve'?'approved':action==='reject'?'rejected':'executed';
 const result={id:id(o.id),status:str(o.status),version:version(o.version),replayed:bool(o.replayed)};
 if(result.status!==expected||result.version!==(action==='propose'?1:body.version+1)||action!=='propose'&&result.id!==body.requestId)return invalid();return result;
}
export function decodeExposure(v:unknown){
 const o=obj(v);if(o.coverage!=='recorded_principal_only_not_certified')return invalid();
 const grossContributionCents=money(o.grossContributionCents),refundCents=money(o.refundCents),postedSettlementPrincipalCents=money(o.postedSettlementPrincipalCents),outstandingPrincipalCents=optionalMoney(o.outstandingPrincipalCents),unmatchedCount=money(o.unmatchedCount);
 if(outstandingPrincipalCents!==null&&(unmatchedCount!=='0'||BigInt(outstandingPrincipalCents)!==BigInt(grossContributionCents)-BigInt(refundCents)-BigInt(postedSettlementPrincipalCents)))return invalid();
 return {grossContributionCents,refundCents,postedSettlementPrincipalCents,outstandingPrincipalCents,unmatchedCount,treasuryBalanceCents:optionalMoney(o.treasuryBalanceCents,true),reserveBalanceCents:optionalMoney(o.reserveBalanceCents,true),asOf:date(o.asOf)};
}
export async function readExposure(){return decodeExposure(await request<unknown>('GET','/api/v1/staff/reports/treasury-exposure'));}
export function decodeOverdue(v:unknown){const o=obj(v);if(o.basis!=='server_effective_schedule')return invalid();const items=list(o.items).map(x=>{const e=obj(x),listingLate=bool(e.listingLate),lateStepCount=money(e.lateStepCount),listingExpectedAt=optionalDate(e.listingExpectedAt),earliestLateStepAt=optionalDate(e.earliestLateStepAt);if(!listingLate&&lateStepCount==='0'||listingLate&&!listingExpectedAt||(lateStepCount==='0')!==(earliestLateStepAt===null))return invalid();return {listingId:id(e.listingId),listingName:str(e.listingName),shipmentId:id(e.shipmentId),shipmentName:str(e.shipmentName),listingLate,lateStepCount,listingExpectedAt,earliestLateStepAt};});if(new Set(items.map(x=>x.shipmentId)).size!==items.length)return invalid();return {items,hasMore:bool(o.hasMore),asOf:date(o.asOf)};}
export async function readOperationsOverdue(offset:number){return decodeOverdue(await request<unknown>('GET','/api/v1/staff/reports/operations-overdue'+offsetQuery(offset)));}
