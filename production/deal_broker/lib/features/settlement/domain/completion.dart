typedef SettlementJson=Map<String,dynamic>;

String settlementId(Object? v){
  if(v is! String||!RegExp(r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$').hasMatch(v))throw const FormatException('Invalid identifier');
  return v;
}
BigInt settlementCents(Object? v,{bool signed=false}){
  if(v is! String||!(signed?RegExp(r'^-?(0|[1-9][0-9]{0,19})$'):RegExp(r'^(0|[1-9][0-9]{0,19})$')).hasMatch(v))throw const FormatException('Invalid minor units');
  return BigInt.parse(v);
}
String settlementMoney(BigInt v){
  final n=v.abs(),h=BigInt.from(100);
  return '${v.isNegative?'-':''}${n~/h}.${(n%h).toString().padLeft(2,'0')}';
}
final class CompletionShipment {
  CompletionShipment({required this.id,required this.name,required this.stage,
    required this.collectionStatus,required this.allStepsFinished,this.collectionServerClosed,this.openSteps=0,this.pendingExpenses=0,this.pendingReceipts=0,this.incompleteHistory=false,this.collectionHistoryRestricted=false,this.expectedSales,this.plannedCosts,this.effectiveCosts,this.paidCosts,this.confirmedSales,this.outstanding}){
    settlementId(id);
    if(stage!=null&&(stage!<0||stage!>6))throw const FormatException('Invalid stage');
  }
  final String id,name,collectionStatus;
  final int? stage;
  final int openSteps,pendingExpenses,pendingReceipts;
  final bool allStepsFinished,incompleteHistory,collectionHistoryRestricted;
  final bool? collectionServerClosed;
  final BigInt? expectedSales,plannedCosts,effectiveCosts,paidCosts,confirmedSales,outstanding;
  bool get collectionClosed=>collectionServerClosed==true;
  BigInt? get observedCash=>confirmedSales==null||paidCosts==null?null:confirmedSales!-paidCosts!;
}
/// Diagnostic cash comparison only. This never calculates an allocation,
/// declares settlement eligibility, or represents an approved profit share.
final class CompletionSummary {
  CompletionSummary({required this.listingId,required this.reference,required this.status,
    required this.version,required this.approvedRevisionId,required this.expectedSales,
    required this.plannedCost,required this.confirmedSales,required this.paidCosts,
    required this.netCapital,required this.reservedProceeds,required this.reconciliation,
    required List<CompletionShipment> shipments,required this.observedAt,this.effectivePlannedCost,this.initialCapital,this.overrunCapital,this.originalTarget,this.expectedEscrow,this.actualEscrow,this.pendingProceeds=0,this.pendingOverruns=0,this.incompleteHistory=false}):
    shipments=List.unmodifiable(shipments){
    settlementId(listingId);settlementId(approvedRevisionId);
    if(version<1||[expectedSales,plannedCost,confirmedSales,paidCosts,netCapital,reservedProceeds].any((n)=>n<BigInt.zero))throw const FormatException('Invalid summary');
  }
  final String listingId,reference,status,approvedRevisionId,reconciliation;
  final int version;
  final BigInt expectedSales,plannedCost,confirmedSales,paidCosts,netCapital,reservedProceeds;
  final List<CompletionShipment> shipments;
  final DateTime observedAt;
  final BigInt? effectivePlannedCost,initialCapital,overrunCapital,originalTarget,expectedEscrow,actualEscrow;
  final int pendingProceeds,pendingOverruns;
  final bool incompleteHistory;
  BigInt? get amendedBudgetVariance=>effectivePlannedCost==null?null:effectivePlannedCost!-plannedCost;
  BigInt? get paidVsEffectiveBudget=>effectivePlannedCost==null?null:paidCosts-effectivePlannedCost!;
  BigInt get plannedGross=>expectedSales-plannedCost;
  BigInt get observedGross=>confirmedSales-paidCosts;
  BigInt get grossVariance=>observedGross-plannedGross;
  BigInt get revenueVariance=>confirmedSales-expectedSales;
  BigInt get paidCostVariance=>paidCosts-plannedCost;
  List<String> get diagnostics=>[
    if(status!='live'&&status!='completed')'Listing is not live or completed.',
    if(shipments.isEmpty)'No approved shipments.',
    if(shipments.any((s)=>!s.allStepsFinished))'Shipment steps remain incomplete.',
    if(shipments.any((s)=>!s.collectionClosed))'Collections remain open or unconfirmed.',
    if(reconciliation!='matched')'Escrow reconciliation is not confirmed.',
    if(reservedProceeds>BigInt.zero)'Approved proceeds reservations remain.',
    if(shipments.any((s)=>s.pendingExpenses>0))'Visible unpaid expense proposals or approvals remain.',
    if(shipments.any((s)=>s.pendingReceipts>0))'Visible unconfirmed receipt observations remain.',
    if(pendingProceeds>0||pendingOverruns>0)'Visible unresolved proceeds or overrun requests remain.',
    if(incompleteHistory||shipments.any((s)=>s.incompleteHistory))'Some history is truncated; absence of visible obligations does not prove closure.',
    if(shipments.any((s)=>s.collectionHistoryRestricted))'Receipt and shortfall histories are actor-filtered; visible records do not prove all obligations are closed.',
    'Authoritative settlement eligibility, financial rules and approvals require server verification.',
  ];
}

BigInt? optionalSettlementCents(Object? v,{bool signed=false})=>v==null?null:settlementCents(v,signed:signed);
List<SettlementJson> settlementRows(SettlementJson j)=>(j['items'] as List).map((r)=>Map<String,dynamic>.from(r as Map)).toList(growable:false);
int unresolvedRows(SettlementJson j,Set<String> terminal)=>settlementRows(j).where((r)=>!terminal.contains(r['status'])).length;
bool sameFields(Map a,Map b,List<String> keys)=>keys.every((k)=>a[k]==b[k]);
final class ListingHistorySnapshot{
 ListingHistorySnapshot(List<SettlementJson> items,{required this.truncated}):items=List.unmodifiable(items);
 final List<SettlementJson> items;final bool truncated;
}

/// Original approved goods and step budget; live-added steps are not original
/// funding target components (migration 065 listing_plan_totals).
BigInt originalShipmentBudget(Map shipment){
  final steps=(shipment['steps'] as List).cast<Map>();
  final ids=<String>{};
  var total=settlementCents(shipment['expected_goods_cost_cents']);
  for(final step in steps){
    if(!ids.add(settlementId(step['id']))){throw StateError('Duplicate shipment step');}
    if(step['amendment_origin_id']!=null){
      settlementId(step['amendment_origin_id']);
      continue;
    }
    total+=settlementCents(step['planned_cost_cents']);
  }
  return total;
}

/// Skip status is server-guarded by an applied amendment in migration 065.
/// A missing skip reason is not accepted as a completed step.
bool completionStepFinished(Map row)=>row['status']=='verified'||(row['status']=='done'&&row['verification_required']==false)||(row['status']=='skipped'&&row['skip_reason'] is String&&(row['skip_reason'] as String).trim().isNotEmpty);

/// Verify the server's collection projection instead of inferring closure
/// from invoice labels or the filtered receipt history.
/// Migration 065 closes a write-off with received cents 0 and no invoice fields.
bool verifiedCollectionClosed(SettlementJson sale){
  final c=sale['collection'] as Map;
  final closed=c['collectionClosed'] as bool;
  if(c['collectionStatus']=='written_off'){
    if(!closed||settlementCents(c['receivedCents'])!=BigInt.zero){throw StateError('Invalid write-off collection');}
    for(final field in ['expectedSaleCents','invoiceAmountCents','approvedShortfallCents','outstandingCents']){
      if(c[field]!=null){throw StateError('Invalid write-off collection');}
    }
    return true;
  }
  final invoice=sale['sale'];
  if(invoice is! Map||invoice['status']!='confirmed'){
    if(closed){throw StateError('Unconfirmed invoice cannot close collection');}
    return false;
  }
  for(final field in ['expectedSaleCents','invoiceAmountCents','receivedCents','approvedShortfallCents','outstandingCents']){
    if(settlementCents(c[field])!=settlementCents(invoice[field])){throw StateError('Collection summary changed');}
  }
  if(c['collectionStatus']!=invoice['collectionStatus']){throw StateError('Collection status changed');}
  if(closed&&settlementCents(c['invoiceAmountCents'])!=settlementCents(c['receivedCents'])+settlementCents(c['approvedShortfallCents'])){throw StateError('Collection closure inconsistent');}
  return closed;
}

/// Compare the two server escrow projections. Capital plus receipts minus
/// expenses omits refunds, so the client must not recompute that identity.
void requireServerEscrowMatch({required Object? overrunExpected,required Object? proceedsExpected,required Object? overrunActual,required Object? proceedsActual,required String reconciliation}){
  final expected=settlementCents(overrunExpected,signed:true),other=settlementCents(proceedsExpected,signed:true);
  final actual=optionalSettlementCents(overrunActual,signed:true),proceeds=optionalSettlementCents(proceedsActual,signed:true);
  if(expected!=other||actual!=proceeds||(reconciliation=='matched'&&actual!=expected)){throw StateError('Escrow summary inconsistent');}
}

BigInt verifiedPaidExpenses(SettlementJson data){
  final total=settlementCents(data['paidCents']),rows=settlementRows(data),more=data['hasMore'] as bool;
  final ids=<String>{},journals=<String>{};
  var observed=BigInt.zero;
  if(rows.length>100||(more&&rows.length!=100)){throw StateError('Invalid expense page');}
  for(final row in rows){
    if(!ids.add(settlementId(row['id']))){throw StateError('Duplicate expense');}
    final paid=row['paid_cents'],journal=row['ledger_transaction_id'];
    if((paid==null)!=(journal==null)){throw StateError('Incomplete expense payment');}
    if(paid!=null){
      final amount=settlementCents(paid);
      if(row['status']!='closed'||amount!=settlementCents(row['actual_amount_cents'])||!journals.add(settlementId(journal))){throw StateError('Invalid expense payment');}
      observed+=amount;
    }
  }
  if(observed>total||(!more&&observed!=total)){throw StateError('Expense paid total inconsistent');}
  return total;
}

/// Compare the two server projections of the same effective plan revision.
/// Original goods remain unchanged by step amendments. Effective step cents
/// are JSON integers in executionRead and decimal strings in amendmentRead.
BigInt verifiedEffectiveBudget(Map shipment,SettlementJson execution,SettlementJson amendment){
  final id=settlementId(shipment['id']);
  final revision=execution['planRevision'];
  if(execution['shipmentId']!=id||amendment['shipmentId']!=id||revision is! int||revision<0||revision!=amendment['planRevision']){
    throw StateError('Effective plan revision mismatch');
  }
  final raw=(shipment['steps'] as List).cast<Map>();
  final recorded=<String,Map>{for(final row in raw)settlementId(row['id']):row};
  final rows=(execution['steps'] as List).cast<Map>();
  final snapshot=((amendment['effectivePlan'] as Map)['steps'] as List).cast<Map>();
  final projected=<String,Map>{for(final row in snapshot)settlementId(row['id']):row};
  if(recorded.length!=raw.length||projected.length!=snapshot.length||rows.length!=projected.length||rows.length!=recorded.length){
    throw StateError('Effective step identity mismatch');
  }
  var total=settlementCents(shipment['expected_goods_cost_cents']);
  final seen=<String>{};
  for(final row in rows){
    final step=settlementId(row['id']),original=recorded[step],projection=projected[step],cents=row['effective_cost_cents'];
    if(!seen.add(step)||row['shipment_id']!=id||original==null||projection==null||
      original['amendment_origin_id']!=row['amendment_origin_id']||cents is! int||cents<0||cents>1000000000||
      BigInt.from(cents)!=settlementCents(projection['costCents'])||(row['status']=='skipped'&&cents!=0)){
      throw StateError('Effective step cost mismatch');
    }
    total+=BigInt.from(cents);
  }
  return total;
}
