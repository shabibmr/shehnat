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
    Widget amount(String label, String cents, {bool emphasis = false}) =>
      ShehnatFact('$label · ${copy.usdAmount(usdAmountFromCents(cents))}', emphasis: emphasis);
    return ShehnatPanel(
      title: copy.periodBalances,
      illustration: ShehnatArt.wallet,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(copy.allJournals(totals.count)),
          Text(
            copy.balanceAsOf(formatUtcInstant(context, totals.asOf)),
            style: text.bodySmall,
          ),
          const SizedBox(height: 12),
          amount(copy.closingBalance, totals.closing, emphasis: true),
          const SizedBox(height: 8),
          ShehnatDataGrid(children: [
            amount(copy.openingBalance, totals.opening),
            amount(copy.postedCredits, totals.credits),
            amount(copy.postedDebits, totals.debits),
          ]),
          const SizedBox(height: 12),
          Text(copy.separateHolds, style: text.bodySmall),
          ShehnatDataGrid(maxColumns: 2, children: [
            amount(copy.withdrawalBalance, totals.withdrawal),
            amount(copy.complianceBalance, totals.compliance),
          ]),
          const SizedBox(height: 12),
          Text(copy.statementIdentity, style: text.bodySmall),
          SelectableText(totals.snapshot, style: text.bodySmall),
        ],
      ),
    );
  }
}
