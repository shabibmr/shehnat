import {describe,it,expect} from 'vitest';
import {allowedAction,completionEvidence,decodeExecution,decodeExecutionReceipt,decodeExpenses} from './operations';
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
