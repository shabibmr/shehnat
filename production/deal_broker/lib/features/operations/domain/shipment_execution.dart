typedef ExecutionJson = Map<String,dynamic>;

String executionId(Object? v) {
  if(v is! String || !RegExp(r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$').hasMatch(v)) {
    throw const FormatException('Invalid identifier');
  }
  return v;
}
int executionInt(Object? v,int min,int max) {
  if(v is! int||v<min||v>max)throw const FormatException('Invalid execution number');
  return v;
}
DateTime? executionDate(Object? v) {
  if(v==null)return null;
  if(v is! String||!RegExp(r'(Z|[+-][0-9]{2}:[0-9]{2})$').hasMatch(v))throw const FormatException('Invalid timestamp');
  return DateTime.parse(v).toUtc();
}
final class ExecutionEvidence {
  ExecutionEvidence({required this.type,required this.versionId}) {
    executionId(versionId);
    if(type.trim().isEmpty||type.length>100)throw const FormatException('Invalid document type');
  }
  final String type,versionId;
  ExecutionJson toJson()=>{'documentType':type,'documentVersionId':versionId};
}
final class ExecutionStep {
  ExecutionStep.fromJson(ExecutionJson j):id=executionId(j['id']),shipmentId=executionId(j['shipment_id']),
    name=j['name'] as String,owner=(j['effective_owner_kind']??j['owner_kind']) as String,
    ownerUserId=_ownerId(j),
    sequence=executionInt(j['effective_sequence_no']??j['sequence_no'],1,2147483647),
    duration=executionInt(j['effective_duration_days']??j['planned_duration_days'],0,365),
    status=j['status'] as String,verificationRequired=j['verification_required'] as bool,
    completedAt=executionDate(j['completed_at']),verifiedAt=executionDate(j['verified_at']);
  static String? _ownerId(ExecutionJson j){
    final value=j.containsKey('effective_owner_user_id')?j['effective_owner_user_id']:j['owner_user_id'];
    return value==null?null:executionId(value);
  }
  final String id,shipmentId,name,owner,status;
  final String? ownerUserId;
  final int sequence,duration;
  final bool verificationRequired;
  final DateTime? completedAt,verifiedAt;
  bool get finished=>status=='verified'||(status=='done'&&!verificationRequired);
  bool get awaitingVerification=>status=='done'&&verificationRequired;
  bool ownedBy(String actorId)=>owner=='manager'&&(ownerUserId==null||ownerUserId==actorId);
}
final class ExecutionHistory {
  ExecutionHistory.fromJson(ExecutionJson j):action=j['action'] as String,
    version=executionInt(j['version'],1,2147483647),
    stepId=j['step_id']==null?null:executionId(j['step_id']),
    actorId=j['actor_id']==null?null:executionId(j['actor_id']),
    at=executionDate(j['created_at'])!;
  final String action;
  final String? stepId,actorId;
  final int version;
  final DateTime at;
}
final class ShipmentExecution {
  ShipmentExecution.fromJson(ExecutionJson j):id=executionId(j['shipmentId']),
    version=executionInt(j['version'],0,2147483647),
    stage=j['derivedStage']==null?null:executionInt(j['derivedStage'],0,6),
    steps=List.unmodifiable((j['steps'] as List).map((s)=>ExecutionStep.fromJson(Map<String,dynamic>.from(s as Map)))),
    history=List.unmodifiable((j['history'] as List).map((h)=>ExecutionHistory.fromJson(Map<String,dynamic>.from(h as Map)))) {
    if(steps.any((s)=>s.shipmentId!=id)||steps.map((s)=>s.id).toSet().length!=steps.length||
       steps.map((s)=>s.sequence).toSet().length!=steps.length)throw const FormatException('Invalid steps');
  }
  final String id;
  final int version;
  final int? stage;
  final List<ExecutionStep> steps;
  final List<ExecutionHistory> history;
  bool get activated=>version>0;
  bool canStart(ExecutionStep s,String actorId)=>activated&&steps.contains(s)&&s.ownedBy(actorId)&&
    s.status=='pending'&&steps.where((x)=>x.sequence<s.sequence).every((x)=>x.finished);
  bool canComplete(ExecutionStep s,String actorId)=>activated&&steps.contains(s)&&s.ownedBy(actorId)&&s.status=='in_progress';
}
final class ShipmentSummary {
  ShipmentSummary.fromJson(ExecutionJson j):id=executionId(j['id']),name=j['name'] as String,
    number=executionInt(j['shipment_number'],1,2147483647),
    plannedStartDays=executionInt(j['planned_start_days'],0,365);
  final String id,name;
  final int number,plannedStartDays;
}
final class ShipmentWorkspace {
  ShipmentWorkspace({required this.execution,required this.summary,required this.listingStatus,
    required this.fullyFunded,this.listingId,this.listingVersion,this.approvedVersionId,required Map<String,Set<String>> requiredTypes,
    required Map<String,Set<String>> allowedTypes}):
    requiredTypes=Map.unmodifiable(requiredTypes.map((k,v)=>MapEntry(k,Set<String>.unmodifiable(v)))),
    allowedTypes=Map.unmodifiable(allowedTypes.map((k,v)=>MapEntry(k,Set<String>.unmodifiable(v)))) {
    if(execution.id!=summary.id)throw StateError('Shipment mismatch');
  }
  final ShipmentExecution execution;
  final ShipmentSummary summary;
  final String listingStatus;
  final String? listingId,approvedVersionId;
  final int? listingVersion;
  final bool fullyFunded;
  final Map<String,Set<String>> requiredTypes,allowedTypes;
  bool get mayExecute=>listingStatus=='live'&&fullyFunded&&execution.activated;
  void validateEvidence(ExecutionStep step,List<ExecutionEvidence> evidence){
    final required=requiredTypes[step.id],allowed=allowedTypes[step.id];
    if(required==null||allowed==null||evidence.length>30||
      !evidence.map((e)=>e.type).toSet().containsAll(required)||
      evidence.any((e)=>!allowed.contains(e.type))||
      evidence.map((e)=>e.versionId.toLowerCase()).toSet().length!=evidence.length){
      throw StateError('Missing or invalid step evidence');
    }
  }
}

bool fundingTargetReached(Object? target,Object? raised,Object? remaining){
  BigInt parse(Object? v){
    if(v is! String||!RegExp(r'^(0|[1-9][0-9]{0,17})$').hasMatch(v))throw const FormatException('Invalid funding amount');
    return BigInt.parse(v);
  }
  final t=parse(target),r=parse(raised),m=parse(remaining);
  if(t<=BigInt.zero||m!=(r>=t?BigInt.zero:t-r))throw const FormatException('Inconsistent funding summary');
  // Aggregate net capital can include Treasury overrun funding. This is only
  // a necessary client-side screen; shipment_execute checks initial capital.
  return r>=t&&m==BigInt.zero;
}
bool commandRecorded(ShipmentExecution e,{required int priorVersion,required String actorId,required String stepId,required bool complete}){
  return e.version>=priorVersion+1&&e.history.any((h)=>h.version==priorVersion+1&&h.actorId==actorId&&h.stepId==stepId&&h.action==(complete?'complete':'start'));
}
DateTime? actualEvent(ShipmentExecution e,String action,{String? stepId}){
  final rows=e.history.where((h)=>h.action==action&&h.stepId==stepId).toList();
  return rows.length==1?rows.single.at:null;
}
DateTime? indicativeStepDue(ShipmentExecution e,ExecutionStep step){
  final start=actualEvent(e,'start',stepId:step.id);
  return start?.add(Duration(days:step.duration));
}
final class ActiveShipmentRow{
 const ActiveShipmentRow(this.listingId,this.reference,this.workspace);
 final String listingId,reference;
 final ShipmentWorkspace workspace;
}
final class ActiveShipmentSnapshot{
 ActiveShipmentSnapshot(List<ActiveShipmentRow> rows,{required this.listingsMayBeTruncated,required this.failedListings})
   :rows=List.unmodifiable(rows);
 final List<ActiveShipmentRow> rows;
 final bool listingsMayBeTruncated;
 final int failedListings;
}
