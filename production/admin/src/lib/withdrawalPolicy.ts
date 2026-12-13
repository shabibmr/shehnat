import type {treasury} from '../api/treasury';
type Withdrawal=Awaited<ReturnType<typeof treasury.withdrawals>>['items'][number];
export type WithdrawalAction='finance_approve'|'owner_approve'|'reject';
export function withdrawalFingerprint(row:Withdrawal):string {
 return JSON.stringify([row.id,row.party_id,row.amount_cents,row.bank_name_snapshot,row.bank_last_four_snapshot,row.status,row.version,row.hold_status,row.finance_approved_by,row.owner_approved_by,row.created_at]);
}
// Server role and current bank eligibility remain authoritative. This projection
// cannot prove the actor's actual role or the underlying beneficiary version.
export function withdrawalActions(row:Withdrawal,actor:string):WithdrawalAction[] {
 if(!/^[1-9][0-9]{0,9}$/.test(row.amount_cents)||BigInt(row.amount_cents)>1000000000n||!Number.isSafeInteger(row.version)||row.version<1||row.hold_status!=='held')return [];
 if(row.status==='pending'&&!row.finance_approved_by&&!row.owner_approved_by)return ['finance_approve','reject'];
 if(row.status==='review'&&BigInt(row.amount_cents)>=1000000n&&row.finance_approved_by&&!row.owner_approved_by)return row.finance_approved_by===actor?['reject']:['owner_approve','reject'];
 if(row.status==='approved'&&row.finance_approved_by&&(BigInt(row.amount_cents)<1000000n||(row.owner_approved_by&&row.owner_approved_by!==row.finance_approved_by)))return ['reject'];
 return [];
}
export function assertWithdrawalReceipt(row:Withdrawal,action:WithdrawalAction,receipt:unknown):void {
 const expected=action==='reject'?'rejected':action==='owner_approve'?'approved':BigInt(row.amount_cents)>=1000000n?'review':'approved';
 if(!receipt||typeof receipt!=='object'||!('id' in receipt)||!('version' in receipt)||!('status' in receipt)||receipt.id!==row.id||receipt.version!==row.version+1||receipt.status!==expected)throw Error('Withdrawal decision receipt could not be verified. Refresh the server queue before reviewing again.');
}
