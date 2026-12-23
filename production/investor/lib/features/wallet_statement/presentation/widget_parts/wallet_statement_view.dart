part of '../wallet_statement_view.dart';

class WalletStatementView extends StatefulWidget {
  const WalletStatementView({
    super.key,
    required this.bloc,
    this.onExport,
    this.quietForKyc = false,
  });

  /// Another part of the screen already asks for KYC.
  final bool quietForKyc;
  final WalletStatementBloc bloc;
  final Future<List<int>> Function(String from, String through, String format)?
  onExport;
  @override
  State<WalletStatementView> createState() => _WalletStatementViewState();
}
