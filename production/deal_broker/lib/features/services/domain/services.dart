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
    status=j['status'] as String,createdAt=serviceDate(j['created_at']);
  final String id,type,status;
  final DateTime createdAt;
}
final class DocumentIndex {
  DocumentIndex(List<OwnedDocument> documents):documents=List.unmodifiable(documents){if(documents.map((d)=>d.id).toSet().length!=documents.length)throw StateError('Duplicate document');}
  final List<OwnedDocument> documents;
  bool get mayBeTruncated=>documents.length>=100;
  List<OwnedDocument> filter(String type,{String status='',String query=''})=>documents.where((d)=>(type.isEmpty||d.type==type)&&(status.isEmpty||d.status==status)&&('${d.type} ${d.status} ${d.id}').toLowerCase().contains(query.trim().toLowerCase())).toList();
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
  serviceId(actorId);serviceId(listingId);
  final shipmentId=serviceId(execution['shipmentId']);
  final steps=(execution['steps'] as List).map((s)=>Map<String,dynamic>.from(s as Map)).toList()
    ..sort((a,b)=>(a['sequence_no'] as int).compareTo(b['sequence_no'] as int));
  if(steps.map((s)=>serviceId(s['id'])).toSet().length!=steps.length||steps.map((s)=>s['sequence_no']).toSet().length!=steps.length||steps.any((s)=>s['shipment_id']!=shipmentId||(s['sequence_no'] as int)<1))throw StateError('Invalid execution steps');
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
    required this.plannedRevenue,required this.receipts,required this.paidCosts,required this.shipmentCount,this.observedAt,this.revisionId,this.shipments=const []}){
    serviceId(id);
    if(shipmentCount<0||[plannedCost,plannedRevenue,receipts,paidCosts].any((v)=>v<BigInt.zero))throw const FormatException('Invalid report');
  }
  final String id,reference,status;
  final BigInt plannedCost,plannedRevenue,receipts,paidCosts;
  final int shipmentCount;
  final DateTime? observedAt;final String? revisionId;final List<ShipmentReport> shipments;
  BigInt get plannedGross=>plannedRevenue-plannedCost;
  BigInt get observedGross=>receipts-paidCosts;
  BigInt get revenueVariance=>receipts-plannedRevenue;
  BigInt get cashCostVariance=>paidCosts-plannedCost;
  BigInt get grossVariance=>observedGross-plannedGross;
}

DateTime serviceDate(Object? v){
 if(v is! String||!RegExp(r'(Z|[+-][0-9]{2}:[0-9]{2})$').hasMatch(v))throw const FormatException('Timestamp needs offset');
 return DateTime.parse(v).toUtc();
}
final class ActivitySnapshot{
 ActivitySnapshot(List<BrokerActivity> items,{required this.listingsMayBeTruncated,required this.failedListings}):items=List.unmodifiable(items);
 final List<BrokerActivity> items;final bool listingsMayBeTruncated;final int failedListings;
}
List<BrokerActivity> sortedActivities(List<BrokerActivity> values,{required DateTime now,String filter='all'}){
 final items=values.where((a)=>filter=='all'||filter=='overdue'&&a.due!=null&&a.due!.isBefore(now)||filter=='upcoming'&&a.due!=null&&!a.due!.isBefore(now)||filter=='undated'&&a.due==null).toList();
 items.sort((a,b){
   if(a.due==null&&b.due!=null)return 1;if(b.due==null&&a.due!=null)return -1;
   final byDate=a.due==null?0:a.due!.compareTo(b.due!);
   return byDate!=0?byDate:a.listingId.compareTo(b.listingId);
 });return items;
}
final class ShipmentReport{
 ShipmentReport({required this.id,required this.name,required this.plannedRevenue,required this.receipts,required this.paidCosts,required this.collectionStatus}){
   serviceId(id);if([plannedRevenue,receipts,paidCosts].any((v)=>v<BigInt.zero))throw const FormatException('Invalid shipment report');
 }
 final String id,name,collectionStatus;final BigInt plannedRevenue,receipts,paidCosts;
 BigInt get revenueVariance=>receipts-plannedRevenue;
 BigInt get observedGross=>receipts-paidCosts;
}
final class ExposureView{
 ExposureView({required this.approvedLimit,this.profileVersion}){if(approvedLimit!=null&&approvedLimit!<BigInt.zero)throw const FormatException('Invalid exposure');}
 final BigInt? approvedLimit;final int? profileVersion;
}
BigInt exposureCents(Object v){
 // Migration 044 stores integer USD cents. Never convert through double.
 if(v is String)return serviceCents(v);
 if(v is int&&v>=0&&v<=9007199254740991)return BigInt.from(v);
 throw const FormatException('Exposure must be exact cents');
}
