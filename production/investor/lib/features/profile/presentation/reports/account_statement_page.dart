import 'package:flutter_bloc/flutter_bloc.dart' show ReadContext, WatchContext;
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/investor_data/presentation/financial_scope.dart';
import 'package:shehnat_investor/features/wallet_statement/presentation/wallet_statement_view.dart';
import 'package:shehnat_investor/features/wallet_statement/presentation/wallet_summary_header.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/participation/journey_page.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

/// Account statement page under the Account tab, reusing the wallet ledger.
class AccountStatementPage extends StatelessWidget {
  const AccountStatementPage({super.key});

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    final scope = context.watch<FinancialScope>();
    return JourneyPage(
      id: 'PROF-07',
      title: copy.screenTitle('PROF-07'),
      pullToRefresh: true,
      refresh: () => context.read<FinancialScope>()
        ..refreshDashboardReads()
        ..refreshWalletReads(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          WalletSummaryHeader(key: ObjectKey(scope)),
          const SizedBox(height: ShehnatSpace.space5),
          ShehnatSectionHeader(title: copy.walletTransactionHistory),
          const SizedBox(height: 16),
          WalletStatementView(
            key: ObjectKey(scope.walletStatement),
            quietForKyc: true,
            bloc: scope.walletStatement,
            onExport: (from, through, format) => context
                .read<InvestorApi>()
                .walletStatement(from: from, through: through, format: format),
          ),
        ],
      ),
    );
  }
}
