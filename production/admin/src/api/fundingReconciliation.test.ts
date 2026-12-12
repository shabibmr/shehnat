import {expect,it} from 'vitest';
import {decodeFunding} from './fundingReconciliation';
const id='01900000-0000-7000-8000-000000000001';
it('preserves exact cents, unavailable escrow and funding-only scope',()=>{
 const v={listingId:id,status:'live',netContributedCents:'9007199254740993',escrowBalanceCents:null,contributionCount:2,unmatchedContributionCount:1,fundingOnlyBalanceMatches:null};
 expect(decodeFunding(v,id)).toEqual(v);expect(()=>decodeFunding({...v,unmatchedContributionCount:3},id)).toThrow();expect(()=>decodeFunding({...v,netContributedCents:1},id)).toThrow();expect(()=>decodeFunding(v,'01900000-0000-7000-8000-000000000002')).toThrow();
});
