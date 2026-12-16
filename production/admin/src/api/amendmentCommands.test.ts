import {afterEach,describe,expect,it,vi} from 'vitest';
import {buildIntent,decodeIntent,submitAmendment,incidentActions,decideIncident,amendmentActions,decideAmendment,resalePreflight,validResaleInput} from './amendmentCommands';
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

it('keeps approvals gated, separates reviewer and finance, and rejects stale plans',()=>{
 const item={status:'proposed',changesCost:true,version:1,baseRevision:2,reviewerId:null};
 expect(amendmentActions(item,step,true,false,false,2)).toEqual(['reject','cancel']);
 expect(amendmentActions(item,step,true,false,true,3)).toEqual(['reject','cancel']);
 expect(amendmentActions(item,step,true,false,true,2)).toEqual(['approve','reject','cancel']);
 const reviewed={...item,status:'reviewed',reviewerId:step};
 expect(amendmentActions(reviewed,step,true,true,true,2)).not.toContain('finance_approve');
 expect(amendmentActions(reviewed,doc,false,true,true,2)).toEqual(['finance_approve']);
 expect(amendmentActions(reviewed,doc,false,true,false,2)).toEqual([]);
});
it('verifies exact decision receipts and two-stage cost approval',async()=>{
 const f=vi.fn(async()=>Response.json({id:step,version:2,status:'reviewed',replayed:false}));vi.stubGlobal('fetch',f);
 await expect(decideAmendment(step,{version:1,action:'approve',reason:'Reviewed snapshots'},true)).resolves.toMatchObject({status:'reviewed'});
 await expect(decideAmendment(step,{version:1,action:'approve',reason:'Reviewed snapshots'},false)).rejects.toThrow();
 expect(f).toHaveBeenCalledWith(`/api/v1/staff/shipment-amendments/${step}/decision`,expect.objectContaining({method:'POST',body:JSON.stringify({version:1,action:'approve',reason:'Reviewed snapshots'})}));
});

it('validates every supported amendment kind and immutable added Step data',()=>{
 const make=(kind:Parameters<typeof buildIntent>[5],value:Parameters<typeof buildIntent>[6])=>buildIntent(shipment,key,step,2,1,kind,value,'change',doc);
 expect(make('owner','manager').body.value).toBe('manager');
 expect(make('reorder','3').body.value).toBe(3);
 expect(make('stage','5').body.value).toBe(5);
 expect(make('cost','1000000000').body.value).toBe('1000000000');
 expect(make('remove','').body.value).toBeNull();
 const added={id:doc,name:'New Step',ownerKind:'operations' as const,durationDays:0,stage:2,costCents:'10',verificationRequired:true,requiredDocuments:['invoice']};
 expect(decodeIntent(JSON.parse(JSON.stringify(make('add',added))),shipment).body.value).toEqual(added);
 expect(()=>make('add',{...added,id:step})).toThrow();
 expect(()=>make('add',{...added,requiredDocuments:['invoice','invoice']})).toThrow();
 expect(()=>make('cost','1000000001')).toThrow();
 expect(()=>make('stage','6')).toThrow();
 expect(()=>make('reorder','0')).toThrow();
});

it('accepts only nonposting version-bound resale screening receipts',async()=>{
 const input={version:3,buyerPartyId:step,buyerCountryId:shipment,amountCents:'999999999999',documentVersionId:doc};
 expect(validResaleInput(input)).toBe(true);
 expect(validResaleInput({...input,buyerName:'duplicate'})).toBe(false);
 expect(validResaleInput({...input,amountCents:'0'})).toBe(false);
 const result={incidentId:step,version:3,amountCents:input.amountCents,countryScreenPassed:true,saleEvidenceChecked:true,buyerIdentityVerificationRequired:true,financialExecutionAuthorized:false,knownShareholderBuyer:true,ownerReviewRequired:true,marketPriceReviewRequired:true};
 vi.stubGlobal('fetch',vi.fn(async()=>Response.json(result)));
 await expect(resalePreflight(step,input)).resolves.toEqual(result);
 vi.stubGlobal('fetch',vi.fn(async()=>Response.json({...result,financialExecutionAuthorized:true})));
 await expect(resalePreflight(step,input)).rejects.toThrow();
});

it('rejects a contradictory fresh amendment receipt but permits current-state idempotent recovery',async()=>{
 const intent=buildIntent(shipment,key,step,2,1,'duration','30','change',doc);
 setTokenProvider(async()=> 'synthetic');
 const f=vi.fn(async()=>Response.json({id:step,status:'reviewed',version:2,replayed:false}));vi.stubGlobal('fetch',f);
 await expect(submitAmendment(intent)).rejects.toThrow('Unrecognized amendment receipt');
 vi.stubGlobal('fetch',vi.fn(async()=>Response.json({id:step,status:'reviewed',version:2,replayed:true})));
 await expect(submitAmendment(intent)).resolves.toMatchObject({status:'reviewed',version:2,replayed:true});
});
it('requires the incident receipt status to match the exact requested decision',async()=>{
 setTokenProvider(async()=> 'synthetic');
 const body={version:1,action:'review' as const,reason:'Reviewed evidence'};
 vi.stubGlobal('fetch',vi.fn(async()=>Response.json({id:step,status:'resolved',version:2,replayed:false,financialExecutionAuthorized:false})));
 await expect(decideIncident(step,body)).rejects.toThrow('Unrecognized incident decision receipt');
 vi.stubGlobal('fetch',vi.fn(async()=>Response.json({id:step,status:'reviewed',version:2,replayed:true})));
 await expect(decideIncident(step,body)).resolves.toMatchObject({status:'reviewed',replayed:true});
});

it('sends all nine amendment types with the exact reviewed revisions, evidence and recovery key',async()=>{
 const added={id:'01900000-0000-7000-8000-000000000005',name:'Inspection',ownerKind:'operations' as const,durationDays:2,stage:3,costCents:'25',verificationRequired:true,requiredDocuments:['inspection_report']};
 const cases:Array<[Parameters<typeof buildIntent>[5],Parameters<typeof buildIntent>[6],unknown]>=[
  ['duration','7',7],['owner','operations','operations'],['assigned_user',doc,doc],['cost','100','100'],['stage','3',3],['reorder','2',2],['add',added,added],['remove','',null],['skip','',null]
 ];
 const f=vi.fn(async()=>Response.json({id:step,version:1,status:'proposed',replayed:false}));vi.stubGlobal('fetch',f);
 for(const [kind,value,expected] of cases){
  const intent=buildIntent(shipment,key,step,4,9,kind,value,'Reviewed change',doc);
  expect(intent.body).toEqual({stepId:step,documentVersionId:doc,planRevision:4,executionVersion:9,reason:'Reviewed change',kind,value:expected});
  await submitAmendment(decodeIntent(JSON.parse(JSON.stringify(intent)),shipment));
  expect(f).toHaveBeenLastCalledWith('/api/v1/shipments/'+shipment+'/amendments',expect.objectContaining({method:'POST',body:JSON.stringify(intent.body),headers:expect.objectContaining({'Idempotency-Key':key})}));
 }
 expect(f).toHaveBeenCalledTimes(9);
});
