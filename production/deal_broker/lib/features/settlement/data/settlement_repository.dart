import '../../../core/data/api_client.dart';
import '../domain/completion.dart';

final class SettlementRepository {
  const SettlementRepository(this.api);
  final BrokerApiClient api;

  Future<List<SettlementJson>> listingHistory()async{
    final r=await api.get('/api/v1/me/listings');
    return (r['items'] as List).whereType<Map>()
      .where((l)=>const {'live','completed','approved','cancelled'}.contains(l['status']))
      .map((l)=>Map<String,dynamic>.unmodifiable(l)).toList(growable:false);
  }

  Future<CompletionSummary> load(String listingId)async{
    settlementId(listingId);
    final path='/api/v1/me/listings/$listingId';
    final d=await api.get(path),l=d['listing'] as Map,plan=d['plan'];
    if(l['id']!=listingId||plan is! Map||plan['id']!=l['approved_version_id'])throw StateError('Approved revision unavailable');
    final revision=settlementId(l['approved_version_id']);
    final funding=await api.get('/api/v1/listings/$listingId/funding');
    final proceeds=await api.get('/api/v1/listings/$listingId/proceeds-utilizations');
    if(funding['id']!=listingId||funding['status']!=l['status']||proceeds['listingId']!=listingId)throw StateError('Listing changed');
    final shipments=<CompletionShipment>[];
    var costs=BigInt.zero,sales=BigInt.zero;
    for(final raw in (d['shipments'] as List).whereType<Map>()){
      final id=settlementId(raw['id']);
      final execution=await api.get('/api/v1/shipments/$id/execution');
      final sale=await api.get('/api/v1/shipments/$id/sales');
      final expense=await api.get('/api/v1/shipments/$id/expenses');
      if(execution['shipmentId']!=id||sale['shipmentId']!=id)throw StateError('Shipment changed');
      final steps=(execution['steps'] as List).whereType<Map>().toList();
      final invoice=sale['sale'];
      costs+=settlementCents(expense['paidCents']);
      if(invoice is Map)sales+=settlementCents(invoice['receivedCents']);
      shipments.add(CompletionShipment(id:id,name:raw['name'] as String,stage:execution['derivedStage'] as int,
        collectionStatus:invoice is Map?invoice['collectionStatus'] as String:'awaiting_sale',
        allStepsFinished:steps.isNotEmpty&&steps.every((s)=>s['status']=='verified'||(s['status']=='done'&&s['verification_required']==false))));
    }
    final finalDetail=await api.get(path),current=finalDetail['listing'] as Map;
    final finalProceeds=await api.get('/api/v1/listings/$listingId/proceeds-utilizations');
    if(current['id']!=listingId||current['version']!=l['version']||current['approved_version_id']!=revision||
      finalProceeds['listingId']!=listingId||finalProceeds['receivedCents']!=proceeds['receivedCents']||
      finalProceeds['reservedCents']!=proceeds['reservedCents']||finalProceeds['actualEscrowCents']!=proceeds['actualEscrowCents']||
      finalProceeds['reconciliationStatus']!=proceeds['reconciliationStatus']||
      sales!=settlementCents(proceeds['receivedCents']))throw StateError('Financial snapshot changed; reload');
    return CompletionSummary(listingId:listingId,reference:l['listing_number'] as String,status:l['status'] as String,
      version:l['version'] as int,approvedRevisionId:revision,
      expectedSales:settlementCents(plan['expected_sale_cents']),plannedCost:settlementCents(plan['funding_target_cents']),
      confirmedSales:sales,paidCosts:costs,netCapital:settlementCents(funding['raised_cents']),
      reservedProceeds:settlementCents(proceeds['reservedCents']),reconciliation:proceeds['reconciliationStatus'] as String,
      shipments:shipments,observedAt:DateTime.now().toUtc());
  }
}
