sealed class WalletStatementEvent {
  const WalletStatementEvent();
}

final class WalletStatementRefreshRequested extends WalletStatementEvent {
  const WalletStatementRefreshRequested();
}

final class WalletStatementMoreRequested extends WalletStatementEvent {
  const WalletStatementMoreRequested();
}

final class WalletStatementFilterChanged extends WalletStatementEvent {
  const WalletStatementFilterChanged({this.kind, this.direction});
  final String? kind, direction;
}
