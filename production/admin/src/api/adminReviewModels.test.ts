import {expect,it} from 'vitest';
import {decodeCancellation,decodeExposure,decodeOverdue} from './adminReviewModels';
const id='01900000-0000-7000-8000-000000000001',asOf='2026-12-12T00:00:00Z';
it('fails closed on refund execution without matching source evidence and gate',()=>{
 const d={listingId:id,listingVersion:2,listingStatus:'live',executionEnabled:false,request:null,grossCents:'9007199254740993',refundedCents:'0',escrowCents:'9007199254740993',contributionCount:'1',refundCount:'0',unmatchedCount:'0',actions:{propose:true,approve:false,reject:false,execute:false},items:[],hasMore:false,asOf};
 expect(decodeCancellation(d,id).grossCents).toBe('9007199254740993');
 expect(()=>decodeCancellation({...d,actions:{...d.actions,execute:true}},id)).toThrow();
 expect(()=>decodeCancellation({...d,refundCount:'2'},id)).toThrow();
});
it('preserves exact exposure arithmetic and null when evidence unavailable',()=>{
 const x={grossContributionCents:'9007199254740993',refundCents:'1',postedSettlementPrincipalCents:'2',outstandingPrincipalCents:'9007199254740990',unmatchedCount:'0',treasuryBalanceCents:null,reserveBalanceCents:'0',coverage:'recorded_principal_only_not_certified',asOf};
 expect(decodeExposure(x).outstandingPrincipalCents).toBe('9007199254740990');expect(()=>decodeExposure({...x,outstandingPrincipalCents:'9007199254740991'})).toThrow();expect(()=>decodeExposure({...x,unmatchedCount:'1'})).toThrow();
 expect(decodeExposure({...x,unmatchedCount:'1',outstandingPrincipalCents:null}).outstandingPrincipalCents).toBeNull();
});
it('accepts only authoritative overdue flags and deadlines',()=>{
 const row={listingId:id,listingName:'Listing',shipmentId:id,shipmentName:'Shipment',listingLate:false,listingExpectedAt:null,lateStepCount:'1',earliestLateStepAt:asOf};
 const v={items:[row],hasMore:false,asOf,basis:'server_effective_schedule'};expect(decodeOverdue(v).items[0]?.lateStepCount).toBe('1');expect(()=>decodeOverdue({...v,basis:'client_estimate'})).toThrow();expect(()=>decodeOverdue({...v,items:[{...row,lateStepCount:'0'}]})).toThrow();
});

it('rejects duplicate shipments and contradictory late-Step evidence',()=>{
 const row={listingId:id,listingName:'Listing',shipmentId:id,shipmentName:'Shipment',listingLate:true,listingExpectedAt:asOf,lateStepCount:'0',earliestLateStepAt:null};
 const v={items:[row],hasMore:false,asOf,basis:'server_effective_schedule'};
 expect(decodeOverdue(v).items).toHaveLength(1);
 expect(()=>decodeOverdue({...v,items:[row,row]})).toThrow();
 expect(()=>decodeOverdue({...v,items:[{...row,earliestLateStepAt:asOf}]})).toThrow();
 expect(()=>decodeOverdue({...v,items:[{...row,lateStepCount:'1'}]})).toThrow();
});
