import {expect,it} from 'vitest';
import type {CancellationReview} from '../api/adminReviewModels';
import {hasCompleteRefundEvidence,observedCancellation,validateCancellationEvidence,type CancellationIntent} from './cancellationEvidence';

const asOf='2026-12-13T00:00:00Z';
const item={contributionId:'c',source:'treasury',sourceAccountId:'a',amountCents:'9007199254740993',originalJournalId:'j',originalMatched:true,refundId:'r',refundCents:'9007199254740993',refundJournalId:'reverse',refundMatched:true};
const review:CancellationReview={listingId:'l',listingVersion:4,listingStatus:'cancelled',executionEnabled:false,request:{id:'req',version:3,listingVersion:2,status:'executed',requestedBy:'maker',decidedBy:'checker',reason:'cancel',decisionReason:'approved',createdAt:asOf,executedAt:asOf},grossCents:item.amountCents,refundedCents:item.amountCents,escrowCents:'0',contributionCount:'1',refundCount:'1',unmatchedCount:'0',actions:{propose:false,approve:false,reject:false,execute:false},items:[item],hasMore:false,asOf};
it('accepts exact original-source evidence beyond JavaScript safe integer range',()=>{
 expect(validateCancellationEvidence(review,0)).toBe(review);expect(hasCompleteRefundEvidence(review)).toBe(true);
});
it('rejects contradictory matched amounts, aggregate counts and pagination',()=>{
 expect(()=>validateCancellationEvidence({...review,items:[{...item,refundCents:'9007199254740992'}]},0)).toThrow();
 expect(()=>validateCancellationEvidence({...review,refundCount:'0'},0)).toThrow();
 expect(()=>validateCancellationEvidence({...review,items:[]},0)).toThrow();
 expect(()=>validateCancellationEvidence({...review,hasMore:true},0)).toThrow();
 expect(()=>validateCancellationEvidence({...review,items:[{...item,originalMatched:false}]},0)).toThrow();
});
it('rejects duplicate reversal journals even when aggregate cents match',()=>{
 const second={...item,contributionId:'c2',refundId:'r2',originalJournalId:'j2'};
 expect(()=>validateCancellationEvidence({...review,items:[item,second],contributionCount:'2',refundCount:'2',grossCents:'18014398509481986',refundedCents:'18014398509481986'},0)).toThrow();
});
it('does not require a partial or out-of-range page to equal the full aggregate',()=>{
 const partial={...review,contributionCount:'101',refundCount:'101',grossCents:'9007199254741093',refundedCents:'9007199254741093'};
 expect(validateCancellationEvidence(partial,100)).toBe(partial);
 expect(validateCancellationEvidence({...partial,items:[]},200).items).toEqual([]);
});
it('keeps uncertain execution unresolved when counts, escrow or execution evidence disagree',()=>{
 expect(hasCompleteRefundEvidence({...review,refundCount:'0'})).toBe(false);
 expect(hasCompleteRefundEvidence({...review,escrowCents:null})).toBe(false);
 expect(hasCompleteRefundEvidence({...review,listingStatus:'live'})).toBe(false);
 expect(hasCompleteRefundEvidence({...review,request:{...review.request!,executedAt:null}})).toBe(false);
});

it('requires a fresh proposal identity rather than reconciling an older matching cancellation',()=>{
 const i:CancellationIntent={action:'propose',listingId:'l',listingVersion:2,requestId:null,requestVersion:null,priorRequestId:'old',reason:'cancel'};
 const next={...review,listingVersion:2,listingStatus:'live',request:{...review.request!,id:'new',status:'proposed',version:1}};
 expect(observedCancellation(i,next,'maker')).toBe(true);
 expect(observedCancellation(i,{...next,request:{...next.request,id:'old'}},'maker')).toBe(false);
 expect(observedCancellation({...i,priorRequestId:undefined},next,'maker')).toBe(false);
 expect(observedCancellation(i,{...next,request:{...next.request,status:'rejected',version:2}},'maker')).toBe(false);
});
it('requires exact independent cancellation outcome, pinned listing version and complete reversal evidence',()=>{
 const i:CancellationIntent={action:'execute',listingId:'l',listingVersion:2,requestId:'req',requestVersion:2,reason:'execute'};
 const posted={...review,listingVersion:3};
 expect(observedCancellation(i,posted,'checker')).toBe(true);
 expect(observedCancellation(i,posted,'maker')).toBe(false);
 expect(observedCancellation(i,{...posted,listingVersion:4},'checker')).toBe(false);
 expect(observedCancellation(i,{...posted,refundCount:'0'},'checker')).toBe(false);
 expect(observedCancellation(i,{...posted,request:{...posted.request!,id:'other'}},'checker')).toBe(false);
});
