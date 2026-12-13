import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;
import 'package:shehnat_deal_broker/app.dart';
import 'package:shehnat_deal_broker/features/access/data/broker_access_repository.dart';
import 'package:shehnat_deal_broker/features/operations/presentation/shipment_pages.dart';
import 'package:shehnat_deal_broker/features/funding/data/funding_repository.dart';
import 'package:shehnat_deal_broker/features/funding/data/secure_deposit_store.dart';
import 'package:shehnat_deal_broker/features/funding/domain/funding.dart';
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
  'items':[{...row(0),'id':id,'kind':'add','version':2,'status':'applied','applied_revision':3,'base_revision':2,'reason':'Synthetic'}],
  'incidents':[],'hasMore':false,'incidentsHasMore':false};
const root='/api/v1/me/listings/$id';
ExecutionJson listing()=>{'id':id,'listing_number':'SYNTHETIC-1','status':'live','version':3,'current_revision':1,'approved_version_id':added};
ExecutionJson detail()=>{'listing':listing(),'plan':{'id':added,'funding_target_cents':'105000'},'shipments':[{'id':id,'name':'Synthetic shipment','shipment_number':1,'planned_start_days':0}]};
ExecutionJson historical({String step=added,String cost='1000',int duration=2,int seq=1})=>{'id':step,'name':'Synthetic step','sequenceNo':seq,'durationDays':duration,'ownerKind':'manager','ownerUserId':null,'stageId':null,'verificationRequired':true,'requiredDocuments':['proof'],'costCents':cost};
ExecutionJson row(int i)=>{'id':'00000000-0000-0000-0000-${i.toString().padLeft(12,'0')}','kind':'duration','version':1,'status':'proposed','reason':'Change $i','created_at':'2026-12-01T00:00:00Z',
 'before_snapshot':{'steps':[historical()]},'after_snapshot':{'steps':[historical(duration:4)]},'base_revision':2,'applied_revision':null,'changes_cost':false,'evidence_version_id':added,'decision_reason':null};
