import test from 'node:test';
import assert from 'node:assert/strict';
import {validatePostedReturnsPage,validatePostedReturnsSummary} from '../dist/investor-read.js';

const uuid=n=>'00000000-0000-7000-8000-'+String(n).padStart(12,'0');
const snapshot='a'.repeat(64);
const row={allocation_id:uuid(1),listing_id:uuid(2),listing_version_id:uuid(3),contribution_id:uuid(4),
 capital_cents:'9007199254740993',profit_loss_cents:'7',payout_cents:'9007199254741000',posted_at:'2026-12-14T05:00:00.123456+00:00'};
const page=(items=[row],hasMore=false)=>({items,hasMore,snapshot});
test('A04 posted returns preserves exact cents beyond JS safe integers, signed loss and genuine zero payout shape',()=>{
 const loss={...row,allocation_id:uuid(5),profit_loss_cents:'-1',payout_cents:'9007199254740992'};
 const zero={...row,allocation_id:uuid(6),profit_loss_cents:'-9007199254740993',payout_cents:'0'};
 assert.deepEqual(validatePostedReturnsPage({...page([zero,loss,row]),private:'not public'},3),page([zero,loss,row]));
 assert.deepEqual(validatePostedReturnsPage(page([{...row,private:'not public'}]),1),page());
 assert.deepEqual(validatePostedReturnsPage(page([]),1),page([]));
 assert.deepEqual(validatePostedReturnsPage(page([row],true),1),page([row],true));
});
test('A04 posted returns fails closed on malformed pages and invalid persisted allocation shape',()=>{
 const badRows=[
  {...row,capital_cents:9007199254740992},{...row,payout_cents:'9007199254741001'},
  {...row,capital_cents:'0',profit_loss_cents:'0',payout_cents:'0'},
  {...row,capital_cents:'01'},{...row,profit_loss_cents:'-0'},
  {...row,payout_cents:'-1'},{...row,capital_cents:'9223372036854775808'},
  {...row,profit_loss_cents:'-9223372036854775809'},{...row,allocation_id:'bad'},
  {...row,posted_at:null},{...row,posted_at:'1'},{...row,posted_at:'2026-13-14T05:00:00Z'},
  {...row,posted_at:'2026-02-30T05:00:00Z'},{...row,posted_at:'2026-04-31T05:00:00Z'},
  {...row,posted_at:'1900-02-29T05:00:00Z'},{...row,posted_at:'2026-12-14T24:00:00Z'},
  {...row,contribution_id:null},null];
 for(const item of badRows)assert.throws(()=>validatePostedReturnsPage(page([item]),1),/invalid posted returns projection/);
 for(const invalid of [null,{},page([],true),page([row,row]),{...page(),snapshot:'bad'},{...page(),hasMore:'false'}])
  assert.throws(()=>validatePostedReturnsPage(invalid,2),/invalid posted returns projection/);
 assert.throws(()=>validatePostedReturnsPage(page(),0),/invalid posted returns projection/);
 assert.throws(()=>validatePostedReturnsPage(page([row,{...row,allocation_id:uuid(5)}]),1),/invalid posted returns projection/);
});

test('A04 posted returns accepts real leap days without normalizing the producer timestamp',()=>{
 const leap={...row,posted_at:'2000-02-29T05:00:00.123456+00:00'};
 assert.deepEqual(validatePostedReturnsPage(page([leap]),1),page([leap]));
});

import {validateTreasuryExposure} from '../dist/admin-batch2-read-models.js';
test('A04 treasury exposure rejects contradictory principal and preserves exact unknowns',()=>{
 const good={grossContributionCents:'9007199254740993',refundCents:'1',postedSettlementPrincipalCents:'2',outstandingPrincipalCents:'9007199254740990',unmatchedCount:'0',treasuryBalanceCents:'-1',reserveBalanceCents:null,coverage:'recorded_principal_only_not_certified',asOf:'2026-12-14T05:00:00Z'};
 assert.deepEqual(validateTreasuryExposure(good),good);
 const unknown={...good,unmatchedCount:'1',outstandingPrincipalCents:null};assert.deepEqual(validateTreasuryExposure(unknown),unknown);
 assert.doesNotThrow(()=>validateTreasuryExposure({...good,grossContributionCents:'0',outstandingPrincipalCents:null}));
 for(const bad of [{...good,outstandingPrincipalCents:'9007199254740991'},{...good,outstandingPrincipalCents:null},{...good,unmatchedCount:'1'},{...good,refundCents:1},{...good,treasuryBalanceCents:0},{...good,coverage:'certified'}])assert.throws(()=>validateTreasuryExposure(bad),/invalid treasury exposure projection/);
});

test('A04 posted returns enforces descending instant and UUID order at PostgreSQL microsecond precision',()=>{
 const newer={...row,allocation_id:uuid(1),posted_at:'2026-12-14T05:00:00.123457Z'};
 const older={...row,allocation_id:uuid(9),posted_at:'2026-12-14T06:00:00.123456+01:00'};
 const tie={...older,allocation_id:uuid(8),posted_at:'2026-12-14T05:00:00.123456Z'};
 assert.deepEqual(validatePostedReturnsPage(page([newer,older,tie]),3),page([newer,older,tie]));
 for(const items of [[older,newer],[tie,older],[newer,tie,older]])
  assert.throws(()=>validatePostedReturnsPage(page(items),items.length),/invalid posted returns projection/);
 assert.throws(()=>validatePostedReturnsPage(page([{...row,posted_at:'2026-12-14T05:00:00.1234567Z'}]),1),/invalid posted returns projection/);
});

