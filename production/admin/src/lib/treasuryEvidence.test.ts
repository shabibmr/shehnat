import {expect,it} from 'vitest';
import {assertTreasuryProposal,assertTreasuryActionReceipt,compareRecordedAmounts,assertTreasuryExecutionReadback,protectedBalanceDiagnostic,recordedPrincipalDiagnostic} from './treasuryEvidence';
const id='01900000-0000-7000-8000-000000000001',actor='01900000-0000-7000-8000-000000000002',journal='01900000-0000-7000-8000-000000000003';
it('validates proposal receipt identity and state',()=>{expect(()=>assertTreasuryProposal({id,approvalRequestId:actor,status:'proposed'})).not.toThrow();expect(()=>assertTreasuryProposal({id,approvalRequestId:id,status:'proposed'})).toThrow();});
it('verifies both execution identities and replay flag',()=>{for(const replayed of [true,false])expect(()=>assertTreasuryActionReceipt('execute',id,1,actor,{contributionId:id,journalId:journal,replayed})).not.toThrow();expect(()=>assertTreasuryActionReceipt('execute',id,1,actor,{contributionId:id,journalId:id,replayed:false})).toThrow();});
it('rejects stale decisions, unexpected assignment or cancellation identity',()=>{expect(()=>assertTreasuryActionReceipt('assign',id,1,actor,{status:'proposed',version:2,assigned_to:actor})).not.toThrow();expect(()=>assertTreasuryActionReceipt('assign',id,1,actor,{status:'proposed',version:2,assigned_to:id})).toThrow();expect(()=>assertTreasuryActionReceipt('approve',id,1,actor,{status:'approved',version:1,assigned_to:null})).toThrow();expect(()=>assertTreasuryActionReceipt('cancel',id,1,actor,{id,status:'cancelled',version:1})).not.toThrow();expect(()=>assertTreasuryActionReceipt('cancel',id,1,actor,{id:journal,status:'cancelled',version:1})).toThrow();expect(()=>assertTreasuryActionReceipt('cancel',id,1,actor,{id,status:'cancelled',version:2})).toThrow();});
it('compares signed exact cents without treating missing values as zero',()=>{expect(compareRecordedAmounts('9007199254740993','9007199254740992')).toEqual({state:'different',differenceCents:'1'});expect(compareRecordedAmounts('-10','-10')).toEqual({state:'equal',differenceCents:'0'});expect(compareRecordedAmounts(null,'0')).toEqual({state:'unavailable',differenceCents:null});expect(compareRecordedAmounts('1.5','1')).toEqual({state:'unavailable',differenceCents:null});});

it('binds execution receipt to the same persisted request, amount, approval and journal',()=>{
 const before={id,listingId:actor,version:3,amountCents:'5000'};
 const receipt={contributionId:id,journalId:journal,replayed:false};
 const after={...before,status:'executed',approvalStatus:'approved',remainingCents:'0',treasuryBalanceCents:'0',amountStillMatches:false,hasSufficientBalance:false,executionEnabled:true,contributionId:id,journalId:journal,history:[],hasMore:false,canCancel:false};
 expect(()=>assertTreasuryExecutionReadback(before,receipt,after)).not.toThrow();
 for(const changed of [{id:journal},{listingId:journal},{version:4},{amountCents:'5001'},{status:'approved'},{approvalStatus:'pending'},{contributionId:actor},{journalId:actor}])expect(()=>assertTreasuryExecutionReadback(before,receipt,{...after,...changed})).toThrow();
});

it('flags negative protected balance exactly and distinguishes absent from zero',()=>{
 expect(protectedBalanceDiagnostic('-9007199254740993')).toBe('negative');
 expect(protectedBalanceDiagnostic('0')).toBe('nonnegative');
 expect(protectedBalanceDiagnostic('9007199254740993')).toBe('nonnegative');
 for(const value of [null,undefined,'1.5','NaN'])expect(protectedBalanceDiagnostic(value)).toBe('unavailable');
});
it('checks recorded principal arithmetic with exact cents, not settlement certification',()=>{
 const p={grossContributionCents:'9007199254740993',refundCents:'1',postedSettlementPrincipalCents:'1',outstandingPrincipalCents:'9007199254740991',unmatchedCount:'0'};
 expect(recordedPrincipalDiagnostic(p)).toBe('arithmetically_consistent');
 expect(recordedPrincipalDiagnostic({...p,outstandingPrincipalCents:'9007199254740992'})).toBe('inconsistent');
 expect(recordedPrincipalDiagnostic({...p,refundCents:'9007199254740994'})).toBe('inconsistent');
 expect(recordedPrincipalDiagnostic({...p,unmatchedCount:'1',outstandingPrincipalCents:null})).toBe('unmatched');
 expect(recordedPrincipalDiagnostic({...p,outstandingPrincipalCents:null})).toBe('inconsistent');
 expect(recordedPrincipalDiagnostic({...p,unmatchedCount:'1'})).toBe('inconsistent');
 expect(recordedPrincipalDiagnostic({...p,grossContributionCents:'1',refundCents:'1',postedSettlementPrincipalCents:'1',outstandingPrincipalCents:null})).toBe('inconsistent');
 expect(recordedPrincipalDiagnostic({...p,grossContributionCents:'2',refundCents:'1',postedSettlementPrincipalCents:'1',outstandingPrincipalCents:'0'})).toBe('arithmetically_consistent');
 expect(recordedPrincipalDiagnostic({...p,refundCents:'-1'})).toBe('unavailable');
});
