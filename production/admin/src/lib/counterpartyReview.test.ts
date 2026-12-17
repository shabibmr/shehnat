import {describe,it,expect} from 'vitest';
import {counterpartyReview,counterpartyReviewGaps} from './counterpartyReview';
import type {ListingDetail} from '../api/endpoints';
const detail={listing:{id:'l',listing_number:'L1',status:'in_review',current_revision:2,created_at:'date'},plan:{revision:2},parties:[{role_code:'buyer',counterparty_name:'Buyer',country_id:null},{role_code:'supplier',counterparty_name:'Supplier',country_id:null},{role_code:'manager',counterparty_name:'Broker',country_id:null}],evidence:[{document_version_id:'doc',purpose:'invoice'}]} as ListingDetail;
describe('counterparty review projection',()=>{
 it('never uses a different revision',()=>{expect(counterpartyReview(detail,1)).toBeNull();expect(counterpartyReview({...detail,listing:{...detail.listing,current_revision:3}},2)).toBeNull();});
 it('separates submitted parties without treating evidence as verification',()=>{expect(counterpartyReview(detail,2)).toEqual({buyers:[detail.parties![0]],suppliers:[detail.parties![1]],evidenceCount:1,purposes:['invoice']});});
});

describe('counterparty evidence review gaps',()=>{
 it('surfaces missing country and identity without marking either party verified',()=>{
  const packet=counterpartyReview(detail,2)!;
  expect(counterpartyReviewGaps(packet)).toEqual(['Buyer country not supplied','Supplier country not supplied']);
  expect(counterpartyReviewGaps({...packet,suppliers:[],evidenceCount:0})).toEqual(['Buyer country not supplied','Supplier identity not supplied','No listing evidence references supplied']);
 });
 it('does not infer verification from a complete identity projection',()=>{
  const packet=counterpartyReview(detail,2)!;
  const complete={...packet,buyers:[{...packet.buyers[0]!,country_id:'country'}],suppliers:[{...packet.suppliers[0]!,country_id:'country'}]};
  expect(counterpartyReviewGaps(complete)).toEqual([]);
  expect(complete).not.toHaveProperty('verified');
 });
});
