import '../../domain/sales.dart';
final class SalesState{
 const SalesState({this.approvedRevision,this.snapshot,this.proceeds,this.receipts=const [],this.shortfalls=const [],this.utilizations=const [],this.sources=const [],this.sourceMore=false,this.receiptMore=false,this.shortfallMore=false,this.proceedsMore=false,this.shipmentPending,this.listingPending,this.submissions=const [],this.storageReady=false,this.canWrite=false,this.busy=false,this.uncertain=false});
 final String? approvedRevision;
 final SaleSnapshot? snapshot;final ProceedsSummary? proceeds;
 final List<SalesJson> receipts,shortfalls,utilizations,sources;
 final SalesIntent? shipmentPending,listingPending;final List<SalesSubmission> submissions;
 final bool receiptMore,shortfallMore,proceedsMore,sourceMore,storageReady,canWrite,busy,uncertain;
}
