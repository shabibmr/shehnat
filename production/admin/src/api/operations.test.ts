import {describe,it,expect,vi,afterEach} from 'vitest';
import {setTokenProvider} from './client';
import {allowedAction,completionEvidence,decodeExecution,decodeExecutionReceipt,decodeExpenses,effectiveCompletionRequirements,canConfirmTransition,matchingEffectivePlan,executeReviewedTransition,expensePageCursor,operations} from './operations';
const id='shipment',step={id:'step',sequence_no:1,effective_sequence_no:1,name:'Load',owner_kind:'operations',effective_owner_kind:'operations',owner_user_id:null,effective_owner_user_id:null,status:'pending',verification_required:true,completed_by:null};
const execution=(version:number,steps:unknown[]=[step],operationsTakeover=false)=>decodeExecution({shipmentId:id,version,derivedStage:0,planRevision:2,operationsTakeover,steps,history:[]},id);
describe('shipment operation guards',()=>{
 it('rejects mismatched shipment and malformed exact cents',()=>{expect(()=>decodeExecution({shipmentId:'other'},id)).toThrow();expect(()=>decodeExpenses({hasMore:false,executionEnabled:false,paidCents:9007199254740992,items:[]})).toThrow();});
 it('only activates unstarted runs, starts assigned operations steps, and refuses self-verification',()=>{expect(allowedAction(execution(0),'me')).toBe('activate');expect(allowedAction(execution(1),'me','step')).toBe('start');expect(allowedAction(execution(1,[{...step,effective_owner_user_id:'other'}]),'me','step')).toBeNull();expect(allowedAction(execution(2,[{...step,status:'done',completed_by:'me'}]),'me','step')).toBeNull();expect(allowedAction(execution(2,[{...step,status:'done',completed_by:'other'}]),'me','step')).toBe('verify');});
});

it('requires exact evidence references and blocks foreign Step completion',()=>{const req=[{document_type:'invoice',required:true},{document_type:'other',required:false}];const doc='01900000-0000-7000-8000-000000000001';expect(completionEvidence(req,{})).toBeNull();expect(completionEvidence(undefined,{})).toBeNull();expect(completionEvidence(req,{invoice:'bad'})).toBeNull();expect(completionEvidence(req,{invoice:doc})).toEqual([{documentType:'invoice',documentVersionId:doc}]);expect(allowedAction(execution(2,[{...step,status:'in_progress'}]),'me','step')).toBe('complete');expect(allowedAction(execution(2,[{...step,status:'in_progress',effective_owner_user_id:'other'}]),'me','step')).toBeNull();});

it('uses effective amended sequence, owner and assignment, including explicit unassignment',()=>{
 const changed={...step,owner_kind:'manager',owner_user_id:'old-assignee',sequence_no:9,effective_owner_kind:'operations',effective_owner_user_id:null,effective_sequence_no:1};
 const d=execution(1,[changed]);
 expect(d.planRevision).toBe(2);
 expect(d.steps[0]).toMatchObject({sequence:1,owner:'operations',ownerUser:null});
 expect(allowedAction(d,'me','step')).toBe('start');
 expect(allowedAction(execution(1,[{...changed,effective_owner_user_id:'other'}]),'me','step')).toBeNull();
 expect(allowedAction(execution(1,[{...changed,effective_owner_kind:'manager'}]),'me','step')).toBeNull();
 expect(()=>execution(1,[{...changed,effective_owner_user_id:undefined}])).toThrow();
 expect(()=>execution(1,[changed,{...changed,id:'different'}])).toThrow();
 expect(()=>execution(1,[changed,{...changed,effective_sequence_no:2}])).toThrow();
});
it('allows server-recorded takeover and treats skipped predecessors as complete, not pending',()=>{
 const first={...step,id:'first',effective_sequence_no:1,status:'skipped'};
 const later={...step,id:'later',effective_sequence_no:2,sequence_no:1,effective_owner_kind:'manager',effective_owner_user_id:'old-manager'};
 expect(allowedAction(execution(1,[first,later]),'me','later')).toBeNull();
 expect(allowedAction(execution(1,[first,later],true),'me','later')).toBe('start');
 expect(allowedAction(execution(1,[{...first,status:'pending'},later],true),'me','later')).toBeNull();
 expect(allowedAction(execution(1,[first,{...later,status:'in_progress'}],true),'me','later')).toBe('complete');
});
it('requires the exact shipment and next execution version in a successful transition receipt',()=>{
 const receipt={shipmentId:id,version:3,derivedStage:2};
 expect(decodeExecutionReceipt(receipt,id,2)).toEqual(receipt);
 expect(decodeExecutionReceipt({shipmentId:id,version:1,derivedStage:null},id,0)).toEqual({shipmentId:id,version:1,derivedStage:null});
 for(const malformed of [{...receipt,shipmentId:'foreign'},{...receipt,version:2},{...receipt,version:4},{...receipt,version:'3'},{...receipt,derivedStage:undefined},null])expect(()=>decodeExecutionReceipt(malformed,id,2)).toThrow();
});

