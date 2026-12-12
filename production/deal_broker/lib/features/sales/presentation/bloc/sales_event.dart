import '../../domain/sales.dart';
sealed class SalesEvent{const SalesEvent();}
final class SalesLoad extends SalesEvent{const SalesLoad();}
final class SalesMore extends SalesEvent{const SalesMore(this.kind);final String kind;}
final class SalesInvoice extends SalesEvent{const SalesInvoice(this.reviewed,this.draft);final SaleSnapshot reviewed;final InvoiceDraft draft;}
final class SalesReceipt extends SalesEvent{const SalesReceipt(this.reviewed,this.draft);final SaleSnapshot reviewed;final ReceiptDraft draft;}
final class SalesRetry extends SalesEvent{const SalesRetry(this.intent);final SalesIntent intent;}
final class SalesCorrect extends SalesEvent{const SalesCorrect(this.record,this.evidence);final ReceiptRecord record;final SalesEvidence evidence;}
final class SalesProceeds extends SalesEvent{const SalesProceeds(this.draft);final ProceedsDraft draft;}
