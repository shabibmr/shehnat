import 'dart:convert';
import '../../../core/data/api_client.dart';
import '../domain/completion.dart';
final class SettlementRepository{
 const SettlementRepository(this.api,{this.actorId});
 final BrokerApiClient api;final String? actorId;
 bool get isCurrent=>api.session.isCurrent;
 Future<String> requireActor()async{
   final a=await api.get('/api/v1/me'),id=settlementId(a['id']);
   if(!isCurrent||actorId==null||id!=actorId||a['accountType']!='customer')throw StateError('Actor mismatch');
   final p=await api.get('/api/v1/me/party'),m=await api.get('/api/v1/me/manager-profile');
   if(!isCurrent||a['partyId']!=p['id']||p['status']!='active'||p['kyc_status']!='approved'||m['role']!='active'||m['profile'] is! Map)throw StateError('Manager access required');
   return settlementId(p['id']);
 }
 Future<ListingHistorySnapshot> history()async{
   final party=await requireActor(),data=await api.get('/api/v1/me/listings'),rows=settlementRows(data);
   if(await requireActor()!=party){throw StateError('Manager scope changed');}
   return ListingHistorySnapshot(rows.where((l)=>const {'live','completed','approved','cancelled'}.contains(l['status'])).map((l)=>Map<String,dynamic>.unmodifiable(l)).toList(),truncated:rows.length>=100);
 }
 Future<List<SettlementJson>> listingHistory()async=>(await history()).items;
 Future<CompletionSummary> load(String listingId)async{
   final party=await requireActor();settlementId(listingId);
   final path='/api/v1/me/listings/$listingId',fundPath='/api/v1/listings/$listingId/funding',
     proceedsPath='/api/v1/listings/$listingId/proceeds-utilizations',overrunPath='/api/v1/listings/$listingId/overrun-requests';
   final d=await api.get(path),l=d['listing'] as Map,plan=d['plan'];
   if(l['id']!=listingId||l['manager_party_id']!=party||plan is! Map||plan['id']!=l['approved_version_id'])throw StateError('Approved owned revision required');
   final revision=settlementId(l['approved_version_id']);
   final funding=await api.get(fundPath),proceeds=await api.get(proceedsPath),overrun=await api.get(overrunPath);
   if(funding['id']!=listingId||funding['status']!=l['status']||proceeds['listingId']!=listingId||overrun['listingId']!=listingId)throw StateError('Scope changed');
   final reads=<String,String>{};
   Future<SettlementJson> observed(String path)async{final j=await api.get(path);reads[path]=jsonEncode(j);return j;}
   final shipments=<CompletionShipment>[],ids=<String>{};
   var costs=BigInt.zero,sales=BigInt.zero,expected=BigInt.zero,originalBudget=BigInt.zero,effectiveBudget=BigInt.zero;
   for(final raw in (d['shipments'] as List).cast<Map>()){
     final id=settlementId(raw['id']);if(!ids.add(id))throw StateError('Duplicate shipment');
     final execution=await observed('/api/v1/shipments/$id/execution'),amendment=await observed('/api/v1/shipments/$id/amendments?offset=0'),sale=await observed('/api/v1/shipments/$id/sales'),expense=await observed('/api/v1/shipments/$id/expenses');
     if(execution['shipmentId']!=id||sale['shipmentId']!=id)throw StateError('Shipment changed');
     final steps=(execution['steps'] as List).whereType<Map>().toList();
     final planned=(raw['steps'] as List).whereType<Map>().map((s)=>settlementId(s['id'])).toSet();
     if(steps.length!=planned.length||steps.map((s)=>s['id']).toSet().length!=steps.length||steps.any((s)=>s['shipment_id']!=id||!planned.contains(s['id'])))throw StateError('Execution plan mismatch');
     final open=steps.where((s)=>!completionStepFinished(s)).length;
     final invoice=sale['sale'],collection=sale['collection'] as Map,closed=verifiedCollectionClosed(sale);
     final budget=originalShipmentBudget(raw),effective=verifiedEffectiveBudget(raw,execution,amendment),paid=verifiedPaidExpenses(expense),received=invoice is Map?settlementCents(invoice['receivedCents']):BigInt.zero,expectedSale=settlementCents(raw['expected_sale_cents']);
     if(invoice is Map&&settlementCents(invoice['expectedSaleCents'])!=expectedSale){throw StateError('Expected sale changed');}
     costs+=paid;sales+=received;expected+=expectedSale;originalBudget+=budget;effectiveBudget+=effective;
     var pendingReceipts=0;bool truncated=expense['hasMore']==true||amendment['hasMore']==true||amendment['incidentsHasMore']==true;
     if(invoice is Map){
       final sid=settlementId(invoice['id']),receipts=await observed('/api/v1/sales/$sid/receipts'),shortfalls=await observed('/api/v1/sales/$sid/shortfalls');
       pendingReceipts=unresolvedRows(receipts,{'confirmed','rejected'})+unresolvedRows(shortfalls,{'approved','rejected','reopened'});
       truncated=truncated||receipts['hasMore']==true||shortfalls['hasMore']==true;
     }
     shipments.add(CompletionShipment(id:id,name:raw['name'] as String,stage:execution['derivedStage'] as int?,
       collectionStatus:collection['collectionStatus'] as String,
       collectionServerClosed:closed,collectionHistoryRestricted:invoice is Map,
       allStepsFinished:steps.isNotEmpty&&open==0,openSteps:open,
       pendingExpenses:unresolvedRows(expense,{'closed','rejected'}),pendingReceipts:pendingReceipts,incompleteHistory:truncated,
       expectedSales:expectedSale,plannedCosts:budget,effectiveCosts:effective,confirmedSales:received,paidCosts:paid,outstanding:invoice is Map?settlementCents(invoice['outstandingCents']):null));
   }
   // Double-read reduces mixed snapshots; it is not a transactional snapshot.
   for(final entry in reads.entries){if(jsonEncode(await api.get(entry.key))!=entry.value)throw StateError('Shipment snapshot changed');}
   final latest=await api.get(path),current=latest['listing'] as Map;
   final f2=await api.get(fundPath),p2=await api.get(proceedsPath),o2=await api.get(overrunPath);
   if(!isCurrent||!sameFields(l,current,['id','manager_party_id','version','status','approved_version_id'])||jsonEncode(latest)!=jsonEncode(d)||
     jsonEncode(f2)!=jsonEncode(funding)||jsonEncode(p2)!=jsonEncode(proceeds)||jsonEncode(o2)!=jsonEncode(overrun)||
     sales!=settlementCents(proceeds['receivedCents'])){throw StateError('Financial snapshot changed');}
   final initial=settlementCents(overrun['initialCapitalCents']),extra=settlementCents(overrun['overrunCapitalCents'],signed:true),net=settlementCents(overrun['totalNetCapitalCents'],signed:true);
   if(net!=initial+extra||net!=settlementCents(funding['raised_cents'],signed:true))throw StateError('Capital reconciliation mismatch');
   final totals=d['totals'] as Map;
   if(originalBudget!=settlementCents(totals['calculated_target_cents'])||originalBudget!=settlementCents(plan['funding_target_cents'])||originalBudget!=settlementCents(overrun['originalTargetCents'])||expected!=settlementCents(totals['calculated_sale_cents'])){throw StateError('Approved original budget inconsistent');}
   final expectedCash=net+sales-costs,actual=optionalSettlementCents(overrun['actualEscrowCents'],signed:true);
   if(expectedCash!=settlementCents(overrun['expectedEscrowCents'],signed:true)||expectedCash!=settlementCents(proceeds['expectedEscrowCents'],signed:true)||actual!=optionalSettlementCents(proceeds['actualEscrowCents'],signed:true)||(overrun['reconciliationStatus']=='matched'&&actual!=expectedCash)){throw StateError('Escrow summary inconsistent');}
   if(await requireActor()!=party){throw StateError('Manager scope changed');}
   return CompletionSummary(listingId:listingId,reference:l['listing_number'] as String,status:l['status'] as String,version:l['version'] as int,approvedRevisionId:revision,
     expectedSales:expected,plannedCost:originalBudget,effectivePlannedCost:effectiveBudget,confirmedSales:sales,paidCosts:costs,netCapital:net,reservedProceeds:settlementCents(proceeds['reservedCents']),
     reconciliation:overrun['reconciliationStatus'] as String,shipments:shipments,observedAt:DateTime.now().toUtc(),
     initialCapital:initial,overrunCapital:extra,originalTarget:settlementCents(overrun['originalTargetCents']),
     expectedEscrow:optionalSettlementCents(overrun['expectedEscrowCents'],signed:true),actualEscrow:optionalSettlementCents(overrun['actualEscrowCents'],signed:true),
     pendingProceeds:unresolvedRows(proceeds,{'consumed','rejected','cancelled'}),pendingOverruns:unresolvedRows(overrun,{'executed','rejected','cancelled'}),
     incompleteHistory:proceeds['hasMore']==true||proceeds['receiptsHasMore']==true||overrun['hasMore']==true);
 }
}
