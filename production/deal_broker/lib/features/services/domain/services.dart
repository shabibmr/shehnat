typedef ServiceJson=Map<String,dynamic>;
String serviceId(Object? v){
  if(v is! String||!RegExp(r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$').hasMatch(v))throw const FormatException('Invalid identifier');
  return v;
}
BigInt serviceCents(Object? v){
  if(v is! String||!RegExp(r'^(0|[1-9][0-9]{0,19})$').hasMatch(v))throw const FormatException('Invalid amount');
  return BigInt.parse(v);
}
String serviceMoney(BigInt v){
  final n=v.abs(),h=BigInt.from(100);
  return '${v.isNegative?'-':''}${n~/h}.${(n%h).toString().padLeft(2,'0')}';
}
final class OwnedDocument {
  OwnedDocument.fromJson(ServiceJson j):id=serviceId(j['id']),type=j['document_type'] as String,
    status=j['status'] as String,createdAt=DateTime.parse(j['created_at'] as String).toUtc();
  final String id,type,status;
  final DateTime createdAt;
}
final class DocumentIndex {
  DocumentIndex(List<OwnedDocument> documents):documents=List.unmodifiable(documents);
  final List<OwnedDocument> documents;
  bool get mayBeTruncated=>documents.length>=100;
  List<OwnedDocument> filter(String type)=>documents.where((d)=>type.isEmpty||d.type==type).toList();
}
enum ActivityKind { correctListing, reviewOffer, depositDeadline, startStep, completeStep }
final class BrokerActivity {
  BrokerActivity({required this.kind,required this.listingId,required this.label,this.shipmentId,this.stepId,this.due}){
    serviceId(listingId);
    if(shipmentId!=null)serviceId(shipmentId);
    if(stepId!=null)serviceId(stepId);
  }
  final ActivityKind kind;
  final String listingId,label;
  final String? shipmentId,stepId;
  final DateTime? due;
}
List<BrokerActivity> stepActivities(String listingId,String actorId,ServiceJson execution,{required bool live,required bool fullyFunded}){
  if(!live||!fullyFunded||execution['version'] is! int||(execution['version'] as int)<=0)return [];
  final shipmentId=serviceId(execution['shipmentId']);
  final steps=(execution['steps'] as List).map((s)=>Map<String,dynamic>.from(s as Map)).toList()
    ..sort((a,b)=>(a['sequence_no'] as int).compareTo(b['sequence_no'] as int));
  bool finished(ServiceJson s)=>s['status']=='verified'||(s['status']=='done'&&s['verification_required']==false);
  final result=<BrokerActivity>[];
  for(final s in steps){
    if(s['shipment_id']!=shipmentId)throw StateError('Shipment mismatch');
    if(s['owner_kind']!='manager'||(s['owner_user_id']!=null&&s['owner_user_id']!=actorId))continue;
    final start=s['status']=='pending'&&steps.where((p)=>(p['sequence_no'] as int)<(s['sequence_no'] as int)).every(finished);
    if(start||s['status']=='in_progress')result.add(BrokerActivity(kind:start?ActivityKind.startStep:ActivityKind.completeStep,
      listingId:listingId,shipmentId:shipmentId,stepId:serviceId(s['id']),label:s['name'] as String));
  }
  return result;
}
final class ListingReport {
  ListingReport({required this.id,required this.reference,required this.status,required this.plannedCost,
    required this.plannedRevenue,required this.receipts,required this.paidCosts,required this.shipmentCount}){
    serviceId(id);
    if(shipmentCount<0||[plannedCost,plannedRevenue,receipts,paidCosts].any((v)=>v<BigInt.zero))throw const FormatException('Invalid report');
  }
  final String id,reference,status;
  final BigInt plannedCost,plannedRevenue,receipts,paidCosts;
  final int shipmentCount;
  BigInt get plannedGross=>plannedRevenue-plannedCost;
  BigInt get observedGross=>receipts-paidCosts;
}
