import {describe,it,expect} from 'vitest';
import {allowedAction,decodeExecution,decodeExpenses} from './operations';
const id='shipment',step={id:'step',sequence_no:1,name:'Load',owner_kind:'operations',owner_user_id:null,status:'pending',verification_required:true,completed_by:null};
const execution=(version:number,steps:unknown[]=[step])=>decodeExecution({shipmentId:id,version,derivedStage:0,steps,history:[]},id);
describe('shipment operation guards',()=>{
 it('rejects mismatched shipment and malformed exact cents',()=>{expect(()=>decodeExecution({shipmentId:'other'},id)).toThrow();expect(()=>decodeExpenses({hasMore:false,executionEnabled:false,paidCents:9007199254740992,items:[]})).toThrow();});
 it('only activates unstarted runs, starts assigned operations steps, and refuses self-verification',()=>{expect(allowedAction(execution(0),'me')).toBe('activate');expect(allowedAction(execution(1),'me','step')).toBe('start');expect(allowedAction(execution(1,[{...step,owner_user_id:'other'}]),'me','step')).toBeNull();expect(allowedAction(execution(2,[{...step,status:'done',completed_by:'me'}]),'me','step')).toBeNull();expect(allowedAction(execution(2,[{...step,status:'done',completed_by:'other'}]),'me','step')).toBe('verify');});
});
