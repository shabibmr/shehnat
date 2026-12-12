import '../../../core/data/api_client.dart';
import '../domain/shipment_execution.dart';

typedef ExecutionPost=Future<ExecutionJson> Function(String path,ExecutionJson body);

final class ShipmentRepository {
  const ShipmentRepository(this.api,this.post,{required this.actorId,this.allowWrites=false});
  final bool allowWrites;
  final BrokerApiClient api;
  final ExecutionPost post;
  final String actorId;

  bool get isCurrent=>api.session.isCurrent;
  Future<void> requireActor()async{
    final a=await api.get('/api/v1/me');
    if(!isCurrent||a['id']!=executionId(actorId)||a['accountType']!='customer')throw StateError('Actor changed');
  }
  Future<void> requireManager()async{
    await requireActor();
    final a=await api.get('/api/v1/me'),p=await api.get('/api/v1/me/party'),m=await api.get('/api/v1/me/manager-profile');
    if(!isCurrent||a['id']!=actorId||a['partyId'] is! String||a['partyId']!=p['id']||p['status']!='active'||
       p['kyc_status']!='approved'||m['role']!='active'||m['profile'] is! Map) { throw StateError('Manager access required'); }
  }
  Future<ActiveShipmentSnapshot> active()async{
    await requireActor();
    final items=(await api.get('/api/v1/me/listings'))['items'] as List;
    final rows=<ActiveShipmentRow>[];var failed=0;
    for(final raw in items.whereType<Map>().where((r)=>r['status']=='live')){
      if(!isCurrent)throw StateError('Session changed');
      try{
        final id=executionId(raw['id']);
        for(final sh in await shipments(id)){
          final w=await load(id,sh.id);
          if(w.listingStatus=='live')rows.add(ActiveShipmentRow(id,raw['listing_number'] as String,w));
        }
      }catch(_){if(!isCurrent)rethrow;failed++;}
    }
    return ActiveShipmentSnapshot(rows,listingsMayBeTruncated:items.length>=100,failedListings:failed);
  }
  Future<List<ShipmentSummary>> shipments(String listingId)async{
    await requireActor();
    final detail=await api.get('/api/v1/me/listings/${executionId(listingId)}');
    final row=detail['listing'] as Map;
    final plan=detail['plan'];
    if(row['id']!=listingId||plan is! Map||row['approved_version_id']==null||
        plan['id']!=row['approved_version_id']) { return []; }
    return (detail['shipments'] as List).map((s)=>ShipmentSummary.fromJson(Map<String,dynamic>.from(s as Map))).toList();
  }