import {validateOperationsOverdue} from '../dist/admin-batch2-read-models.js';
test('A04 operations overdue preserves authoritative schedule flags and rejects inconsistent page evidence',()=>{
 const stamp='2026-12-14T05:00:00.123456+00:00';
 const item={listingId:uuid(1),listingName:'Trade',shipmentId:uuid(2),shipmentName:'Shipment',listingLate:false,listingExpectedAt:null,lateStepCount:'1',earliestLateStepAt:stamp};
 const good={items:[item],hasMore:false,asOf:stamp,basis:'server_effective_schedule'};
 assert.deepEqual(validateOperationsOverdue(good),good);
 assert.doesNotThrow(()=>validateOperationsOverdue({...good,items:[{...item,listingLate:true,lateStepCount:'0',earliestLateStepAt:null}]}));
 assert.doesNotThrow(()=>validateOperationsOverdue({...good,items:[]}));
 for(const bad of [{...good,hasMore:true},{...good,basis:'client_estimate'},{...good,asOf:'2026-02-30T05:00:00Z'},
  {...good,items:[item,item]},{...good,items:[{...item,shipmentId:'bad'}]},
  {...good,items:[{...item,lateStepCount:'0'}]},{...good,items:[{...item,lateStepCount:1}]},
  {...good,items:[{...item,earliestLateStepAt:'2026-12-15T05:00:00Z'}]},
  {...good,items:[{...item,listingExpectedAt:'2026-04-31T05:00:00Z'}]}])
  assert.throws(()=>validateOperationsOverdue(bad),/invalid operations overdue projection/);
});

import {validateCancellationDiscovery,validateCancellationReview} from '../dist/admin-batch2-read-models.js';
test('A04 cancellation discovery enforces producer ordering and bounded continuation',()=>{
 const item={listingId:uuid(1),listingNumber:'L1',listingName:'Trade',listingStatus:'live',requestStatus:null};
 const good={items:[item],hasMore:false};
 assert.deepEqual(validateCancellationDiscovery(good),good);
 for(const bad of [{...good,hasMore:true},{...good,items:[item,item]},{...good,items:[{...item,requestStatus:'unknown'}]}])
  assert.throws(()=>validateCancellationDiscovery(bad),/invalid cancellation projection/);
});
test('A04 cancellation review reconciles evidence without hiding unmatched refunds or enabling financial gates',()=>{
 const item={contributionId:uuid(2),source:'investor',sourceAccountId:uuid(3),amountCents:'9007199254740993',originalJournalId:uuid(4),originalMatched:true,refundId:null,refundCents:null,refundJournalId:null,refundMatched:null};
 const good={listingId:uuid(1),listingVersion:1,listingStatus:'live',executionEnabled:false,request:null,grossCents:item.amountCents,refundedCents:'0',escrowCents:item.amountCents,contributionCount:'1',unmatchedCount:'0',refundCount:'0',actions:{propose:true,approve:false,reject:false,execute:false},items:[item],hasMore:false,asOf:'2026-12-14T05:00:00Z'};
 assert.deepEqual(validateCancellationReview(good,uuid(1),0),good);
 const unmatched={...item,refundId:uuid(5),refundCents:'9007199254740994',refundJournalId:uuid(6),refundMatched:false};
 const inconsistent={...good,items:[unmatched],refundedCents:unmatched.refundCents,refundCount:'1',unmatchedCount:'1',actions:{...good.actions,propose:false}};
 assert.deepEqual(validateCancellationReview(inconsistent,uuid(1),0),inconsistent);
 for(const bad of [{...good,hasMore:true},{...good,grossCents:'1'},{...good,unmatchedCount:'1'},
  {...good,actions:{...good.actions,execute:true}},{...good,items:[{...item,refundMatched:true}]},
  {...inconsistent,items:[{...unmatched,refundMatched:true}]}])
  assert.throws(()=>validateCancellationReview(bad,uuid(1),0),/invalid cancellation projection/);
 assert.throws(()=>validateCancellationReview(good,uuid(9),0),/invalid cancellation projection/);
});

test('A04 IBD-12 returns summary keeps unbounded exact totals and fails closed on broken aggregates',()=>{
 const ok={allocationCount:'3',capitalCents:'27021597764222979',profitLossCents:'-9007199254740987',payoutCents:'18014398509481992',snapshot};
 assert.deepEqual(validatePostedReturnsSummary({...ok,private:'not public'}),ok);
 const big={allocationCount:'2',capitalCents:'18446744073709551616',profitLossCents:'1',payoutCents:'18446744073709551617',snapshot};
 assert.deepEqual(validatePostedReturnsSummary(big),big);
 const empty={allocationCount:'0',capitalCents:'0',profitLossCents:'0',payoutCents:'0',snapshot};
 assert.deepEqual(validatePostedReturnsSummary(empty),empty);
 for(const bad of [null,[],{},{...ok,allocationCount:3},{...ok,allocationCount:'-1'},{...ok,allocationCount:'03'},
  {...ok,capitalCents:'-1',payoutCents:'-9007199254740988'},{...ok,payoutCents:'18014398509481993'},{...ok,profitLossCents:'-0'},
  {...ok,payoutCents:'1.5'},{...ok,snapshot:'bad'},{...empty,capitalCents:'1',payoutCents:'1'},
  {...empty,profitLossCents:'5',payoutCents:'5'},{...ok,allocationCount:'4',capitalCents:'3',profitLossCents:'0',payoutCents:'3'}])
  assert.throws(()=>validatePostedReturnsSummary(bad),/invalid posted returns projection/);
});
