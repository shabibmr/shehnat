import {describe,it,expect} from 'vitest';
import {counterpartyReview} from './counterpartyReview';
import type {ListingDetail} from '../api/endpoints';
const detail={listing:{id:'l',listing_number:'L1',status:'in_review',current_revision:2,created_at:'date'},plan:{revision:2},parties:[{role_code:'buyer',counterparty_name:'Buyer',country_id:null},{role_code:'supplier',counterparty_name:'Supplier',country_id:null},{role_code:'manager',counterparty_name:'Broker',country_id:null}],evidence:[{document_version_id:'doc',purpose:'invoice'}]} as ListingDetail;
describe('counterparty review projection',()=>{
 it('never uses a different revision',()=>{expect(counterpartyReview(detail,1)).toBeNull();expect(counterpartyReview({...detail,listing:{...detail.listing,current_revision:3}},2)).toBeNull();});
 it('separates submitted parties without treating evidence as verification',()=>{expect(counterpartyReview(detail,2)).toEqual({buyers:[detail.parties![0]],suppliers:[detail.parties![1]],evidenceCount:1,purposes:['invoice']});});
});
