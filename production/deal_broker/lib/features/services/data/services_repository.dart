import 'dart:convert';
import '../../../core/data/api_client.dart';
import '../domain/services.dart';
final class BrokerServicesRepository{
 const BrokerServicesRepository(this.api,{required this.actorId});
 final BrokerApiClient api;final String actorId;
 bool get isCurrent=>api.session.isCurrent;
 Future<String> requireActor()async{
   final a=await api.get('/api/v1/me');
   if(!isCurrent||a['id']!=serviceId(actorId)||a['accountType']!='customer')throw StateError('Actor changed');
   return serviceId(a['partyId']);
 }
 Future<String> requireManager()async{
   final party=await requireActor(),p=await api.get('/api/v1/me/party'),m=await api.get('/api/v1/me/manager-profile');
   if(!isCurrent||p['id']!=party||p['status']!='active'||p['kyc_status']!='approved'||m['role']!='active'||m['profile'] is! Map)throw StateError('Manager access required');
   return party;
 }
 Future<DocumentIndex> documents()async{
   await requireActor();final r=await api.get('/api/v1/me/documents');
   if(!isCurrent)throw StateError('Session changed');
   return DocumentIndex((r['items'] as List).map((v)=>OwnedDocument.fromJson(Map<String,dynamic>.from(v as Map))).toList());
 }
 Future<List<ServiceJson>> listings()async{
   await requireManager();final r=await api.get('/api/v1/me/listings');
   final rows=(r['items'] as List).map((v)=>Map<String,dynamic>.unmodifiable(v as Map)).toList();
   if(rows.map((r)=>serviceId(r['id'])).toSet().length!=rows.length)throw StateError('Duplicate listing');
   return rows;
 }
 Future<ActivitySnapshot> allActivities()async{
   final rows=await listings(),items=<BrokerActivity>[];var failures=0;
   for(final row in rows.where((r)=>const {'returned','approved','live'}.contains(r['status']))){
     if(!isCurrent)throw StateError('Session changed');
     try{items.addAll(await activities(serviceId(row['id'])));}catch(_){if(!isCurrent)rethrow;failures++;}
   }
   return ActivitySnapshot(items,listingsMayBeTruncated:rows.length>=100,failedListings:failures);
 }
 Future<List<BrokerActivity>> activities(String listingId)async{
   final party=await requireManager();serviceId(listingId);
   final path='/api/v1/me/listings/$listingId',detail=await api.get(path),row=detail['listing'] as Map;
   final lifecycle=await api.get('$path/lifecycle');
   if(row['id']!=listingId||row['manager_party_id']!=party||lifecycle['id']!=listingId||row['version']!=lifecycle['version']||row['status']!=lifecycle['status'])throw StateError('Listing changed');
   final status=row['status'],result=<BrokerActivity>[];
   final now=DateTime.now().toUtc();
   if(status=='returned'){
     final offers=await api.get('$path/terms-offers');
     final actionable=(offers['items'] as List).whereType<Map>().where((o)=>o['listing_version']==row['version']&&o['listing_status']=='returned'&&o['revision']==row['current_revision']&&o['decision']==null&&serviceDate(o['expires_at']).isAfter(now)).toList();
     if(actionable.isEmpty){result.add(BrokerActivity(kind:ActivityKind.correctListing,listingId:listingId,label:'Review returned listing'));}
     else{
       actionable.sort((a,b)=>serviceDate(a['expires_at']).compareTo(serviceDate(b['expires_at'])));
       result.add(BrokerActivity(kind:ActivityKind.reviewOffer,listingId:listingId,label:'Review revised terms',due:serviceDate(actionable.first['expires_at'])));
     }
   }
   if(status=='approved'){
     final funding=await api.get('/api/v1/listings/$listingId/funding');
     if(funding['id']!=listingId||funding['status']!=status)throw StateError('Listing changed');
     if(funding['deposit_waived']==false&&serviceCents(funding['manager_deposit_cents'])>BigInt.zero&&lifecycle['depositDeadline']!=null){
       result.add(BrokerActivity(kind:ActivityKind.depositDeadline,listingId:listingId,label:'Check capital deposit status (not a payment instruction)',due:serviceDate(lifecycle['depositDeadline'])));
     }
   }
   if(status=='live'){
     final plan=detail['plan'];
     if(plan is! Map||plan['id']!=row['approved_version_id'])throw StateError('Approved plan unavailable');
     final funding=await api.get('/api/v1/listings/$listingId/funding'),capital=await api.get('/api/v1/listings/$listingId/overrun-requests');
     if(funding['id']!=listingId||funding['status']!=status||capital['listingId']!=listingId)throw StateError('Listing changed');
     final target=serviceCents(funding['target_cents']),initial=serviceCents(capital['initialCapitalCents']);
     final fullyFunded=target>BigInt.zero&&initial==target&&capital['originalTargetCents']==funding['target_cents'];
     for(final sh in (detail['shipments'] as List).whereType<Map>()){
       final id=serviceId(sh['id']),execution=await api.get('/api/v1/shipments/$id/execution');
       if(execution['shipmentId']!=id)throw StateError('Shipment mismatch');
       result.addAll(stepActivities(listingId,actorId,execution,live:true,fullyFunded:fullyFunded));
     }
   }
   final current=(await api.get(path))['listing'] as Map;
   if(!isCurrent||current['id']!=listingId||current['version']!=row['version']||current['status']!=status||current['approved_version_id']!=row['approved_version_id'])throw StateError('Listing changed');
   return List.unmodifiable(result);
 }
 Future<ExposureView> exposure()async{
   await requireManager();final response=await api.get('/api/v1/me/manager-profile'),profile=response['profile'] as Map;
   if(!isCurrent||response['role']!='active')throw StateError('Role changed');
   final raw=profile['exposure_limit'];
   return ExposureView(approvedLimit:raw==null?null:exposureCents(raw),profileVersion:profile['version'] as int?);
 }
 Future<ListingReport> report(String listingId)async{
   final party=await requireManager(),path='/api/v1/me/listings/${serviceId(listingId)}';
   final d=await api.get(path),row=d['listing'] as Map,plan=d['plan'];
   if(row['id']!=listingId||row['manager_party_id']!=party||plan is! Map||plan['id']!=row['approved_version_id'])throw StateError('Approved owned revision required');
   final shipments=(d['shipments'] as List).whereType<Map>().toList(),rows=<ShipmentReport>[],reads=<String,String>{};
   var receipts=BigInt.zero,paid=BigInt.zero,expected=BigInt.zero;
   Future<ServiceJson> observed(String path)async{final j=await api.get(path);reads[path]=jsonEncode(j);return j;}
   final ids=<String>{};
   for(final sh in shipments){
     final id=serviceId(sh['id']);if(!ids.add(id))throw StateError('Duplicate shipment');
     final sales=await observed('/api/v1/shipments/$id/sales'),expenses=await observed('/api/v1/shipments/$id/expenses');
     if(sales['shipmentId']!=id)throw StateError('Shipment mismatch');
     final sale=sales['sale'],received=sale is Map?serviceCents(sale['receivedCents']):BigInt.zero,cost=serviceCents(expenses['paidCents']),planned=serviceCents(sh['expected_sale_cents']);
     receipts+=received;paid+=cost;expected+=planned;
     rows.add(ShipmentReport(id:id,name:sh['name'] as String,plannedRevenue:planned,receipts:received,paidCosts:cost,collectionStatus:sale is Map?sale['collectionStatus'] as String:'awaiting_sale'));
   }
   for(final e in reads.entries){if(jsonEncode(await api.get(e.key))!=e.value)throw StateError('Financial data changed');}
   final fresh=(await api.get(path))['listing'] as Map;
   if(!isCurrent||fresh['id']!=listingId||fresh['version']!=row['version']||fresh['status']!=row['status']||fresh['approved_version_id']!=plan['id'])throw StateError('Listing changed');
   return ListingReport(id:listingId,reference:row['listing_number'] as String,status:row['status'] as String,plannedCost:serviceCents(plan['funding_target_cents']),plannedRevenue:expected,receipts:receipts,paidCosts:paid,shipmentCount:rows.length,shipments:List.unmodifiable(rows),observedAt:DateTime.now().toUtc(),revisionId:serviceId(plan['id']));
 }
}
