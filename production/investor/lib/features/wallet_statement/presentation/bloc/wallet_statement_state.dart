import 'package:shehnat_investor/features/wallet_statement/domain/statement_totals.dart';
import 'package:shehnat_investor/features/wallet_statement/domain/statement_period.dart';
import 'package:shehnat_investor/models/records.dart';

final class WalletStatementState {
  WalletStatementState({
    this.period,
    this.totals,
    this.kind,
    this.direction,
    List<WalletTransaction> items = const [],
    this.nextCursor,
    this.loading = false,
    this.loadingMore = false,
    this.error,
    this.pageError,
  }) : items = List.unmodifiable(items);
  final StatementPeriod? period;
  final StatementTotals? totals;
  final String? kind, direction, nextCursor;
  final List<WalletTransaction> items;
  final bool loading, loadingMore;
  final Object? error, pageError;
  bool get filtered => period != null || kind != null || direction != null;

  bool get _reconciledPeriod =>
      period != null &&
      kind == null &&
      direction == null &&
      totals != null &&
      totals!.matches(period) &&
      !loading &&
      error == null;

  bool get statementExportReady => _reconciledPeriod && nextCursor == null;

  bool get statementExportBlocked => _reconciledPeriod && nextCursor != null;
}

