// SHEHNAT-FBR-001 v1.1, owner-confirmed rules, 2026-12-14.
// Reference plans only. Never authorizes a journal, financial rule publication or execution.
import {allocate} from './calculator.mjs';
import {createHash} from 'node:crypto';
const max=9223372036854775807n;
const cents=(v,n='amount')=>{if(typeof v!=='string'||!/^(0|[1-9][0-9]{0,18})$/.test(v)||BigInt(v)>max)throw Error('invalid '+n);return BigInt(v)};
const sum=xs=>xs.reduce((a,b)=>a+b,0n);
const id=v=>{if(typeof v!=='string'||!v.trim()||v.length>200)throw Error('invalid identity');return v};
const json=v=>JSON.parse(JSON.stringify(v,(_,x)=>typeof x==='bigint'?x.toString():x));
const result=(kind,fields)=>({policy:'SHEHNAT-FBR-001-v1.1',kind,...json(fields),executionEnabled:false,eligibleForApproval:false});
const bound=(v)=>{if(v<0n||v>max)throw Error('amount overflow');return v};
function contributors(rows){
 if(!Array.isArray(rows)||!rows.length||rows.length>10000)throw Error('invalid contributions');
 const seen=new Set();return rows.map(r=>{const k=id(r.id),capital=cents(r.capitalCents,'capital');
 if(seen.has(k)||capital===0n||!['investor','manager','treasury'].includes(r.source))throw Error('invalid contribution');seen.add(k);
 if(r.source==='treasury'?r.partyId!==null:typeof r.partyId!=='string'||!r.partyId.trim())throw Error('invalid contribution beneficiary');
 return {id:k,source:r.source,partyId:r.partyId,capital};
 }).sort((a,b)=>a.id<b.id?-1:a.id>b.id?1:0)
}
function splitTreasury(profit,terms){
 if(!terms||terms.qualifying===false)return {shareholder:0n,reserve:0n,beneficiaries:[]};
 if(terms.qualifying!==true)throw Error('invalid shareholder classification');
 const bps=cents(terms.shareholderShareBps,'pinned shareholder share');
 if(bps>10000n)throw Error('invalid shareholder share');
 const buyer=terms.buyerPartyId===null?null:id(terms.buyerPartyId),manager=terms.managerPartyId===null?null:id(terms.managerPartyId);
 if(!buyer&&!manager)throw Error('missing shareholder beneficiary');
 if(profit<=0n)return {shareholder:0n,reserve:0n,beneficiaries:[]};
 const shareholder=profit*bps/10000n,reserve=profit-shareholder;
 const beneficiaries=buyer&&manager&&buyer!==manager?[{partyId:buyer,amount:shareholder-shareholder/2n},{partyId:manager,amount:shareholder/2n}]:[{partyId:buyer??manager,amount:shareholder}];
 return {shareholder,reserve,beneficiaries:beneficiaries.filter(x=>x.amount>0n)};
}
function independent(evidence){
 if(!evidence||id(evidence.makerId)===id(evidence.reviewerId)||!id(evidence.approvalId)||!id(evidence.versionId))throw Error('independent version-bound review evidence required');
 return {makerId:evidence.makerId,reviewerId:evidence.reviewerId,approvalId:evidence.approvalId,versionId:evidence.versionId};
}
function obligations(rows,listingId){
 if(!Array.isArray(rows)||rows.length>10000)throw Error('invalid expense liabilities');
 const seen=new Set();return rows.map(x=>{
  const k=id(x.id);if(seen.has(k)||x.listingId!==listingId||x.approved!==true)throw Error('invalid approved listing liability');seen.add(k);
  const approved=cents(x.approvedCents),paid=cents(x.paidCents);
  if(approved===0n||paid>approved)throw Error('invalid liability balance');
  return {id:k,approved,paid,outstanding:approved-paid};
 }).sort((a,b)=>a.id<b.id?-1:a.id>b.id?1:0);
}
/** V1.1 calculation is separate from historical v1.0. Paid expense total includes
 * paid portions of listed liabilities, so only outstanding amounts are added. */
