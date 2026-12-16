import test from 'node:test';import assert from 'node:assert/strict';
import {calculateV11,calculateLateRecoveryV11,planRetainedExpensePaymentV11,planRetainedReleaseV11,planSettlementCorrectionV11,planReserveTransferV11,reviewRelatedPartyV11,planListingClosureV11} from './calculator-v1.1.mjs';
const c=(id,source,capitalCents,partyId)=>({id,source,capitalCents,partyId});
const base={listingId:'listing',receiptsCents:'10050',paidCostCents:'9000',escrowCents:'11050',poolPctMillionths:'600000',contributions:[c('a','investor','6000','investor'),c('b','treasury','4000',null)],expenseLiabilities:[],shareholderTerms:{qualifying:false}};
const review={makerId:'maker',reviewerId:'checker',approvalId:'approval',versionId:'revision'};
test('v1.1 half-up fee and cap; prior calculator is unchanged',()=>{
 const r=calculateV11(base);assert.equal(r.fee,'101');assert.equal(r.executionEnabled,false);
 assert.equal(calculateV11({...base,receiptsCents:'9001',escrowCents:'10001'}).fee,'1');
 assert.equal(calculateV11({...base,receiptsCents:'10049',escrowCents:'11049'}).fee,'100');
});
test('v1.1 signed exact allocation including all capital, zero and exceptional losses',()=>{
 const b={...base,contributions:[c('a','investor','1','a'),c('b','manager','1','b'),c('c','treasury','1',null)],paidCostCents:'2',receiptsCents:'0',escrowCents:'1'};
 assert.deepEqual(calculateV11(b).allocations.map(x=>x.result),['-1','-1','0']);
 const zero=calculateV11({...b,paidCostCents:'3',escrowCents:'0'});assert.equal(zero.zeroDistribution,true);assert.equal(zero.monetaryJournalRequired,false);
 const loss=calculateV11({...b,paidCostCents:'3',escrowCents:'0',expenseLiabilities:[{id:'e',listingId:'listing',approved:true,approvedCents:'1',paidCents:'0'}]});assert.equal(loss.state,'exceptional_loss_review_required');
});
test('v1.1 shareholder floor, reserve remainder, buyer odd cent and no treasury loss sharing',()=>{
 const terms={qualifying:true,shareholderShareBps:'7500',buyerPartyId:'buyer',managerPartyId:'manager'};
 const b={...base,receiptsCents:'105',paidCostCents:'0',escrowCents:'205',poolPctMillionths:'950000',contributions:[c('t','treasury','100',null)],shareholderTerms:terms};
 const x=calculateV11(b);assert.equal(x.treasuryProfit,'99');assert.equal(x.shareholder,'74');assert.equal(x.reserve,'25');assert.equal(x.treasuryPayout,'100');
 const y=calculateV11({...b,receiptsCents:'103',escrowCents:'203'});assert.equal(y.shareholder,'72');
 const z=calculateLateRecoveryV11({originalSettlementId:'s',recoveryEvidenceId:'r',recoveryCents:'5',originalContributions:b.contributions,shareholderTerms:terms,treasuryClassification:{evidenceId:'e',recoveredPrincipalCents:'0',positiveProfitCents:'5'}});
 assert.equal(z.shareholder,'3');assert.deepEqual(z.shareholderBeneficiaries,[{partyId:'buyer',amount:'2'},{partyId:'manager',amount:'1'}]);
 const loss=calculateV11({...b,receiptsCents:'0',paidCostCents:'1',escrowCents:'99'});assert.equal(loss.reserve,'0');assert.equal(loss.treasuryPayout,'99');
});
test('v1.1 late recovery no fee or manager share; only verified treasury profit split',()=>{
 const r=calculateLateRecoveryV11({originalSettlementId:'s',recoveryEvidenceId:'r',recoveryCents:'1001',originalContributions:base.contributions,shareholderTerms:{qualifying:true,shareholderShareBps:'7500',buyerPartyId:'buyer',managerPartyId:null},treasuryClassification:{evidenceId:'classification',recoveredPrincipalCents:'300',positiveProfitCents:'100'}});
 assert.equal(r.fee,'0');assert.equal(r.managerShare,'0');assert.equal(r.treasuryPayout,'300');assert.equal(r.shareholder,'75');assert.equal(r.reserve,'25');
});
test('v1.1 unpaid expense retention and no double deduction',()=>{
 const r=calculateV11({...base,expenseLiabilities:[{id:'e',listingId:'listing',approved:true,approvedCents:'700',paidCents:'200'}]});assert.equal(r.costs,'9500');assert.equal(r.retained,'500');assert.equal(r.distributable,'10550');
 assert.equal(r.participantCreditDestination,'wallet');assert.equal(r.withdrawalRestrictionsRemain,true);
 const p=planRetainedExpensePaymentV11({listingId:'listing',liabilityId:'e',retainedCents:'500',outstandingCents:'500',paymentCents:'300'});assert.equal(p.retainedAfter,'200');assert.equal(p.expenseCostDeduction,'0');
 assert.equal(planRetainedExpensePaymentV11({listingId:'listing',liabilityId:'e',retainedCents:'500',outstandingCents:'500',paymentCents:'501'}).state,'case_specific_approval_required');
 assert.throws(()=>planRetainedReleaseV11({listingId:'listing',settlementId:'s',retainedCents:'500',outstandingCents:'400',releaseCents:'101',review}));
 assert.equal(planRetainedReleaseV11({listingId:'listing',settlementId:'s',retainedCents:'500',outstandingCents:'400',releaseCents:'100',review}).state,'adjustment_allocation_policy_required');
});
test('v1.1 immutable correction plan records recoverable without wallet debit or offset',()=>{
 const x=planSettlementCorrectionV11({originalSettlementId:'s',beneficiaryPartyId:'p',adjustmentId:'a',review,originalPayoutCents:'2000',correctedPayoutCents:'1000',confirmedRecoveredCents:'0',spendableWalletCents:'0'});
 assert.equal(x.recoverable,'1000');assert.equal(x.spendableWallet,'0');assert.equal(x.automaticWalletDebit,'0');assert.equal(x.historicalSettlementChanged,false);
 assert.throws(()=>planSettlementCorrectionV11({originalSettlementId:'s',beneficiaryPartyId:'p',adjustmentId:'a',review:{...review,reviewerId:'maker'},originalPayoutCents:'2000',correctedPayoutCents:'1000',confirmedRecoveredCents:'0',spendableWalletCents:'0'}));
});
test('v1.1 reserve owner approval, related-party documented check, separate closure',()=>{
 assert.throws(()=>planReserveTransferV11({review,reserveBalanceCents:'500',amountCents:'200',ownerApproved:false}));
 assert.equal(planReserveTransferV11({review,reserveBalanceCents:'500',amountCents:'200',ownerApproved:true}).reserveAfter,'300');
 assert.throws(()=>reviewRelatedPartyV11({review,listingVersionId:'v',saleDocumentId:'sale',reason:'Compared'}));
 const r=reviewRelatedPartyV11({review,listingVersionId:'v',saleDocumentId:'sale',marketComparisonDocumentId:'market',reason:'Compared'});assert.equal(r.fixedToleranceApplied,false);assert.equal(r.documentaryShariaVerificationPending,true);
 const close={investorSettlementCompleted:true,retainedCents:'500',outstandingCents:'500',recoverableCents:'0',otherObligationsOpen:false};
 assert.equal(planListingClosureV11(close).fullClosureCandidate,false);assert.equal(planListingClosureV11({...close,retainedCents:'0',outstandingCents:'0'}).fullClosureCandidate,true);
});
