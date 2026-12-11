import '../../../core/data/api_client.dart';
import '../domain/services.dart';

final class BrokerServicesRepository {
  const BrokerServicesRepository(this.api,{required this.actorId});
  final BrokerApiClient api;
  final String actorId;
  Future<DocumentIndex> documents()async{
    final r=await api.get('/api/v1/me/documents');
    return DocumentIndex((r['items'] as List).map((v)=>OwnedDocument.fromJson(Map<String,dynamic>.from(v as Map))).toList());
  }
  Future<List<ServiceJson>> listings()async{
    final r=await api.get('/api/v1/me/listings');
    return (r['items'] as List).map((v)=>Map<String,dynamic>.unmodifiable(v as Map)).toList();
  }
  Future<List<BrokerActivity>> activities(String listingId)async{
    serviceId(actorId);serviceId(listingId);
    final path='/api/v1/me/listings/$listingId';
    final detail=await api.get(path),row=detail['listing'] as Map;
    final lifecycle=await api.get('$path/lifecycle');
    if(row['id']!=listingId||lifecycle['id']!=listingId||row['version']!=lifecycle['version']||row['status']!=lifecycle['status'])throw StateError('Listing changed');
    final status=row['status'],result=<BrokerActivity>[];
    if(status=='returned'){
      final offers=await api.get('$path/terms-offers');
      final now=DateTime.now().toUtc();
      final actionable=(offers['items'] as List).whereType<Map>().where((o)=>
        o['listing_version']==row['version']&&o['listing_status']=='returned'&&
        o['revision']==row['current_revision']&&o['decision']==null&&DateTime.parse(o['expires_at'] as String).isAfter(now)).toList();
      result.add(BrokerActivity(kind:actionable.isEmpty?ActivityKind.correctListing:ActivityKind.reviewOffer,
        listingId:listingId,label:actionable.isEmpty?'Review returned listing':'Review revised terms'));
    }
    if(status=='approved'){
      final funding=await api.get('/api/v1/listings/$listingId/funding');
      if(funding['id']!=listingId||funding['status']!=status)throw StateError('Listing changed');
      if(funding['deposit_waived']==false&&serviceCents(funding['manager_deposit_cents'])>BigInt.zero&&lifecycle['depositDeadline']!=null){
        result.add(BrokerActivity(kind:ActivityKind.depositDeadline,listingId:listingId,label:'Review capital deposit',
          due:DateTime.parse(lifecycle['depositDeadline'] as String).toUtc()));
      }
    }
    if(status=='live'){
      final plan=detail['plan'];
      if(plan is! Map||plan['id']!=row['approved_version_id'])throw StateError('Approved plan unavailable');
      final funding=await api.get('/api/v1/listings/$listingId/funding');
      if(funding['id']!=listingId||funding['status']!=status)throw StateError('Listing changed');
      final fullyFunded=serviceCents(funding['target_cents'])>BigInt.zero&&funding['target_cents']==funding['raised_cents']&&funding['remaining_cents']=='0';
      for(final sh in (detail['shipments'] as List).whereType<Map>()){
        final id=serviceId(sh['id']);
        final execution=await api.get('/api/v1/shipments/$id/execution');
        if(execution['shipmentId']!=id)throw StateError('Shipment mismatch');
        result.addAll(stepActivities(listingId,actorId,execution,live:true,fullyFunded:fullyFunded));
      }
    }
    final current=(await api.get(path))['listing'] as Map;
    if(current['id']!=listingId||current['version']!=row['version']||current['status']!=status)throw StateError('Listing changed');
    return List.unmodifiable(result);
  }
  Future<ListingReport> report(String listingId)async{
    final path='/api/v1/me/listings/${serviceId(listingId)}';
    final d=await api.get(path),row=d['listing'] as Map,plan=d['plan'];
    if(row['id']!=listingId||plan is! Map||plan['id']!=row['approved_version_id'])throw StateError('Approved revision unavailable');
    final shipments=(d['shipments'] as List).whereType<Map>().toList();
    var receipts=BigInt.zero,paid=BigInt.zero;
    for(final sh in shipments){
      final id=serviceId(sh['id']);
      final sales=await api.get('/api/v1/shipments/$id/sales');
      if(sales['shipmentId']!=id)throw StateError('Shipment mismatch');
      final sale=sales['sale'];
      if(sale is Map)receipts+=serviceCents(sale['receivedCents']);
      final expenses=await api.get('/api/v1/shipments/$id/expenses');
      paid+=serviceCents(expenses['paidCents']);
    }
    final fresh=(await api.get(path))['listing'] as Map;
    if(fresh['id']!=listingId||fresh['version']!=row['version']||fresh['approved_version_id']!=plan['id'])throw StateError('Listing changed');
    return ListingReport(id:listingId,reference:row['listing_number'] as String,status:row['status'] as String,
      plannedCost:serviceCents(plan['funding_target_cents']),plannedRevenue:serviceCents(plan['expected_sale_cents']),
      receipts:receipts,paidCosts:paid,shipmentCount:shipments.length);
  }
}
