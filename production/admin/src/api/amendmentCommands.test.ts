import {afterEach,describe,expect,it,vi} from 'vitest';
import {buildIntent,decodeIntent,submitAmendment,incidentActions,decideIncident} from './amendmentCommands';
import {setTokenProvider} from './client';
const shipment='01900000-0000-7000-8000-000000000001',step='01900000-0000-7000-8000-000000000002',doc='01900000-0000-7000-8000-000000000003',key='01900000-0000-7000-8000-000000000004';
afterEach(()=>{vi.unstubAllGlobals();setTokenProvider(async()=>null);});
describe('versioned shipment commands',()=>{
 it('validates duration, assignment and skip, including exact null and active execution',()=>{
  expect(buildIntent(shipment,key,step,2,1,'duration','30','change',doc).body.value).toBe(30);
  expect(buildIntent(shipment,key,step,2,1,'assigned_user','','clear',doc).body.value).toBeNull();
  expect(buildIntent(shipment,key,step,2,1,'skip','','skip reason',doc).body.value).toBeNull();
  expect(()=>buildIntent(shipment,key,step,2,0,'skip','','skip',doc)).toThrow();
  expect(()=>buildIntent(shipment,key,step,2,1,'duration','366','change',doc)).toThrow();
  expect(()=>buildIntent(shipment,key,step,2,1,'assigned_user','bad','change',doc)).toThrow();
  expect(()=>decodeIntent(buildIntent(shipment,key,step,2,1,'duration','3','change',doc),step)).toThrow();
 });
 it('reuses exact immutable intent and idempotency key',async()=>{
  const intent=buildIntent(shipment,key,step,2,1,'duration','30','change',doc);
  const f=vi.fn(async(_path:string,_init?:RequestInit)=>Response.json({id:step,status:'proposed',version:1,replayed:true}));vi.stubGlobal('fetch',f);setTokenProvider(async()=> 'synthetic');
  await submitAmendment(intent);await submitAmendment(decodeIntent(JSON.parse(JSON.stringify(intent)),shipment));
  expect(f.mock.calls[0]).toEqual(f.mock.calls[1]);expect(f).toHaveBeenCalledWith(`/api/v1/shipments/${shipment}/amendments`,expect.objectContaining({method:'POST',body:JSON.stringify(intent.body),headers:expect.objectContaining({'Idempotency-Key':key})}));
 });
 it('only allows nonfinancial incident decisions and never resolves financial incidents',async()=>{
  expect(incidentActions('reported','lost',true)).toEqual(['review','reject']);expect(incidentActions('reviewed','lost',true)).toEqual([]);expect(incidentActions('reviewed','delay',true)).toEqual(['resolve']);expect(incidentActions('reported','delay',false)).toEqual([]);
  const f=vi.fn(async()=>Response.json({id:step,status:'reviewed',version:2,replayed:false,financialExecutionAuthorized:false}));vi.stubGlobal('fetch',f);
  await decideIncident(step,{version:1,action:'review',reason:'Reviewed evidence'});expect(f).toHaveBeenCalledTimes(1);
 });
});
