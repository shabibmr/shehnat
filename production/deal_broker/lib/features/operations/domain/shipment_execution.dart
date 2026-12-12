import 'dart:convert';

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
  bool get finished=>status=='verified'||status=='skipped'||(status=='done'&&!verificationRequired);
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
       steps.map((s)=>s.sequence).toSet().length!=steps.length) { throw const FormatException('Invalid steps'); }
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
    required this.fullyFunded,this.listingId,this.listingVersion,this.approvedVersionId,this.effective,required Map<String,Set<String>> requiredTypes,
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
  final EffectiveShipmentRead? effective;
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

/// The effective snapshot is the server's amended plan, not the original listing.
final class EffectiveShipmentRead{
  EffectiveShipmentRead(ExecutionJson execution,ExecutionJson amendment,ShipmentExecution parsed,{List<ExecutionJson> extraPages=const []}){
    if(executionId(amendment['shipmentId'])!=parsed.id||executionId(execution['shipmentId'])!=parsed.id||
        execution['planRevision']!=amendment['planRevision']||execution['effectiveCycleDays']!=amendment['effectiveCycleDays']||
        execution['operationsTakeover']!=amendment['operationsTakeover']){
      throw StateError('Effective plan changed during read');
    }
    revision=executionInt(amendment['planRevision'],0,2147483647);
    cycleDays=executionInt(amendment['effectiveCycleDays'],0,2147483647);
    takeover=amendment['operationsTakeover'] as bool;
    executionEnabled=amendment['executionEnabled'] as bool;
    final plan=amendment['effectivePlan'] as Map;
    final rows=(plan['steps'] as List).map((e)=>Map<String,dynamic>.from(e as Map)).toList();
    final ids=rows.map((e)=>executionId(e['id'])).toSet();
    if(ids.length!=rows.length||ids.length!=parsed.steps.length||parsed.steps.any((s)=>!ids.contains(s.id))){
      throw StateError('Effective step identity mismatch');
    }
    final docs=<String,Set<String>>{};
    for(final row in rows){
      final id=executionId(row['id']),step=parsed.steps.singleWhere((s)=>s.id==id);
      if(row['sequenceNo']!=step.sequence||row['ownerKind']!=step.owner||row['ownerUserId']!=step.ownerUserId||
          row['durationDays']!=step.duration||row['name']!=step.name||row['verificationRequired']!=step.verificationRequired){
        throw StateError('Effective step changed');
      }
      final cost=row['costCents'];
      if(cost is! String||!RegExp(r'^(0|[1-9][0-9]{0,17})$').hasMatch(cost))throw const FormatException('Invalid effective cost');
      final types=(row['requiredDocuments'] as List).cast<String>();
      if(types.toSet().length!=types.length||types.any((t)=>t.trim().isEmpty||t.length>100))throw const FormatException('Invalid evidence types');
      docs[id]=Set.unmodifiable(types);
    }
    requiredTypes=Map.unmodifiable(docs);
    final schedule=amendment['schedule'];
    if(schedule!=null){
      if(schedule is! Map||schedule['effectiveCycleDays']!=cycleDays)throw StateError('Schedule changed');
      originalCycleDays=executionInt(schedule['originalCycleDays'],0,2147483647);
      fundedAt=executionDate(schedule['fundedAt']);
      revisedExpectedAt=executionDate(schedule['revisedExpectedAt']);
      late=schedule['late'] as bool;
    }
    final dates=<String,EffectiveStepSchedule>{};
    for(final raw in (amendment['stepSchedule'] as List).cast<Map>()){
      final id=executionId(raw['stepId']);
      if(!ids.contains(id)||dates.containsKey(id))throw StateError('Invalid step schedule identity');
      dates[id]=EffectiveStepSchedule(executionDate(raw['plannedEndAt']),executionDate(raw['startedAt']),executionDate(raw['expectedEndAt']),raw['late'] as bool);
    }
    stepDates=Map.unmodifiable(dates);
    final allChanges=<ExecutionJson>[],allIncidents=<ExecutionJson>[];
    var moreChanges=true,moreIncidents=true;
    for(final page in [amendment,...extraPages]){
      if(!moreChanges&&!moreIncidents)throw StateError('Unexpected history page');
      for(final key in ['shipmentId','planRevision','effectiveCycleDays','operationsTakeover','executionEnabled','effectivePlan']){
        if(!sameReadValue(amendment[key],page[key]))throw StateError('History snapshot changed');
      }
      final changePage=_history(page['items']),incidentPage=_history(page['incidents']);
      final nextChanges=page['hasMore'] as bool,nextIncidents=page['incidentsHasMore'] as bool;
      _append(allChanges,changePage,moreChanges,nextChanges);
      _append(allIncidents,incidentPage,moreIncidents,nextIncidents);
      moreChanges=nextChanges;moreIncidents=nextIncidents;
    }
    changes=List.unmodifiable(allChanges);incidents=List.unmodifiable(allIncidents);
    comparisons=List.unmodifiable(changes.map(AmendmentComparison.fromJson));
    resolutions=List.unmodifiable(incidents.map(IncidentDisclosure.fromJson));
    hasMore=moreChanges;incidentsHasMore=moreIncidents;
    pagesLoaded=1+extraPages.length;
  }
  static List<ExecutionJson> _history(Object? value){
    final rows=(value as List).map((e)=>Map<String,dynamic>.from(e as Map)).toList();
    if(rows.length>100||rows.map((r)=>executionId(r['id'])).toSet().length!=rows.length)throw StateError('Invalid history page');
    for(final row in rows){
      executionInt(row['version'],1,2147483647);executionDate(row['created_at'])!;
      if(row['status'] is! String||row['reason'] is! String)throw const FormatException('Invalid history');
    }
    return List.unmodifiable(rows.map((r)=>Map<String,dynamic>.unmodifiable(r)));
  }
  static void _append(List<ExecutionJson> loaded,List<ExecutionJson> page,bool previousMore,bool nextMore){
    if((!previousMore&&(page.isNotEmpty||nextMore))||(nextMore&&page.length!=100)){
      throw StateError('Inconsistent history pagination');
    }
    final ids=loaded.map((r)=>r['id']).toSet();
    if(page.any((r)=>!ids.add(r['id'])))throw StateError('Duplicate history; refresh');
    loaded.addAll(page);
  }
  void requirePrefix(EffectiveShipmentRead previous){
    if(revision!=previous.revision||takeover!=previous.takeover||cycleDays!=previous.cycleDays||
        changes.length<previous.changes.length||incidents.length<previous.incidents.length||
        !sameReadValue(changes.take(previous.changes.length).toList(),previous.changes)||
        !sameReadValue(incidents.take(previous.incidents.length).toList(),previous.incidents)){
      throw StateError('History changed; refresh from first page');
    }
  }
  late final int revision,cycleDays,pagesLoaded;
  late final bool takeover,executionEnabled,hasMore,incidentsHasMore;
  int? originalCycleDays;
  DateTime? fundedAt,revisedExpectedAt;
  bool? late;
  late final Map<String,Set<String>> requiredTypes;
  late final Map<String,EffectiveStepSchedule> stepDates;
  late final List<ExecutionJson> changes,incidents;
  late final List<AmendmentComparison> comparisons;
  late final List<IncidentDisclosure> resolutions;
}
final class EffectiveStepSchedule{
  const EffectiveStepSchedule(this.plannedEndAt,this.startedAt,this.expectedEndAt,this.late);
  final DateTime? plannedEndAt,startedAt,expectedEndAt;
  final bool late;
}

