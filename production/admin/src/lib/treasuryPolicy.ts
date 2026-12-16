import type {TreasuryDetail,TreasuryRequest} from '../api/treasury';
export type TreasuryAction='assign'|'unassign'|'approve'|'reject'|'return'|'execute'|'cancel';
export function treasuryActions(row:TreasuryRequest,d:TreasuryDetail,actor:string):TreasuryAction[]{
 if(row.id!==d.id||row.listing_id!==d.listingId||row.status!==d.status||row.approval_version!==d.version||row.amount_cents!==d.amountCents||d.version===null||!Number.isSafeInteger(d.version)||d.version<1)return [];
 const out:TreasuryAction[]=[];
 if(row.requested_by!==actor&&d.status==='proposed'&&d.approvalStatus==='pending'){
  if(!row.assigned_to)out.push('assign');
  if(row.assigned_to===actor)out.push('unassign','approve','reject','return');
 }
 if(row.requested_by!==actor&&d.status==='approved'&&d.approvalStatus==='approved'&&d.executionEnabled===true&&d.amountStillMatches===true&&d.hasSufficientBalance===true&&!d.journalId&&!d.contributionId)out.push('execute');
 if(d.status==='approved'&&d.approvalStatus==='approved'&&d.canCancel===true&&!d.journalId&&!d.contributionId)out.push('cancel');
 return out;
}

// Confirm the exact command-relevant evidence, excluding unrelated history pagination.
export function treasuryFingerprint(row:TreasuryRequest,d:TreasuryDetail):string {
 return JSON.stringify([row.id,row.listing_id,row.listing_version_id,row.requested_by,row.assigned_to,row.current_step_id,row.status,row.amount_cents,row.approval_version,d.id,d.listingId,d.status,d.approvalStatus,d.version,d.amountCents,d.remainingCents,d.treasuryBalanceCents,d.amountStillMatches,d.hasSufficientBalance,d.executionEnabled,d.contributionId,d.journalId,d.canCancel]);
}
