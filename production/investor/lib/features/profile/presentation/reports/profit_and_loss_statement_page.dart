import 'package:flutter_bloc/flutter_bloc.dart' show ReadContext, WatchContext;
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/investor_data/presentation/financial_scope.dart';
import 'package:shehnat_investor/features/profile/presentation/reports/statement_export_bar.dart';
import 'package:shehnat_investor/l10n/information_strings.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/money.dart';
import 'package:shehnat_investor/participation/data.dart';
import 'package:shehnat_investor/participation/journey_page.dart';
import 'package:shehnat_investor/widgets/investor_feedback.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

/// Account-level profit and loss summary statement under the Account tab.
class ProfitAndLossStatementPage extends StatelessWidget {
  const ProfitAndLossStatementPage({super.key});

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    final scope = context.watch<FinancialScope>();
    return JourneyPage(
      id: 'PROF-10',
      title: copy.screenTitle('PROF-10'),
      pullToRefresh: true,
      refresh: () => context.read<FinancialScope>().refreshPortfolioReads(),
      child: InvestorReadView(
        bloc: scope.postedReturnsSummary,
        builder: (summary) => InvestorReadView(
          bloc: scope.postedReturns,
          hasMore: (value) => value.hasMore,
          builder: (returns) {
            final agreement = postedStatementAgreement(summary, returns);
            if (summary.allocationCount == '0' &&
                returns.items.isEmpty &&
                agreement != PostedStatementAgreement.conflict) {
              return ShehnatEmptyState(
                illustration: ShehnatArt.portfolio,
                title: copy.noPostedSettlements,
              );
            }
            ShehnatDisplayValue amount(String label, String cents) =>
                ShehnatDisplayValue(label, usdFromCents(cents), numeric: true);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: ShehnatSpace.space2,
              children: [
                Text(copy.profitAndLossSummaryNote),
                if (agreement == PostedStatementAgreement.conflict)
                  ShehnatCallout(
                    message: copy.postedStatementConflict,
                    tone: ShehnatCalloutTone.attention,
                  ),
                ShehnatSummaryCard(
                  title: copy.resultsTitle,
                  primary: amount(copy.infoRecordedPayout, summary.payoutCents),
                  metrics: [
                    amount(copy.infoCapital, summary.capitalCents),
                    amount(copy.netProfitOrLossLabel, summary.profitLossCents),
                    ShehnatDisplayValue(
                      copy.allocationCountLabel,
                      summary.allocationCount,
                      numeric: true,
                    ),
                  ],
                ),
                StatementExportBar(
                  filePrefix: 'returns-statement',
                  onExport: (from, through, format) => context
                      .read<InvestorApi>()
                      .returnsStatement(
                        from: from,
                        through: through,
                        format: format,
                      ),
                ),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton(
                    onPressed: () => context.push('/profile/gains-and-losses'),
                    child: Text(copy.openPostedBreakdown),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
