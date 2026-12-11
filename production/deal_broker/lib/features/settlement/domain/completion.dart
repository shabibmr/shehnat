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
    required this.collectionStatus,required this.allStepsFinished}){
    settlementId(id);
    if(stage<0||stage>6)throw const FormatException('Invalid stage');
  }
  final String id,name,collectionStatus;
  final int stage;
  final bool allStepsFinished;
  bool get collectionClosed=>const {'fully_paid','closed_with_shortfall'}.contains(collectionStatus);
}
/// Diagnostic cash comparison only. This never calculates an allocation,
/// declares settlement eligibility, or represents an approved profit share.
final class CompletionSummary {
  CompletionSummary({required this.listingId,required this.reference,required this.status,
    required this.version,required this.approvedRevisionId,required this.expectedSales,
    required this.plannedCost,required this.confirmedSales,required this.paidCosts,
    required this.netCapital,required this.reservedProceeds,required this.reconciliation,
    required List<CompletionShipment> shipments,required this.observedAt}):
    shipments=List.unmodifiable(shipments){
    settlementId(listingId);settlementId(approvedRevisionId);
    if(version<1||[expectedSales,plannedCost,confirmedSales,paidCosts,netCapital,reservedProceeds].any((n)=>n<BigInt.zero))throw const FormatException('Invalid summary');
  }
  final String listingId,reference,status,approvedRevisionId,reconciliation;
  final int version;
  final BigInt expectedSales,plannedCost,confirmedSales,paidCosts,netCapital,reservedProceeds;
  final List<CompletionShipment> shipments;
  final DateTime observedAt;
  BigInt get plannedGross=>expectedSales-plannedCost;
  BigInt get observedGross=>confirmedSales-paidCosts;
  BigInt get grossVariance=>observedGross-plannedGross;
  List<String> get diagnostics=>[
    if(status!='live'&&status!='completed')'Listing is not live or completed.',
    if(shipments.isEmpty)'No approved shipments.',
    if(shipments.any((s)=>!s.allStepsFinished))'Shipment steps remain incomplete.',
    if(shipments.any((s)=>!s.collectionClosed))'Collections remain open or unconfirmed.',
    if(reconciliation!='matched')'Escrow reconciliation is not confirmed.',
    if(reservedProceeds>BigInt.zero)'Approved proceeds reservations remain.',
    'Authoritative settlement eligibility, financial rules and approvals require server verification.',
  ];
}
