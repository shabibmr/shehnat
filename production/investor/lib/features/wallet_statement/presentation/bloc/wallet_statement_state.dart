import 'package:shehnat_investor/models/records.dart';

final class WalletStatementState {
  WalletStatementState({
    this.kind,
    this.direction,
    List<WalletTransaction> items = const [],
    this.nextCursor,
    this.loading = false,
    this.loadingMore = false,
    this.error,
    this.pageError,
  }) : items = List.unmodifiable(items);
  final String? kind, direction, nextCursor;
  final List<WalletTransaction> items;
  final bool loading, loadingMore;
  final Object? error, pageError;
  bool get filtered => kind != null || direction != null;
}