/// JSON comparison ignores object key order but preserves list order and values.
bool sameReadValue(Object? a,Object? b){
  Object? canonical(Object? value){
    if(value is Map){
      final keys=value.keys.cast<String>().toList()..sort();
      return {for(final key in keys)key:canonical(value[key])};
    }
    if(value is List)return value.map(canonical).toList();
    return value;
  }
  return jsonEncode(canonical(a))==jsonEncode(canonical(b));
}

/// Exact historical step snapshot; cost is planned, never actual or payable.
final class HistoricalStep{
  HistoricalStep.fromJson(ExecutionJson json):
    id=executionId(json['id']),name=json['name'] as String,
    sequence=executionInt(json['sequenceNo'],1,2147483647),
    duration=executionInt(json['durationDays'],0,365),
    owner=json['ownerKind'] as String,
    assignee=json['ownerUserId']==null?null:executionId(json['ownerUserId']),
    stageId=json['stageId']==null?null:executionId(json['stageId']),
    verification=json['verificationRequired'] as bool,
    requiredDocuments=List.unmodifiable((json['requiredDocuments'] as List).cast<String>()),
    cost=_cost(json['costCents']){
    if(name.trim().isEmpty||!const {'manager','operations'}.contains(owner)||
        requiredDocuments.toSet().length!=requiredDocuments.length||
        requiredDocuments.any((s)=>s.trim().isEmpty||s.length>100)){
      throw const FormatException('Invalid historical step');
    }
  }
  static BigInt _cost(Object? value){
    if(value is! String||!RegExp(r'^(0|[1-9][0-9]{0,17})$').hasMatch(value))throw const FormatException('Invalid historical cost');
    return BigInt.parse(value);
  }
  final String id,name,owner;
  final String? assignee,stageId;
  final int sequence,duration;
  final bool verification;
  final List<String> requiredDocuments;
  final BigInt cost;
  ExecutionJson toJson()=>{'id':id,'name':name,'sequenceNo':sequence,'durationDays':duration,'ownerKind':owner,
    'ownerUserId':assignee,'stageId':stageId,'verificationRequired':verification,'requiredDocuments':requiredDocuments,'costCents':cost.toString()};
}
final class HistoricalStepDifference{
  const HistoricalStepDifference(this.before,this.after);
  final HistoricalStep? before,after;
  String get id=>(before??after!).id;
}
final class AmendmentComparison{
  AmendmentComparison.fromJson(ExecutionJson j):
    id=executionId(j['id']),kind=j['kind'] as String,status=j['status'] as String,
    version=executionInt(j['version'],1,2147483647),
    baseRevision=executionInt(j['base_revision'],0,2147483647),
    appliedRevision=j['applied_revision']==null?null:executionInt(j['applied_revision'],1,2147483647),
    changesCost=j['changes_cost'] as bool,reason=j['reason'] as String,
    decisionReason=j['decision_reason'] as String?,createdAt=executionDate(j['created_at'])!,
    evidenceId=executionId(j['evidence_version_id']),
    before=_snapshot(j['before_snapshot']),after=_snapshot(j['after_snapshot']){
    if(!const {'duration','owner','reorder','stage','skip','assigned_user','cost','add','remove'}.contains(kind)||
       !const {'proposed','reviewed','applied','rejected','cancelled'}.contains(status)||
       (status=='applied')!=(appliedRevision!=null)||
       (appliedRevision!=null&&appliedRevision!<=baseRevision)){
      throw const FormatException('Invalid amendment history');
    }
  }
  static List<HistoricalStep> _snapshot(Object? raw){
    final rows=((raw as Map)['steps'] as List).map((s)=>HistoricalStep.fromJson(Map<String,dynamic>.from(s as Map))).toList();
    if(rows.map((s)=>s.id).toSet().length!=rows.length||rows.map((s)=>s.sequence).toSet().length!=rows.length){
      throw const FormatException('Duplicate snapshot step');
    }
    rows.sort((a,b)=>a.sequence.compareTo(b.sequence));
    return List.unmodifiable(rows);
  }
  final String id,kind,status,reason,evidenceId;
  final String? decisionReason;
  final int version,baseRevision;
  final int? appliedRevision;
  final bool changesCost;
  final DateTime createdAt;
  final List<HistoricalStep> before,after;
  BigInt get beforeCost=>before.fold(BigInt.zero,(n,s)=>n+s.cost);
  BigInt get afterCost=>after.fold(BigInt.zero,(n,s)=>n+s.cost);
  BigInt get costDelta=>afterCost-beforeCost;
  List<HistoricalStepDifference> get differences{
    final old={for(final s in before)s.id:s},next={for(final s in after)s.id:s};
    return List.unmodifiable([
      for(final id in {...old.keys,...next.keys})
        if(!sameReadValue(old[id]?.toJson(),next[id]?.toJson()))HistoricalStepDifference(old[id],next[id])
    ]);
  }
}
final class IncidentDisclosure{
  IncidentDisclosure.fromJson(ExecutionJson j):id=executionId(j['id']),kind=j['incident_kind'] as String,
    outcome=j['proposed_outcome'] as String?,status=j['status'] as String,
    version=executionInt(j['version'],1,2147483647),reason=j['reason'] as String,
    decisionReason=j['decision_reason'] as String?,createdAt=executionDate(j['created_at'])!,
    evidenceId=executionId(j['evidence_version_id']){
    if(!const {'delay','lost','seized','rejected','unpaid'}.contains(kind)||
       !const {'reported','reviewed','resolved','rejected'}.contains(status)||
       ((kind=='delay')!=(outcome==null))||(outcome!=null&&!const {'write_off','resale'}.contains(outcome))){
      throw const FormatException('Invalid incident history');
    }
  }
  final String id,kind,status,reason,evidenceId;
  final String? outcome,decisionReason;
  final int version;
  final DateTime createdAt;
}
String historicalMoney(BigInt value){
  final n=value.abs(),hundred=BigInt.from(100);
  return '${value.isNegative?'-':''}${n~/hundred}.${(n%hundred).toString().padLeft(2,'0')}';
}
