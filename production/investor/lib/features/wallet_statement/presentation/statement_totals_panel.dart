import 'package:shehnat_investor/widgets/investor_art_panel.dart';
import 'package:shehnat_investor/l10n/instant_format.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/money.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

import '../domain/statement_totals.dart';

class StatementTotalsPanel extends StatelessWidget {
  const StatementTotalsPanel({super.key, required this.totals});
  final StatementTotals totals;

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    final text = Theme.of(context).textTheme;
    ShehnatDisplayValue amount(String label, String cents) =>
        ShehnatDisplayValue(label, usdFromCents(cents), numeric: true);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ShehnatSummaryCard(
          title: copy.periodBalances,
          primary: amount(copy.closingBalance, totals.closing),
          metrics: [
            amount(copy.openingBalance, totals.opening),
            amount(copy.postedCredits, totals.credits),
            amount(copy.postedDebits, totals.debits),
          ],
          metadata: [
            copy.allJournals(totals.count),
            copy.balanceAsOf(formatUtcInstant(context, totals.asOf)),
          ],
        ),
        const SizedBox(height: ShehnatSpace.space2),
        InvestorCompactPanel(child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(copy.separateHolds),
            const SizedBox(height: ShehnatSpace.space1),
            ShehnatMetricGroup(minimumCellWidth: 136, maxColumns: 2, items: [
              amount(copy.withdrawalBalance, totals.withdrawal),
              amount(copy.complianceBalance, totals.compliance),
            ]),
            const Divider(),
            Text(copy.statementIdentity, style: text.bodySmall),
            SelectableText(totals.snapshot, style: text.bodySmall),
          ],
        )),
      ],
    );
  }
}
