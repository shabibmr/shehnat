import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_deal_broker/features/operations/domain/shipment_execution.dart';
import 'package:shehnat_deal_broker/features/operations/data/shipment_repository.dart';
import 'package:shehnat_deal_broker/core/data/api_client.dart';
import 'package:shehnat_deal_broker/core/domain/session_repository.dart';
import 'package:http/testing.dart';
const id='11111111-1111-1111-1111-111111111111',added='22222222-2222-2222-2222-222222222222';
ExecutionJson execution()=>{'shipmentId':id,'version':2,'derivedStage':null,'planRevision':3,'effectiveCycleDays':12,'operationsTakeover':true,
  'steps':[{'id':added,'shipment_id':id,'name':'Added','owner_kind':'manager','owner_user_id':id,'sequence_no':2,'planned_duration_days':2,
    'effective_owner_kind':'operations','effective_owner_user_id':null,'effective_sequence_no':1,'effective_duration_days':4,'status':'pending','verification_required':true}],'history':[]};
ExecutionJson amendment()=>{'shipmentId':id,'planRevision':3,'effectiveCycleDays':12,'operationsTakeover':true,'executionEnabled':false,
  'effectivePlan':{'steps':[{'id':added,'name':'Added','ownerKind':'operations','ownerUserId':null,'sequenceNo':1,'durationDays':4,'verificationRequired':true,'costCents':'1000','requiredDocuments':['proof']}]},
  'schedule':{'originalCycleDays':10,'effectiveCycleDays':12,'fundedAt':'2026-12-01T00:00:00Z','revisedExpectedAt':'2026-12-13T00:00:00Z','late':true},
  'stepSchedule':[{'stepId':added,'plannedEndAt':null,'startedAt':null,'expectedEndAt':'2026-12-12T00:00:00Z','late':true}],
  'items':[{'id':id,'kind':'add','version':2,'status':'applied','reason':'Synthetic','created_at':'2026-12-01T00:00:00Z'}],
  'incidents':[],'hasMore':false,'incidentsHasMore':false};
void main(){
  test('effective added step, authoritative schedule and history',(){
    final raw=execution(),parsed=ShipmentExecution.fromJson(raw),read=EffectiveShipmentRead(raw,amendment(),parsed);
    expect(parsed.steps.single.owner,'operations');expect(parsed.steps.single.ownerUserId,isNull);
    expect(parsed.steps.single.sequence,1);expect(parsed.stage,isNull);
    expect(read.requiredTypes[added],{'proof'});expect(read.cycleDays,12);expect(read.late,isTrue);
    expect(read.stepDates[added]?.late,isTrue);expect(read.changes.single['status'],'applied');
  });
  for(final key in ['shipmentId','planRevision','effectiveCycleDays','operationsTakeover']){
    test('reject mismatched effective $key',(){
      final raw=execution(),a=amendment();a[key]=null;
      expect(()=>EffectiveShipmentRead(raw,a,ShipmentExecution.fromJson(raw)),throwsA(anything));
    });
  }
  test('disabled execution refuses before dispatch',()async{
    final api=BrokerApiClient('https://example.test',SessionLease(()async=>'synthetic'),MockClient((_)async=>throw StateError('No network')));
    addTearDown(api.invalidate);
    final parsed=ShipmentExecution.fromJson(execution());
    final repo=ShipmentRepository(api,(_,_)async=>throw StateError('No mutation'),actorId:id);
    final workspace=ShipmentWorkspace(execution:parsed,summary:ShipmentSummary.fromJson({'id':id,'name':'Synthetic','shipment_number':1,'planned_start_days':0}),
      listingStatus:'live',fullyFunded:true,requiredTypes:{},allowedTypes:{});
    await expectLater(repo.command(id,workspace,parsed.steps.single,complete:false),throwsStateError);
  });
}