ExecutionJson page(int offset,{bool changed=false}){
  final a=amendment();
  a['items']=offset==0?[for(var i=0;i<100;i++)row(i)]:[row(changed?99:100)];
  a['hasMore']=offset==0;
  return a;
}
ExecutionJson answer(String path,int offset)=>switch(path){
  '/api/v1/me'=>{'id':id,'accountType':'customer','partyId':added,'permissions':['listing.create']},
  '/api/v1/me/party'=>{'id':added,'status':'active','kyc_status':'approved'},
  '/api/v1/me/manager-profile'=>{'role':'active','profile':{'trading_name':'Synthetic'}},
  '/api/v1/me/applications'=>{'items':[]},
  '/api/v1/me/listings'=>{'items':[listing()]},
  root=>detail(),
  '/api/v1/listings/$id/funding'=>{'id':id,'status':'live','target_cents':'105000','raised_cents':'105000','remaining_cents':'0'},
  '/api/v1/shipments/$id/execution'=>execution(),
  '/api/v1/shipments/$id/amendments'=>page(offset),
  _=>throw StateError('Unexpected path $path'),
};
void main(){
  test('amendment comparison preserves exact planned cost and changed step',(){
    final j=row(0);
    j['kind']='cost';j['changes_cost']=true;
    j['before_snapshot']={'steps':[historical(cost:'9007199254740993')]};
    j['after_snapshot']={'steps':[historical(cost:'9007199254740994')]};
    final comparison=AmendmentComparison.fromJson(j);
    expect(comparison.costDelta,BigInt.one);
    expect(historicalMoney(comparison.costDelta),'0.01');
    expect(comparison.differences.single.before?.id,added);
    expect(comparison.appliedRevision,isNull);
  });
  test('amendment added and removed steps retain original identity',(){
    final j=row(0);
    j['before_snapshot']={'steps':[historical()]};
    j['after_snapshot']={'steps':[historical(step:id)]};
    final differences=AmendmentComparison.fromJson(j).differences;
    expect(differences.length,2);
    expect(differences.first.after,isNull);
    expect(differences.last.before,isNull);
  });
  for(final mode in ['duplicate step','bad cost','wrong applied revision','bad evidence']){
    test('reject malformed amendment $mode',(){
      final j=row(0);
      if(mode=='duplicate step'){j['after_snapshot']={'steps':[historical(),historical(seq:2)]};}
      if(mode=='bad cost'){j['after_snapshot']={'steps':[historical(cost:'1.5')]};}
      if(mode=='wrong applied revision'){j['status']='applied';j['applied_revision']=2;}
      if(mode=='bad evidence'){j['evidence_version_id']='bad';}
      expect(()=>AmendmentComparison.fromJson(j),throwsA(anything));
    });
  }
  test('incident disclosure validates proposed outcome and does not infer settlement',(){
    final j={'id':id,'incident_kind':'lost','proposed_outcome':'write_off','status':'reviewed','version':2,
      'reason':'Synthetic incident','decision_reason':'Reviewed only','created_at':'2026-12-01T00:00:00Z','evidence_version_id':added};
    final incident=IncidentDisclosure.fromJson(j);
    expect(incident.status,'reviewed');expect(incident.outcome,'write_off');
    expect(incident.decisionReason,'Reviewed only');
    expect(()=>IncidentDisclosure.fromJson({...j,'incident_kind':'delay'}),throwsFormatException);
  });
  test('shared offset independent incident history validates complete rows',(){
    final raw=execution(),a=page(0);
    a['incidents']=[{'id':id,'incident_kind':'delay','proposed_outcome':null,'status':'resolved','version':2,'reason':'Synthetic delay',
      'decision_reason':'Resolved','created_at':'2026-12-01T00:00:00Z','evidence_version_id':added}];
    final first=EffectiveShipmentRead(raw,a,ShipmentExecution.fromJson(raw),extraPages:[page(100)]);
    expect(first.comparisons.length,101);expect(first.resolutions.single.status,'resolved');
    expect(first.incidentsHasMore,isFalse);
    final bad=page(100);bad['incidents']=a['incidents'];
    expect(()=>EffectiveShipmentRead(raw,a,ShipmentExecution.fromJson(raw),extraPages:[bad]),throwsStateError);
  });
  test('approved skipped step is finished without inventing verification',(){
    final raw=execution();raw['steps'][0]['status']='skipped';
    final step=ShipmentExecution.fromJson(raw).steps.single;
    expect(step.finished,isTrue);expect(step.awaitingVerification,isFalse);
  });
  for(final mode in ['success','wrong target','wrong shipment','stale execution','revoked session','pagination','duplicate page']){
    test('owned shipment repository: $mode',()async{
      final lease=SessionLease(()async=>'synthetic');
      var executionReads=0;
      final api=BrokerApiClient('https://example.test',lease,MockClient((req)async{
        expect(req.method,'GET');
        final path=req.url.path,offset=int.parse(req.url.queryParameters['offset']??'0');
        final value=answer(path,offset);
        if(path.endsWith('/funding')&&mode=='wrong target'){value['target_cents']='1';}
        if(path.endsWith('/execution')){
          executionReads++;
          if(mode=='wrong shipment'){value['shipmentId']=added;}
          if(mode=='stale execution'&&executionReads==2){value['version']=3;}
        }
        if(path.endsWith('/amendments')){
          if(mode=='revoked session'){lease.revoke();}
          if(mode=='duplicate page'&&offset==100){value['items']=[row(99)];}
        }
        return http.Response(jsonEncode(value),200);
      }));
      addTearDown(api.invalidate);
      final repo=ShipmentRepository(api,(_,_)async=>throw StateError('No mutation'),actorId:id);
      if(const ['wrong target','wrong shipment','stale execution','revoked session'].contains(mode)){
        await expectLater(repo.load(id,id),throwsA(anything));
      }else{
        final first=await repo.load(id,id);
        expect(first.effective?.changes.length,100);
        expect(first.requiredTypes[added],{'proof'});
        if(mode=='pagination'){
          final next=await repo.load(id,id,moreFrom:first);
          expect(next.effective?.changes.length,101);
          expect(next.effective?.hasMore,isFalse);
        }else if(mode=='duplicate page'){
          await expectLater(repo.load(id,id,moreFrom:first),throwsStateError);
        }
      }
    });
  }
  test('disabled deposit and replay refuse before dispatch or storage',()async{
    final api=BrokerApiClient('https://example.test',SessionLease(()async=>'synthetic'),MockClient((_)async=>throw StateError('No network')));
    addTearDown(api.invalidate);
    final repo=FundingRepository(api,(_,_,{idempotencyKey})async=>throw StateError('No mutation'),actorId:id,
      store:const SecureDepositIntentStore(PlatformDepositStorage()),newKey:secureDepositKey);
    final intent=DepositIntent(actorId:id,listingId:id,approvedVersionId:added,version:1,amountCents:'100',key:'synthetic');
    await expectLater(repo.retryPending(intent),throwsStateError);
    await expectLater(repo.requireWriter(),throwsStateError);
  });
  testWidgets('approved workspace opens owned shipment execution read only',(tester)async{
    tester.view.physicalSize=const Size(400,1600);
    tester.view.devicePixelRatio=1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final api=BrokerApiClient('https://example.test',SessionLease(()async=>'synthetic'),MockClient((req)async{
      expect(req.method,'GET');
      final value=answer(req.url.path,int.parse(req.url.queryParameters['offset']??'0'));
      return http.Response(jsonEncode(value),200);
    }));
    addTearDown(api.invalidate);
    final access=BrokerAccessRepository(api);
    await tester.pumpWidget(DealBrokerApp(repository:access,profileRepository:access));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Shipments'));await tester.pumpAndSettle();
    await tester.tap(find.text('View execution'));await tester.pumpAndSettle();
    expect(find.byType(ShipmentExecutionPage),findsOneWidget);
    expect(find.text('Read-only execution. Commands are disabled.'),findsOneWidget);
    expect(find.text('Start step'),findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('protected amendment comparison expands exact historical planned costs and incident decision',(tester)async{
    tester.view.physicalSize=const Size(400,1600);
    tester.view.devicePixelRatio=1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final lease=SessionLease(()async=>'synthetic');
    final api=BrokerApiClient('https://example.test',lease,MockClient((req)async{
      expect(req.method,'GET');
      final value=answer(req.url.path,int.parse(req.url.queryParameters['offset']??'0'));
      if(req.url.path.endsWith('/amendments')){
        final change=row(0);
        change.addAll({'kind':'cost','status':'applied','version':3,'applied_revision':3,
          'changes_cost':true,'reason':'Synthetic cost comparison','decision_reason':'Independent review completed',
          'before_snapshot':{'steps':[historical(cost:'1000')]},'after_snapshot':{'steps':[historical(cost:'1250')]}});
        value['items']=[change];value['hasMore']=false;
        value['incidents']=[{'id':id,'incident_kind':'lost','proposed_outcome':'write_off','status':'reviewed','version':2,
          'reason':'Synthetic incident','decision_reason':'Review pending execution','created_at':'2026-12-01T00:00:00Z','evidence_version_id':added}];
      }
      return http.Response(jsonEncode(value),200);
    }));
    addTearDown(api.invalidate);
    final access=BrokerAccessRepository(api);
    await tester.pumpWidget(DealBrokerApp(repository:access,profileRepository:access));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Shipments'));await tester.pumpAndSettle();
    await tester.tap(find.text('View execution'));await tester.pumpAndSettle();
    expect(find.byType(ShipmentExecutionPage),findsOneWidget);
    final tile=find.text('cost · applied · v3');
    await tester.scrollUntilVisible(tile,400,scrollable:find.byType(Scrollable).first);
    await tester.ensureVisible(tile);
    await tester.pumpAndSettle();
    await tester.tap(tile);await tester.pumpAndSettle();
    expect(find.text('Base revision: 2'),findsOneWidget);
    expect(find.text('Applied revision: 3'),findsOneWidget);
    expect(find.text('Before planned cost: USD 10.00'),findsOneWidget);
    expect(find.text('Proposed planned cost: USD 12.50'),findsOneWidget);
    expect(find.text('Planned cost difference: USD 2.50'),findsOneWidget);
    expect(find.text('Cost-changing amendment. Not an approved payment.'),findsOneWidget);
    expect(find.text('Independent review completed'),findsOneWidget);
    expect(find.text('Before: Synthetic step'),findsOneWidget);
    expect(find.text('Proposed after: Synthetic step'),findsOneWidget);
    final incident=find.text('lost · reviewed · v2');
    await tester.scrollUntilVisible(incident,400,scrollable:find.byType(Scrollable).first);
    expect(find.text('Proposed outcome: write_off'),findsOneWidget);
    expect(find.text('Review pending execution'),findsOneWidget);
    expect(find.text('Incident status is not a financial settlement or refund receipt.'),findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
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
