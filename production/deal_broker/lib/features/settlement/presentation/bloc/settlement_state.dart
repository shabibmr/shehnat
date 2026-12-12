import '../../domain/completion.dart';
final class SettlementState{
 const SettlementState({this.summary,this.history,this.loading=false,this.unavailable=false});
 final CompletionSummary? summary;final ListingHistorySnapshot? history;final bool loading,unavailable;
}