export function calculateV11(input){
 const listingId=id(input.listingId),rows=contributors(input.contributions),capital=bound(sum(rows.map(r=>r.capital)));
 const receipts=cents(input.receiptsCents),paid=cents(input.paidCostCents),pct=cents(input.poolPctMillionths);
 if(pct<400000n||pct>950000n)throw Error('pool percentage outside range');
 const liabilities=obligations(input.expenseLiabilities,listingId),retained=bound(sum(liabilities.map(x=>x.outstanding)));
 if(sum(liabilities.map(x=>x.paid))>paid)throw Error('paid liabilities exceed recorded paid cost');
 const costs=bound(paid+retained),gross=receipts-costs,escrow=capital+receipts-paid;
 if(escrow<0n||escrow!==cents(input.escrowCents))throw Error('escrow reconciliation mismatch');
 const distributable=escrow-retained;
 if(distributable<0n)return result('settlement',{state:'exceptional_loss_review_required',listingId,capital,gross,escrow,retained,shortfall:-distributable,distributions:[]});
 const fee=gross>0n?((receipts+50n)/100n<gross?(receipts+50n)/100n:gross):0n;
 const net=gross-fee,manager=net>0n?net*(1000000n-pct)/1000000n:0n,pool=net-manager;
 const allocations=allocate(pool,rows).map(r=>({id:r.id,source:r.source,partyId:r.partyId,capital:r.capital,result:r.result,payout:r.capital+r.result}));
 if(allocations.some(x=>x.payout<0n))throw Error('negative payout');
 const treasuryProfit=sum(allocations.filter(x=>x.source==='treasury').map(x=>x.result)),split=splitTreasury(treasuryProfit,input.shareholderTerms);
 const participantPayout=sum(allocations.filter(x=>x.source!=='treasury').map(x=>x.payout));
 const treasuryPayout=sum(allocations.filter(x=>x.source==='treasury').map(x=>x.payout))-split.shareholder-split.reserve;
 if(treasuryPayout<0n||participantPayout+treasuryPayout+split.shareholder+split.reserve+manager+fee!==distributable)throw Error('settlement conservation failure');
 const zero=distributable===0n;
 return result('settlement',{state:zero?'zero_distribution_independent_approval_required':'calculated',listingId,capital,receipts,paid,costs,gross,fee,net,manager,pool,escrow,retained,distributable,allocations,treasuryProfit,treasuryPayout,participantPayout,shareholder:split.shareholder,reserve:split.reserve,shareholderBeneficiaries:split.beneficiaries,liabilities,
  participantCreditDestination:'wallet',withdrawalRestrictionsRemain:true,zeroDistribution:zero,monetaryJournalRequired:!zero,listingClosureAuthorized:false});
}
/** Allocate the entire recovery once. Principal vs profit classification must be
 * supplied by independently established accounting evidence; never infer an offset. */
export function calculateLateRecoveryV11(input){
 const rows=contributors(input.originalContributions),amount=cents(input.recoveryCents);
 if(amount===0n)throw Error('zero recovery');
 const allocations=allocate(amount,rows).map(r=>({id:r.id,source:r.source,partyId:r.partyId,amount:r.result}));
 const treasuryAmount=sum(allocations.filter(x=>x.source==='treasury').map(x=>x.amount));
 let treasuryProfit=0n;
 if(input.shareholderTerms?.qualifying===true&&treasuryAmount>0n){
  const c=input.treasuryClassification;
  if(!c||!c.evidenceId)throw Error('treasury recovery classification required');
  id(c.evidenceId);const principal=cents(c.recoveredPrincipalCents);treasuryProfit=cents(c.positiveProfitCents);
  if(principal+treasuryProfit!==treasuryAmount)throw Error('treasury classification mismatch');
 }
 const split=splitTreasury(treasuryProfit,input.shareholderTerms),treasuryPayout=treasuryAmount-split.shareholder-split.reserve;
 if(sum(allocations.filter(x=>x.source!=='treasury').map(x=>x.amount))+treasuryPayout+split.shareholder+split.reserve!==amount)throw Error('recovery conservation failure');
 return result('late_recovery',{originalSettlementId:id(input.originalSettlementId),recoveryEvidenceId:id(input.recoveryEvidenceId),amount,allocations,treasuryPayout,treasuryProfit,shareholder:split.shareholder,reserve:split.reserve,shareholderBeneficiaries:split.beneficiaries,fee:0n,managerShare:0n,offsetApplied:false});
}
/** A retained expense payment consumes protected cash and the outstanding liability.
 * It does not deduct trading cost again. Excess requires a new case decision. */