it('uses current effective document requirements for added Steps and retains original optional evidence',()=>{
 const d=execution(2,[{...step,status:'in_progress'}]);
 const planStep={id:'step',name:'Load',sequence:1,owner:'operations',assignee:null,duration:2,costCents:'0',requiredDocuments:['invoice']};
 const projection={planRevision:2,plan:[planStep]};
 const req=[{document_type:'invoice',required:true},{document_type:'photo',required:false}];
 expect(effectiveCompletionRequirements(d,projection,'step',undefined)).toEqual([{document_type:'invoice',required:true}]);
 expect(effectiveCompletionRequirements(d,projection,'step',req)).toEqual(req);
 expect(effectiveCompletionRequirements(d,{...projection,planRevision:1},'step',req)).toBeUndefined();
 expect(effectiveCompletionRequirements(d,{...projection,plan:[]},'step',req)).toBeUndefined();
 expect(effectiveCompletionRequirements(d,projection,'foreign',undefined)).toBeUndefined();
 expect(effectiveCompletionRequirements(d,projection,'step',[{document_type:'different',required:true}])).toBeUndefined();
 expect(effectiveCompletionRequirements(d,{...projection,plan:[{...planStep,requiredDocuments:['invoice','invoice']}]},'step',undefined)).toBeUndefined();
 expect(effectiveCompletionRequirements(d,{...projection,plan:[{...planStep,requiredDocuments:[]}]},'step',undefined)).toEqual([]);
});
it('requires current permission, execution and plan revisions, and valid evidence before confirmation',()=>{
 const d=execution(2,[{...step,status:'in_progress'}]);
 const intent={action:'complete' as const,version:2,planRevision:2,stepId:'step'};
 expect(canConfirmTransition(d,'me',intent,true,false,[])).toBe(true);
 expect(canConfirmTransition(d,'me',intent,true,false,null)).toBe(false);
 expect(canConfirmTransition(d,'me',intent,false,false,[])).toBe(false);
 expect(canConfirmTransition(d,'me',intent,true,true,[])).toBe(false);
 expect(canConfirmTransition(d,'me',{...intent,planRevision:1},true,false,[])).toBe(false);
 expect(canConfirmTransition(d,'me',{...intent,version:1},true,false,[])).toBe(false);
 expect(canConfirmTransition(d,'me',{...intent,stepId:'foreign'},true,false,[])).toBe(false);
});

