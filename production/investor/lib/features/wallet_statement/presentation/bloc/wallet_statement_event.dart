import 'package:shehnat_investor/features/wallet_statement/domain/statement_period.dart';
sealed class WalletStatementEvent {
  const WalletStatementEvent();
}

final class WalletStatementRefreshRequested extends WalletStatementEvent {
  const WalletStatementRefreshRequested({this.silent = false});
  final bool silent;
}

final class WalletStatementMoreRequested extends WalletStatementEvent {
  const WalletStatementMoreRequested();
}

final class WalletStatementFilterChanged extends WalletStatementEvent {
  const WalletStatementFilterChanged({this.kind, this.direction, this.period});
  final StatementPeriod? period;
  final String? kind, direction;
}
