import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_deal_broker/features/operations/domain/shipment_execution.dart';
const id='11111111-1111-1111-1111-111111111111';
const other='22222222-2222-2222-2222-222222222222';
Map<String,dynamic> step(String key,int seq,String status,{String owner='manager',bool verify=false,String? assigned})=>{
  'id':key,'shipment_id':id,'name':'Synthetic step','owner_kind':owner,'owner_user_id':assigned,
  'sequence_no':seq,'planned_duration_days':2,'status':status,'verification_required':verify,
};
ShipmentExecution execution(List<Map<String,dynamic>> steps,{int version=1})=>ShipmentExecution.fromJson({
  'shipmentId':id,'version':version,'derivedStage':0,'steps':steps,'history':[],
});
void main(){
  test('activation, preceding steps and verification gate start',(){
    final pending=step(other,2,'pending');
    final e=execution([step(id,1,'done',verify:true),pending]);
    expect(e.canStart(e.steps.last,id),isFalse);
    final ready=execution([step(id,1,'verified',verify:true),pending]);
    expect(ready.canStart(ready.steps.last,id),isTrue);
    final inactive=execution([step(id,1,'pending')],version:0);
    expect(inactive.canStart(inactive.steps.first,id),isFalse);
  });
  test('staff and differently assigned steps cannot be completed',(){
    final staff=execution([step(id,1,'in_progress',owner:'operations')]);
    expect(staff.canComplete(staff.steps.first,id),isFalse);
    final assigned=execution([step(id,1,'in_progress',assigned:other)]);
    expect(assigned.canComplete(assigned.steps.first,id),isFalse);
  });
  test('mandatory evidence cannot be bypassed',(){
    final e=execution([step(id,1,'in_progress')]);
    final w=ShipmentWorkspace(execution:e,summary:ShipmentSummary.fromJson({
      'id':id,'name':'Synthetic shipment','shipment_number':1,'planned_start_days':0}),
      listingStatus:'live',fullyFunded:true,requiredTypes:{id:{'proof'}},allowedTypes:{id:{'proof'}});
    expect(()=>w.validateEvidence(e.steps.first,[]),throwsStateError);
    expect(()=>w.validateEvidence(e.steps.first,[ExecutionEvidence(type:'wrong',versionId:other)]),throwsStateError);
    w.validateEvidence(e.steps.first,[ExecutionEvidence(type:'proof',versionId:other)]);
  });
}
