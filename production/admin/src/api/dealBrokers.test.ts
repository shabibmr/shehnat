import {afterEach,describe,it,expect,vi} from 'vitest';
import {invalidateApiSession,setTokenProvider} from './client';
import {decodeBrokers,decodeExposureHistory,dealBrokers,exposureHistory,sameBrokerSnapshot,type Broker} from './dealBrokers';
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
 for(const changed of [{profileVersion:3},{roleVersion:2},{status:'suspended'},{limit:'999999999999999999'},{id:'another'},{name:'different'}])expect(sameBrokerSnapshot(row,{...row,...changed})).toBe(false);
 expect(sameBrokerSnapshot(row,undefined)).toBe(false);
});

const first='abcdef00-0000-7000-8000-000000000001',second='abcdef00-0000-7000-8000-000000000002',third='abcdef00-0000-7000-8000-000000000003';
const brokerRow=(party_id:string)=>({party_id,trading_name:'Synthetic',exposure_limit_cents:'1',profile_version:1,role_version:1,role_status:'active'});
const historyRow=(id:string)=>({id,actor_id:id,created_at:'2026-12-11T12:00:00Z',previous_cents:null,new_cents:'1',profile_version:2,reason:'test',kind:'amendment',exposure_source:null});
const page=(items:unknown[],nextCursor:string|null=null)=>({items,hasMore:nextCursor!==null,nextCursor});
afterEach(()=>{vi.unstubAllGlobals();setTokenProvider(async()=>null);invalidateApiSession();});
describe('Broker directory and exposure history cursor scope',()=>{
 it('requires strictly ascending directory UUIDs after the requested cursor',()=>{
  expect(decodeBrokers(page([brokerRow(second),brokerRow(third)],third),first.toUpperCase()).items).toHaveLength(2);
  for(const ids of [[first],[second,first],[third,second],[second,second.toUpperCase()]])
   expect(()=>decodeBrokers(page(ids.map(brokerRow)),first)).toThrow('Invalid Deal Broker response');
 });
 it('requires strictly descending history UUIDs before the requested cursor',()=>{
  expect(decodeExposureHistory(page([historyRow(second),historyRow(first)],first),third.toUpperCase()).items).toHaveLength(2);
  for(const ids of [[third],[first,second],[second,third],[second,second.toUpperCase()]])
   expect(()=>decodeExposureHistory(page(ids.map(historyRow)),third)).toThrow('Invalid Deal Broker response');
 });
 it('passes the actual HTTP cursor into each response decoder',async()=>{
  const fetchMock=vi.fn().mockResolvedValueOnce(Response.json(page([brokerRow(first)]))).mockResolvedValueOnce(Response.json(page([historyRow(third)])));
  vi.stubGlobal('fetch',fetchMock);
  await expect(dealBrokers(first)).rejects.toThrow('Invalid Deal Broker response');
  await expect(exposureHistory(id,third)).rejects.toThrow('Invalid Deal Broker response');
  expect(fetchMock).toHaveBeenCalledWith('/api/v1/staff/deal-brokers?limit=100&cursor='+first,expect.objectContaining({method:'GET'}));
  expect(fetchMock).toHaveBeenCalledWith('/api/v1/staff/deal-brokers/'+id+'/exposure-history?limit=100&cursor='+third,expect.objectContaining({method:'GET'}));
 });
});