export function planRetainedExpensePaymentV11(input){
 const listingId=id(input.listingId),liabilityId=id(input.liabilityId),retained=cents(input.retainedCents),outstanding=cents(input.outstandingCents),amount=cents(input.paymentCents);
 if(amount===0n)throw Error('zero payment');
 if(amount>retained||amount>outstanding)return result('retained_expense_payment',{state:'case_specific_approval_required',listingId,liabilityId,amount,retained,outstanding,expenseCostDeduction:0n});
 return result('retained_expense_payment',{state:'calculated',listingId,liabilityId,amount,retainedAfter:retained-amount,outstandingAfter:outstanding-amount,expenseCostDeduction:0n});
}
export function planRetainedReleaseV11(input){
 const retained=cents(input.retainedCents),outstanding=cents(input.outstandingCents),release=cents(input.releaseCents),review=independent(input.review);
 if(release===0n||outstanding>retained||release>retained-outstanding)throw Error('protected expense funds cannot be released');
 // Recipient allocation and fee treatment of adjustment remain unresolved.
 return result('retained_release',{listingId:id(input.listingId),settlementId:id(input.settlementId),release,retainedAfter:retained-release,review,state:'adjustment_allocation_policy_required'});
}
export function planSettlementCorrectionV11(input){
 const review=independent(input.review),original=cents(input.originalPayoutCents),corrected=cents(input.correctedPayoutCents),spendable=cents(input.spendableWalletCents),recovered=cents(input.confirmedRecoveredCents);
 const overpayment=original>corrected?original-corrected:0n,additionalCredit=corrected>original?corrected-original:0n;
 if(recovered>overpayment)throw Error('recovered amount exceeds overpayment');
 // This is recorded recovery evidence, not permission to debit or offset a wallet.
 const adjustment={originalSettlementId:id(input.originalSettlementId),beneficiaryPartyId:id(input.beneficiaryPartyId),adjustmentId:id(input.adjustmentId),review,original,corrected,additionalCredit,overpayment,recovered,recoverable:overpayment-recovered,spendableWallet:spendable,automaticWalletDebit:0n,offsetApplied:false};
 return result('settlement_correction',{...adjustment,adjustmentHash:createHash('sha256').update(JSON.stringify(json(adjustment))).digest('hex'),historicalSettlementChanged:false});
}
export function planReserveTransferV11(input){
 const review=independent(input.review),balance=cents(input.reserveBalanceCents),amount=cents(input.amountCents);
 if(input.ownerApproved!==true||amount===0n||amount>balance)throw Error('owner-approved funded Reserve transfer required');
 return result('reserve_transfer',{review,amount,reserveAfter:balance-amount,source:'reserve',destination:'treasury'});
}
export function reviewRelatedPartyV11(input){
 const review=independent(input.review);if(input.marketComparisonDocumentId==null||input.saleDocumentId==null||typeof input.reason!=='string'||!input.reason.trim())throw Error('documented market comparison required');
 return result('related_party_review',{listingVersionId:id(input.listingVersionId),marketComparisonDocumentId:id(input.marketComparisonDocumentId),saleDocumentId:id(input.saleDocumentId),review,reason:input.reason.trim(),fixedToleranceApplied:false,ownerConfirmedShariaApproval:true,documentaryShariaVerificationPending:true});
}
export function planListingClosureV11(input){
 const retained=cents(input.retainedCents),outstanding=cents(input.outstandingCents),recoverable=cents(input.recoverableCents);
 if(typeof input.investorSettlementCompleted!=='boolean'||typeof input.otherObligationsOpen!=='boolean')throw Error('invalid closure evidence');
 return result('listing_closure',{investorSettlementCompleted:input.investorSettlementCompleted,retained,outstanding,recoverable,fullClosureCandidate:input.investorSettlementCompleted&&retained===0n&&outstanding===0n&&recoverable===0n&&!input.otherObligationsOpen,closureAuthorized:false});
}