it('keeps immutable historical Step identities and rejects duplicate, future or out-of-order execution events',()=>{
 const event={id:'event-1',step_id:'removed-step',actor_id:'staff',action:'amendment.remove',version:1,created_at:'2026-12-12T00:00:00Z'};
 const next={...event,id:'event-2',version:2,action:'start',step_id:'step'};
 const body={shipmentId:id,version:2,derivedStage:0,planRevision:2,operationsTakeover:false,steps:[step],history:[event,next]};
 expect(decodeExecution(body,id).history[0]?.stepId).toBe('removed-step');
 for(const history of [[event,{...next,id:event.id}],[event,{...next,version:1}],[next,event],[{...event,version:3}],[{...event,created_at:'bad'}]])expect(()=>decodeExecution({...body,history},id)).toThrow();
});
it('rejects conflicting effective assignments or order even when revisions agree',()=>{
 const d=execution(2,[{...step,status:'in_progress'}]);
 const plan={planRevision:2,plan:[{id:'step',name:'Load',sequence:1,owner:'operations',assignee:null,duration:2,costCents:'0',requiredDocuments:['invoice']}]};
 expect(matchingEffectivePlan(d,plan)).toBe(true);
 for(const changed of [{...plan.plan[0]!,sequence:2},{...plan.plan[0]!,assignee:'other'},{...plan.plan[0]!,owner:'manager'}]){
  const conflicting={...plan,plan:[changed]};
  expect(matchingEffectivePlan(d,conflicting)).toBe(false);
  expect(effectiveCompletionRequirements(d,conflicting,'step',undefined)).toBeUndefined();
 }
});
it('handles opaque document type names safely and never links one document as two types',()=>{
 const doc='01900000-0000-7000-8000-000000000001';
 expect(completionEvidence([{document_type:'constructor',required:true}],{})).toBeNull();
 expect(completionEvidence([{document_type:'constructor',required:true}],{constructor:doc})).toEqual([{documentType:'constructor',documentVersionId:doc}]);
 expect(completionEvidence([{document_type:'invoice',required:true},{document_type:'photo',required:true}],{invoice:doc,photo:doc})).toBeNull();
});
afterEach(()=>{vi.unstubAllGlobals();setTokenProvider(async()=>null);});
describe('fresh shipment transition authorization',()=>{
 const shipment='01900000-0000-7000-8000-000000000001',stepId='01900000-0000-7000-8000-000000000002';
 const intent={action:'start' as const,version:2,planRevision:2,stepId};
 function mock(allowed:boolean,revision:number){
  const f=vi.fn(async(path:string,init?:RequestInit)=>{
   if(init?.method==='POST')return Response.json({shipmentId:shipment,version:3,derivedStage:1});
   if(path.endsWith('/execution'))return Response.json({shipmentId:shipment,version:2,derivedStage:0,planRevision:2,operationsTakeover:false,steps:[{...step,id:stepId}],history:[]});
   if(path.endsWith('/capabilities'))return Response.json({operations:allowed,finance:false});
   if(path.includes('/amendments?'))return Response.json({shipmentId:shipment,planRevision:revision,effectiveCycleDays:1,operationsTakeover:false,executionEnabled:false,schedule:null,stepSchedule:[],effectivePlan:{steps:[{id:stepId,name:'Load',sequenceNo:1,ownerKind:'operations',ownerUserId:null,durationDays:1,costCents:'0',requiredDocuments:[]}]},items:[],incidents:[],hasMore:false,incidentsHasMore:false});
   throw Error('Unexpected path');
  });vi.stubGlobal('fetch',f);return f;
 }
 it('does not submit when authorization is revoked or the effective plan changed',async()=>{
  for(const [allowed,revision] of [[false,2],[true,3]] as const){
   const f=mock(allowed,revision);
   await expect(executeReviewedTransition(shipment,'me',intent,undefined,{},undefined)).rejects.toThrow('Shipment review changed');
   expect(f.mock.calls.filter(([,init])=>init?.method==='POST')).toHaveLength(0);
  }
 });
 it('submits only the reviewed version after all fresh reads match',async()=>{
  const f=mock(true,2);
  await expect(executeReviewedTransition(shipment,'me',intent,undefined,{},undefined)).resolves.toMatchObject({version:3});
  expect(f.mock.calls.filter(([,init])=>init?.method==='POST')).toHaveLength(1);
  expect(f).toHaveBeenCalledWith('/api/v1/shipments/'+shipment+'/execution',expect.objectContaining({method:'POST',body:JSON.stringify({version:2,action:'start',stepId})}));
 });
});

it('uses server cursor only and rejects duplicated or repeated expense page identities',async()=>{
 const rows=Array.from({length:100},(_,i)=>({id:'01900000-0000-7000-8000-'+String(i).padStart(12,'0'),expense_kind:'unplanned',description:'Synthetic',status:'proposed',version:1,planned_amount_cents:'0',actual_amount_cents:'100',paid_cents:null,ledger_transaction_id:null,created_at:'2026-12-12T00:00:00Z'}));
 const page={items:rows,hasMore:true,executionEnabled:false,paidCents:'0'};
 const next=rows[99]!.id;
 expect(expensePageCursor(decodeExpenses(page))).toBe(next);
 expect(expensePageCursor(decodeExpenses({...page,items:rows.slice(0,1)}))).toBeUndefined();
 const f=vi.fn(async()=>Response.json({...page,items:[rows[99]],hasMore:false}));vi.stubGlobal('fetch',f);
 await expect(operations.expenses('shipment',next)).rejects.toThrow('Invalid expense page');
 expect(f).toHaveBeenCalledWith('/api/v1/shipments/shipment/expenses?after='+next,expect.objectContaining({method:'GET'}));
 await expect(operations.expenses('shipment','invalid')).rejects.toThrow('Invalid expense cursor');
});
