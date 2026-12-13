import {describe,it,expect} from 'vitest';
import {decodeBrokers,decodeExposureHistory,sameBrokerSnapshot,type Broker} from './dealBrokers';
const id='01900000-0000-7000-8000-000000000001';
describe('Deal Broker exact monetary responses',()=>{
 it('preserves exact amounts and independent versions',()=>{
 const row={party_id:id,trading_name:null,exposure_limit_cents:'999999999999999999',profile_version:2,role_version:1,role_status:'active'};
 expect(decodeBrokers({items:[row],hasMore:false,nextCursor:null}).items[0]).toMatchObject({limit:'999999999999999999',profileVersion:2,roleVersion:1});
 expect(()=>decodeBrokers({items:[{...row,exposure_limit_cents:100}],hasMore:false,nextCursor:null})).toThrow();
 });
 it('rejects a missing cursor and preserves nullable previous amount',()=>{
 const row={id,actor_id:id,created_at:'2026-12-11T12:00:00Z',previous_cents:null,new_cents:'1',profile_version:2,reason:'test',kind:'amendment',exposure_source:null};
 expect(decodeExposureHistory({items:[row],hasMore:false,nextCursor:null}).items[0]?.previous).toBeNull();
 expect(()=>decodeExposureHistory({items:[row],hasMore:true,nextCursor:null})).toThrow();
 });
});

it('preserves exact historical approval and unknown original fields',()=>{
 const row={id,actor_id:id,created_at:'2026-12-11T12:00:00Z',previous_cents:null,new_cents:'999999999999999999',profile_version:null,reason:null,kind:'initial_approval',exposure_source:null};
 expect(decodeExposureHistory({items:[row],hasMore:false,nextCursor:null}).items[0]).toMatchObject({kind:'initial_approval',next:'999999999999999999',profileVersion:null,reason:null,source:null});
 expect(()=>decodeExposureHistory({items:[{...row,profile_version:1}],hasMore:false,nextCursor:null})).toThrow();
});

it('requires the exact reviewed broker snapshot before issuing a versioned change',()=>{
 const row:Broker={id,name:'Synthetic',limit:'999999999999999998',profileVersion:2,roleVersion:1,status:'active'};
 expect(sameBrokerSnapshot(row,{...row})).toBe(true);
 for(const changed of [{profileVersion:3},{roleVersion:2},{status:'suspended'},{limit:'999999999999999999'},{id:'another'}])expect(sameBrokerSnapshot(row,{...row,...changed})).toBe(false);
 expect(sameBrokerSnapshot(row,undefined)).toBe(false);
});
