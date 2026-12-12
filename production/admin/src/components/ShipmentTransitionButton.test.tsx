import {describe,it,expect,vi} from 'vitest';
import {renderToStaticMarkup} from 'react-dom/server';
import {ShipmentTransitionButton} from './ShipmentTransitionButton';
import {decodeExecution} from '../api/operations';

const step={id:'step',sequence_no:9,effective_sequence_no:1,name:'Load',owner_kind:'manager',
 effective_owner_kind:'operations',owner_user_id:'old',effective_owner_user_id:null,
 status:'pending',verification_required:true,completed_by:null};
const execution=(version=2,steps:unknown[]=[step],operationsTakeover=false)=>decodeExecution({
 shipmentId:'shipment',version,derivedStage:0,planRevision:3,operationsTakeover,steps,history:[]
},'shipment');
const render=(d=execution(),canOperate=true,busy=false,stepId:string|undefined='step')=>renderToStaticMarkup(
 <ShipmentTransitionButton execution={d} actorId="me" canOperate={canOperate} busy={busy}
 stepId={stepId} onReview={vi.fn()}/>
);
describe('shipment transition presentation',()=>{
 it('renders current effective assignment, not the original manager assignment',()=>{
  expect(render()).toContain('Review start');
  expect(render(execution(2,[{...step,effective_owner_user_id:'other'}]))).toBe('');
 });
 it('does not render a command without current operations capability',()=>{
  expect(render(execution(),false)).toBe('');
  expect(renderToStaticMarkup(<ShipmentTransitionButton execution={execution(0)} actorId="me" canOperate={false} busy={false} onReview={vi.fn()}/>)).toBe('');
 });
 it('disables an allowed review during a pending refresh',()=>expect(render(execution(),true,true)).toContain('disabled=""'));
 it('renders takeover only when the server records it, including a skipped predecessor',()=>{
  const skipped={...step,id:'previous',status:'skipped',effective_sequence_no:1};
  const next={...step,effective_sequence_no:2,effective_owner_kind:'manager',effective_owner_user_id:'manager'};
  expect(render(execution(2,[skipped,next],true))).toContain('Review start');
  expect(render(execution(2,[skipped,next],false))).toBe('');
 });
 it('does not advertise self-verification',()=>{
  expect(render(execution(2,[{...step,status:'done',completed_by:'me'}]))).toBe('');
  expect(render(execution(2,[{...step,status:'done',completed_by:'other'}]))).toContain('Review verify');
 });
});
