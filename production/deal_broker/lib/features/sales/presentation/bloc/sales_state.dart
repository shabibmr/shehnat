import '../../domain/sales.dart';
final class SalesState{
 const SalesState({this.approvedRevision,this.snapshot,this.proceeds,this.receipts=const [],this.shortfalls=const [],this.utilizations=const [],this.receiptMore=false,this.shortfallMore=false,this.proceedsMore=false,this.shipmentPending,this.listingPending,this.submissions=const [],this.storageReady=false,this.canWrite=false,this.busy=false,this.uncertain=false});
 final String? approvedRevision;
 final SaleSnapshot? snapshot;final ProceedsSummary? proceeds;
 final List<SalesJson> receipts,shortfalls,utilizations;
 final SalesIntent? shipmentPending,listingPending;final List<SalesSubmission> submissions;
 final bool receiptMore,shortfallMore,proceedsMore,storageReady,canWrite,busy,uncertain;
}