  Future<ShipmentWorkspace> load(String listingId,String shipmentId,{ShipmentWorkspace? moreFrom})async{
    await requireManager();executionId(listingId);executionId(shipmentId);
    final previous=moreFrom?.effective;
    if(moreFrom!=null&&(previous==null||moreFrom.listingId!=listingId||moreFrom.execution.id!=shipmentId||(!previous.hasMore&&!previous.incidentsHasMore)||previous.pagesLoaded>=1001)){
      throw StateError('History page unavailable');
    }
    final detail=await api.get('/api/v1/me/listings/$listingId');
    final row=detail['listing'] as Map;
    final plan=detail['plan'];
    if(row['id']!=listingId||plan is! Map||row['approved_version_id']==null||
       plan['id']!=row['approved_version_id']) { throw StateError('Approved plan required'); }
    final raw=(detail['shipments'] as List).whereType<Map>().singleWhere((s)=>s['id']==shipmentId);
    final summary=ShipmentSummary.fromJson(Map<String,dynamic>.from(raw));
    final funding=await api.get('/api/v1/listings/$listingId/funding');
    if(funding['id']!=listingId||funding['status']!=row['status']||funding['target_cents']!=plan['funding_target_cents'])throw StateError('Listing changed');
    final fullyFunded=fundingTargetReached(funding['target_cents'],funding['raised_cents'],funding['remaining_cents']);
    final executionRaw=await api.get('/api/v1/shipments/$shipmentId/execution');
    final execution=ShipmentExecution.fromJson(executionRaw);
    final amendment=await api.get('/api/v1/shipments/$shipmentId/amendments?offset=0');
    final pages=<ExecutionJson>[];
    if(previous!=null){
      for(var i=1;i<=previous.pagesLoaded;i++){
        pages.add(await api.get('/api/v1/shipments/$shipmentId/amendments?offset=${i*100}'));
      }
    }
    final effective=EffectiveShipmentRead(executionRaw,amendment,execution,extraPages:pages);
    if(previous!=null){
      if(moreFrom!.listingVersion!=row['version']||moreFrom.approvedVersionId!=row['approved_version_id']||moreFrom.execution.version!=execution.version){
        throw StateError('Workspace changed; refresh');
      }
      effective.requirePrefix(previous);
    }
    // Only authoritative mandatory types are exposed; optional evidence and
    // mutation eligibility need a separately verified write contract.
    final required=effective.requiredTypes,allowed=effective.requiredTypes;
    final latest=(await api.get('/api/v1/me/listings/$listingId'))['listing'] as Map;
    final finalExecution=await api.get('/api/v1/shipments/$shipmentId/execution');
    if(finalExecution['shipmentId']!=shipmentId||finalExecution['version']!=execution.version||finalExecution['planRevision']!=effective.revision||
        !sameReadValue(finalExecution['steps'],executionRaw['steps'])||!sameReadValue(finalExecution['history'],executionRaw['history'])){
      throw StateError('Execution changed during read');
    }
    if(previous!=null){
      final firstAgain=await api.get('/api/v1/shipments/$shipmentId/amendments?offset=0');
      for(final key in ['shipmentId','planRevision','effectivePlan','items','incidents','hasMore','incidentsHasMore','executionEnabled','operationsTakeover']){
        if(!sameReadValue(firstAgain[key],amendment[key]))throw StateError('History changed during read');
      }
    }
    await requireManager();
    if(!isCurrent||latest['id']!=listingId||latest['version']!=row['version']||latest['status']!=row['status']||
      latest['approved_version_id']!=row['approved_version_id']||execution.id!=shipmentId||
      execution.steps.any((s)=>!required.containsKey(s.id))) { throw StateError('Workspace changed during read'); }
    return ShipmentWorkspace(execution:execution,summary:summary,listingStatus:row['status'] as String,
      listingId:listingId,listingVersion:executionInt(row['version'],1,2147483647),approvedVersionId:executionId(row['approved_version_id']),
      fullyFunded:fullyFunded,requiredTypes:required,allowedTypes:allowed,effective:effective);
  }

  /// Broker can start/complete owned steps only. Activation and independent
  /// verification are operations-staff actions and are never exposed here.
  Future<ShipmentWorkspace> command(String listingId,ShipmentWorkspace reviewed,
      ExecutionStep step,{required bool complete,List<ExecutionEvidence> evidence=const []})async{
    if(!allowWrites)throw StateError('Shipment execution disabled');
    await requireManager();
    if(reviewed.listingId!=listingId)throw StateError('Listing mismatch');
    final previous=reviewed.execution;
    if(!reviewed.mayExecute||!previous.steps.contains(step))throw StateError('Execution unavailable');
    final fresh=await load(listingId,previous.id);
    final current=fresh.execution;
    if(!fresh.mayExecute||current.version!=previous.version||fresh.listingVersion!=reviewed.listingVersion||fresh.approvedVersionId!=reviewed.approvedVersionId)throw StateError('Execution changed; refresh');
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
    // No attribution from history alone after an ambiguous response.
    if(!isCurrent||result['shipmentId']!=current.id||result['version']!=current.version+1)throw StateError('Action not confirmed');
    final confirmed=await load(listingId,current.id);
    if(!commandRecorded(confirmed.execution,priorVersion:current.version,actorId:actorId,stepId:selected.id,complete:complete))throw StateError('Refresh required');
    return confirmed;
  }
}
