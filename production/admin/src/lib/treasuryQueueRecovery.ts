import type {treasury,TreasuryRequest} from '../api/treasury';
import type {WithdrawalAction} from './withdrawalPolicy';
import {uuid} from '../api/overrun';
export type Withdrawal=Awaited<ReturnType<typeof treasury.withdrawals>>['items'][number];
export type ProposalIntent={kind:'proposal';actor:string;listingId:string;amountCents:string;reason:string;priorIds:string[];latestCreatedAt:number|null};
export type WithdrawalIntent={kind:'withdrawal';actor:string;id:string;partyId:string;amountCents:string;version:number;action:WithdrawalAction;finance:string|null;owner:string|null;offset:number};
export type QueueIntent=ProposalIntent|WithdrawalIntent;
const isId=(x:unknown):x is string=>typeof x==='string'&&uuid(x);
const validAmount=(x:unknown):x is string=>typeof x==='string'&&/^[1-9][0-9]{0,9}$/.test(x)&&BigInt(x)<=1000000000n;
export function makeProposalIntent(actor:string,listingId:string,amountCents:string,reason:string,rows:TreasuryRequest[]):ProposalIntent{
 const times=rows.map(r=>Date.parse(r.created_at));
 if(rows.length>100||times.some(t=>!Number.isFinite(t))||rows.some(r=>!isId(r.id))||new Set(rows.map(r=>r.id)).size!==rows.length)throw Error('Proposal baseline evidence unavailable');
 return {kind:'proposal',actor,listingId,amountCents,reason:reason.trim(),priorIds:rows.map(r=>r.id),latestCreatedAt:times.length?Math.max(...times):null};
}
export function makeWithdrawalIntent(actor:string,row:Withdrawal,action:WithdrawalAction,offset:number):WithdrawalIntent{
 return {kind:'withdrawal',actor,id:row.id,partyId:row.party_id,amountCents:row.amount_cents,version:row.version,action,finance:row.finance_approved_by,owner:row.owner_approved_by,offset};
}
export function decodeQueueIntent(raw:string,actor:string):QueueIntent{
 const i=JSON.parse(raw) as QueueIntent;
 if(!i||i.actor!==actor||!isId(i.actor)||!validAmount(i.amountCents))throw Error('Invalid saved Treasury queue command');
 if(i.kind==='proposal'){
  if(!isId(i.listingId)||typeof i.reason!=='string'||!i.reason.trim()||i.reason.length>1000||!Array.isArray(i.priorIds)||i.priorIds.length>100||!i.priorIds.every(isId)||new Set(i.priorIds).size!==i.priorIds.length||!(i.latestCreatedAt===null?i.priorIds.length===0:Number.isFinite(i.latestCreatedAt)&&i.priorIds.length>0))throw Error('Invalid saved proposal');
 }else if(i.kind==='withdrawal'){
  if(!isId(i.id)||!isId(i.partyId)||!Number.isSafeInteger(i.version)||i.version<1||!['finance_approve','owner_approve','reject'].includes(i.action)||!(i.finance===null||isId(i.finance))||!(i.owner===null||isId(i.owner))||!Number.isInteger(i.offset)||i.offset<0||i.offset>100000)throw Error('Invalid saved withdrawal');
 }else throw Error('Unknown command');
 return i;
}
// A unique new immutable row is observable evidence, not an HTTP idempotency receipt.
export function observedProposal(i:ProposalIntent,rows:TreasuryRequest[]):TreasuryRequest|null{
 const matches=rows.filter(r=>isId(r.id)&&isId(r.approval_request_id)&&r.id!==r.approval_request_id&&!i.priorIds.includes(r.id)&&r.listing_id===i.listingId&&r.requested_by===i.actor&&r.amount_cents===i.amountCents&&r.reason===i.reason&&r.request_type==='overdue_fill'&&Number.isFinite(Date.parse(r.created_at))&&(i.latestCreatedAt===null||Date.parse(r.created_at)>i.latestCreatedAt));
 const match=matches.length===1?matches[0]:undefined;
 return match?uniqueQueueRow(rows,match.id):null;
}
export function observedWithdrawal(i:WithdrawalIntent,r:Withdrawal):boolean{
 if(r.id!==i.id||r.party_id!==i.partyId||r.amount_cents!==i.amountCents||r.version!==i.version+1)return false;
 if(i.action==='finance_approve')return i.finance===null&&i.owner===null&&r.finance_approved_by===i.actor&&r.owner_approved_by===null&&r.hold_status==='held'&&r.status===(BigInt(i.amountCents)>=1000000n?'review':'approved');
 if(i.action==='owner_approve')return i.finance!==null&&i.finance!==i.actor&&i.owner===null&&r.finance_approved_by===i.finance&&r.owner_approved_by===i.actor&&r.hold_status==='held'&&r.status==='approved';
 return r.status==='rejected'&&r.hold_status==='released'&&r.finance_approved_by===i.finance&&r.owner_approved_by===i.owner;
}

 // A bounded queue read must identify exactly one row; duplicate identities
 // cannot authorize a command or reconcile an ambiguous result.
export function uniqueQueueRow<T extends {id:string}>(rows:readonly T[],id:string):T|null {
 const matches=rows.filter(row=>row.id===id);
 return matches.length===1?(matches[0]??null):null;
}

// A success response alone must not clear a durable intent. Match it to a fresh
// committed queue observation; absence or an advanced state remains unresolved.
export function assertProposalReadback(i:ProposalIntent,receipt:unknown,rows:TreasuryRequest[]):void {
 const observed=observedProposal(i,rows);
 if(!receipt||typeof receipt!=='object'||!('id' in receipt)||!('approvalRequestId' in receipt)||!('status' in receipt)||!observed||receipt.id!==observed.id||receipt.approvalRequestId!==observed.approval_request_id||receipt.status!=='proposed')throw Error('Committed proposal outcome could not be verified; keep attempt unresolved');
}
export function assertWithdrawalReadback(i:WithdrawalIntent,rows:Withdrawal[]):void {
 const observed=uniqueQueueRow(rows,i.id);
 if(!observed||!observedWithdrawal(i,observed))throw Error('Committed withdrawal outcome could not be verified; keep attempt unresolved');
}
