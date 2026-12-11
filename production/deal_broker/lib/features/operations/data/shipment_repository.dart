import '../../../core/data/api_client.dart';
import '../domain/shipment_execution.dart';

typedef ExecutionPost=Future<ExecutionJson> Function(String path,ExecutionJson body);

final class ShipmentRepository {
  const ShipmentRepository(this.api,this.post,{required this.actorId});
  final BrokerApiClient api;
  final ExecutionPost post;
  final String actorId;

  Future<List<ShipmentSummary>> shipments(String listingId)async{
    final detail=await api.get('/api/v1/me/listings/${executionId(listingId)}');
    final row=detail['listing'] as Map;
    final plan=detail['plan'];
    if(row['id']!=listingId||plan is! Map||row['approved_version_id']==null||
        plan['id']!=row['approved_version_id'])return [];
    return (detail['shipments'] as List).map((s)=>ShipmentSummary.fromJson(Map<String,dynamic>.from(s as Map))).toList();
  }

  Future<ShipmentWorkspace> load(String listingId,String shipmentId)async{
    executionId(listingId);executionId(shipmentId);
    final detail=await api.get('/api/v1/me/listings/$listingId');
    final row=detail['listing'] as Map;
    final plan=detail['plan'];
    if(row['id']!=listingId||plan is! Map||row['approved_version_id']==null||
       plan['id']!=row['approved_version_id'])throw StateError('Approved plan required');
    final raw=(detail['shipments'] as List).whereType<Map>().singleWhere((s)=>s['id']==shipmentId);
    final summary=ShipmentSummary.fromJson(Map<String,dynamic>.from(raw));
    final funding=await api.get('/api/v1/listings/$listingId/funding');
    if(funding['id']!=listingId||funding['status']!=row['status'])throw StateError('Listing changed');
    final target=BigInt.parse(funding['target_cents'] as String);
    final raised=BigInt.parse(funding['raised_cents'] as String);
    final fullyFunded=target>BigInt.zero&&raised==target&&funding['remaining_cents']=='0';
    final execution=ShipmentExecution.fromJson(await api.get('/api/v1/shipments/$shipmentId/execution'));
    final required=<String,Set<String>>{},allowed=<String,Set<String>>{};
    for(final step in (raw['steps'] as List).whereType<Map>()){
      final id=executionId(step['id']);
      final requirements=(step['requirements'] as List).whereType<Map>();
      required[id]=requirements.where((q)=>q['required']==true).map((q)=>q['document_type'] as String).toSet();
      allowed[id]=requirements.map((q)=>q['document_type'] as String).toSet();
    }
    return ShipmentWorkspace(execution:execution,summary:summary,listingStatus:row['status'] as String,
      fullyFunded:fullyFunded,requiredTypes:required,allowedTypes:allowed);
  }

  /// Broker can start/complete owned steps only. Activation and independent
  /// verification are operations-staff actions and are never exposed here.
  Future<ShipmentWorkspace> command(String listingId,ShipmentWorkspace reviewed,
      ExecutionStep step,{required bool complete,List<ExecutionEvidence> evidence=const []})async{
    executionId(actorId);
    final previous=reviewed.execution;
    if(!reviewed.mayExecute||!previous.steps.contains(step))throw StateError('Execution unavailable');
    final fresh=await load(listingId,previous.id);
    final current=fresh.execution;
    if(!fresh.mayExecute||current.version!=previous.version)throw StateError('Execution changed; refresh');
    final selected=current.steps.singleWhere((s)=>s.id==step.id);
    if(complete){
      if(!current.canComplete(selected,actorId))throw StateError('Step cannot be completed');
      fresh.validateEvidence(selected,evidence);
    }else if(evidence.isNotEmpty||!current.canStart(selected,actorId)){
      throw StateError('Step cannot be started');
    }
    final result=await post('/api/v1/shipments/${current.id}/execution',{
      'version':current.version,'action':complete?'complete':'start','stepId':selected.id,
      if(complete)'evidence':evidence.map((e)=>e.toJson()).toList(),
    });
    if(result['shipmentId']!=current.id||result['version']!=current.version+1)throw StateError('Action not confirmed');
    final confirmed=await load(listingId,current.id);
    if(confirmed.execution.version<current.version+1)throw StateError('Refresh required');
    return confirmed;
  }
}
