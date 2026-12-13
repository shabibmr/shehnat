import type {TreasuryDetail,TreasuryRequest} from '../api/treasury';
import type {TreasuryAction} from './treasuryPolicy';
import {uuid} from '../api/overrun';
import {isDraftOwner} from './draftStorage';
const actions:readonly TreasuryAction[]=['assign','unassign','approve','reject','return','execute','cancel'];
const isId=(x:unknown):x is string=>typeof x==='string'&&uuid(x);
export type TreasuryIntent={actor:string;id:string;listingId:string;approvalId:string;version:number;amountCents:string;action:TreasuryAction;reason:string;priorHistoryIds:string[]};
export function makeTreasuryIntent(row:TreasuryRequest,d:TreasuryDetail,actor:string,action:TreasuryAction,reason:string):TreasuryIntent{
 if(d.version===null||!row.approval_request_id)throw Error('Approval identity unavailable');
 return {actor,id:d.id,listingId:d.listingId,approvalId:row.approval_request_id,version:d.version,amountCents:d.amountCents,action,reason:reason.trim(),priorHistoryIds:d.history.map(h=>h.id)};
}
export function restoreTreasuryIntent(storage:Pick<Storage,'getItem'>,key:string,actor:string,id:string):{intent:TreasuryIntent|null;invalid:boolean}{
 try{
  if(!isDraftOwner(storage as Storage,actor))return {intent:null,invalid:true};
  const raw=storage.getItem(key);if(raw===null)return {intent:null,invalid:false};
  const x=JSON.parse(raw) as TreasuryIntent;
  if(!x||x.actor!==actor||x.id!==id||![x.actor,x.id,x.listingId,x.approvalId].every(isId)||!Number.isSafeInteger(x.version)||x.version<1||typeof x.amountCents!=='string'||! /^(?:[1-9][0-9]*)$/.test(x.amountCents)||!actions.includes(x.action)||typeof x.reason!=='string'||x.reason.length>1000||!Array.isArray(x.priorHistoryIds)||x.priorHistoryIds.length>100||!x.priorHistoryIds.every(isId))return {intent:null,invalid:true};
  return {intent:x,invalid:false};
 }catch{return {intent:null,invalid:true};}
}
// Observe the exact persisted domain outcome; never infer non-execution from a missing record.
// Execution/cancellation read models do not expose the executing actor; a terminal outcome
// reconciles the request, not attribution of the original HTTP attempt.
export function observedTreasuryOutcome(i:TreasuryIntent,row:TreasuryRequest,d:TreasuryDetail):boolean{
 if(row.id!==i.id||d.id!==i.id||row.listing_id!==i.listingId||d.listingId!==i.listingId||row.approval_request_id!==i.approvalId||row.amount_cents!==i.amountCents||d.amountCents!==i.amountCents||row.status!==d.status||row.approval_version!==d.version)return false;
 if(i.action==='execute')return d.version===i.version&&d.status==='executed'&&d.approvalStatus==='approved'&&isId(d.contributionId)&&isId(d.journalId)&&d.contributionId!==d.journalId;
 if(i.action==='cancel')return d.version===i.version&&d.status==='cancelled'&&d.approvalStatus==='approved'&&d.contributionId===null&&d.journalId===null;
 if(d.version!==i.version+1||d.contributionId!==null||d.journalId!==null)return false;
 if(i.action==='assign'||i.action==='unassign'){
  if(d.status!=='proposed'||d.approvalStatus!=='pending'||row.assigned_to!==(i.action==='assign'?i.actor:null))return false;
 }else if(i.action==='approve'){
  if(!(d.status==='proposed'&&d.approvalStatus==='pending'||d.status==='approved'&&d.approvalStatus==='approved'))return false;
 }else if(d.status!=='rejected'||d.approvalStatus!==(i.action==='return'?'returned':'rejected'))return false;
 return d.history.some(h=>!i.priorHistoryIds.includes(h.id)&&h.actor_id===i.actor&&h.action===i.action&&(h.reason??'')===i.reason&&h.assignee_id===(i.action==='assign'?i.actor:null));
}
