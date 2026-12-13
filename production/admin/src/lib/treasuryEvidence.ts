import type {TreasuryAction} from './treasuryPolicy';
import type {TreasuryDetail} from '../api/treasury';
import {uuid} from '../api/overrun';
const isId=(v:unknown):v is string=>typeof v==='string'&&uuid(v);
function record(value:unknown):Record<string,unknown>{if(!value||typeof value!=='object'||Array.isArray(value))throw Error('Treasury receipt unavailable; refresh server evidence before any further action.');return value as Record<string,unknown>;}
function requireReceipt(ok:boolean):void{if(!ok)throw Error('Treasury receipt could not be verified; refresh server evidence before any further action.');}
export function assertTreasuryProposal(value:unknown){const r=record(value);requireReceipt(isId(r.id)&&isId(r.approvalRequestId)&&r.id!==r.approvalRequestId&&r.status==='proposed');}
export function assertTreasuryActionReceipt(action:TreasuryAction,id:string,version:number,actor:string,value:unknown){
 const r=record(value);
 if(action==='execute'){requireReceipt(isId(r.contributionId)&&isId(r.journalId)&&r.contributionId!==r.journalId&&typeof r.replayed==='boolean');return;}
 if(action==='cancel'){requireReceipt(r.id===id&&r.status==='cancelled'&&r.version===version);return;}
 const allowed=action==='approve'?['proposed','approved']:action==='reject'||action==='return'?['rejected']:['proposed'];
 requireReceipt(r.version===version+1&&typeof r.status==='string'&&allowed.includes(r.status)&&(r.assigned_to===null||isId(r.assigned_to)));
 if(action==='assign')requireReceipt(r.assigned_to===actor);
 if(action==='unassign')requireReceipt(r.assigned_to===null);
}
// Independent snapshots can differ legitimately. These are comparison hints only.
export function compareRecordedAmounts(left:string|null|undefined,right:string|null|undefined){
 if(left==null||right==null||! /^-?\d+$/.test(left)||! /^-?\d+$/.test(right))return {state:'unavailable' as const,differenceCents:null};
 const difference=BigInt(left)-BigInt(right);
 return {state:difference===0n?'equal' as const:'different' as const,differenceCents:difference.toString()};
}

// Readback of the committed domain record, not a second execution request.
// The existing command retains the approval version on successful execution.
export function assertTreasuryExecutionReadback(before:Pick<TreasuryDetail,'id'|'listingId'|'version'|'amountCents'>,value:unknown,after:TreasuryDetail){
 const r=record(value);
 assertTreasuryActionReceipt('execute',before.id,before.version??0,'',r);
 requireReceipt(after.id===before.id&&after.listingId===before.listingId&&after.version===before.version&&after.amountCents===before.amountCents&&after.status==='executed'&&after.approvalStatus==='approved'&&after.contributionId===r.contributionId&&after.journalId===r.journalId);
}

// The signed-transfer ledger permits negative balances only for external clearing.
// These checks concern one reported protected balance, never the complete ledger.
export function protectedBalanceDiagnostic(value:string|null|undefined){
 if(value==null||! /^-?\d+$/.test(value))return 'unavailable' as const;
 return BigInt(value)<0n?'negative' as const:'nonnegative' as const;
}
export function recordedPrincipalDiagnostic(evidence:{grossContributionCents:string;refundCents:string;postedSettlementPrincipalCents:string;outstandingPrincipalCents:string|null;unmatchedCount:string}){
 const {grossContributionCents:g,refundCents:r,postedSettlementPrincipalCents:s,outstandingPrincipalCents:o,unmatchedCount:u}=evidence;
 if(![g,r,s,u].every(v=>/^\d+$/.test(v)))return 'unavailable' as const;
 if(BigInt(u)!==0n)return o===null?'unmatched' as const:'inconsistent' as const;
 const expected=BigInt(g)-BigInt(r)-BigInt(s);
 if(expected<0n)return 'inconsistent' as const;
 // Migration 145 must provide a value when all evidence matches and net is nonnegative.
 if(o===null)return 'inconsistent' as const;
 if(!/^\d+$/.test(o))return 'unavailable' as const;
 return BigInt(o)===expected?'arithmetically_consistent' as const:'inconsistent' as const;
}
