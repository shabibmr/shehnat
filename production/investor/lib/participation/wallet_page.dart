import 'package:shehnat_investor/l10n/investor_strings.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart' show ReadContext, WatchContext;
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/investor_data/presentation/financial_scope.dart';
import 'package:shehnat_investor/features/wallet_statement/presentation/wallet_summary_header.dart';

import 'package:shehnat_investor/features/wallet_statement/presentation/wallet_statement_view.dart';

import 'journey_page.dart';

class WalletPage extends StatelessWidget {
  const WalletPage({super.key});

  @override
  Widget build(BuildContext c) => JourneyPage(
    id: 'WAL-01',
    title: InvestorStrings.of(c).wallet,
    pullToRefresh: true,
    actions: [
      IconButton(
        tooltip: InvestorStrings.of(c).helpAvailableTitle,
        icon: const Icon(Icons.help_outline),
        onPressed: () => showDialog<void>(
          context: c,
          builder: (dialog) => AlertDialog(
            title: Text(InvestorStrings.of(dialog).helpAvailableTitle),
            content: Text(InvestorStrings.of(dialog).helpAvailableBody),
          ),
        ),
      ),
    ],
    refresh: () => c.read<FinancialScope>()
      ..refreshDashboardReads()
      ..refreshWalletReads(),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        WalletSummaryHeader(key: ObjectKey(c.watch<FinancialScope>())),
        const SizedBox(height: ShehnatSpace.space5),
        ShehnatSectionHeader(
          title: InvestorStrings.of(c).walletTransactionHistory,
        ),
        const SizedBox(height: 16),
        WalletStatementView(
          key: ObjectKey(c.watch<FinancialScope>().walletStatement),
          quietForKyc: true,
          bloc: c.watch<FinancialScope>().walletStatement,
          onExport: (from, through, format) => c
              .read<InvestorApi>()
              .walletStatement(from: from, through: through, format: format),
        ),
      ],
    ),
  );
}
