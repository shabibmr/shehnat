import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_deal_broker/features/operations/domain/shipment_execution.dart';
const id='11111111-1111-1111-1111-111111111111',other='22222222-2222-2222-2222-222222222222';
void main(){
 test('aggregate overrun does not falsely fail target screen',(){
   expect(fundingTargetReached('100000','120000','0'),isTrue);
   expect(fundingTargetReached('100000','90000','10000'),isFalse);
   expect(()=>fundingTargetReached('100000','90000','0'),throwsFormatException);
 });
 test('recovery binds exact action actor and version',(){
   final e=ShipmentExecution.fromJson({'shipmentId':id,'version':2,'derivedStage':0,'steps':[],
     'history':[{'action':'start','version':2,'step_id':id,'actor_id':other,'created_at':'2026-12-12T00:00:00Z'}]});
   expect(commandRecorded(e,priorVersion:1,actorId:other,stepId:id,complete:false),isTrue);
   expect(commandRecorded(e,priorVersion:1,actorId:id,stepId:id,complete:false),isFalse);
   expect(commandRecorded(e,priorVersion:1,actorId:other,stepId:id,complete:true),isFalse);
 });
}
