import 'package:shehnat_investor/widgets/gold_border.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/money.dart';
import 'package:shehnat_investor/participation/data.dart';
import 'package:shehnat_investor/widgets/shared.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

/// Account totals are independent of the visible filter and current page.
class PortfolioOverview extends StatelessWidget {
  const PortfolioOverview({super.key, required this.portfolio});
  final PortfolioData portfolio;

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    final summary = portfolio.summary;
    final gross = summary?.contributedCents ?? portfolio.loadedContributedCents;
    final refunds = summary?.refundedCents ?? portfolio.loadedRefundedCents;
    final net = (BigInt.parse(gross) - BigInt.parse(refunds)).toString();
    final text = Theme.of(context).textTheme;
    return MergeSemantics(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      // Without server totals the figures cover the loaded records only.
      if (summary == null) Text(copy.loadedPortfolioTitle),
      Text(copy.netInvested, style: text.labelLarge),
      ShehnatFitText(usdFromCents(net),
          textDirection: TextDirection.ltr,
          style: text.headlineLarge?.copyWith(
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()])),
      if (refunds != '0')
        Text('${copy.investedLabel} ${usdFromCents(gross)} · '
            '${copy.refundedLabel} ${usdFromCents(refunds)}'),
    ]));
  }
}

/// Net invested beside the posted result, shown under the holdings.
class PortfolioTotals extends StatelessWidget {
  const PortfolioTotals({
    super.key,
    required this.portfolio,
    required this.profitLossCents,
  });
  final PortfolioData portfolio;

  /// Null until there is a posted settlement to report.
  final String? profitLossCents;

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    final summary = portfolio.summary;
    final gross = summary?.contributedCents ?? portfolio.loadedContributedCents;
    final refunds = summary?.refundedCents ?? portfolio.loadedRefundedCents;
    final net = (BigInt.parse(gross) - BigInt.parse(refunds)).toString();
    var result = '\u2014';
    if (profitLossCents case final cents?) {
      final value = BigInt.parse(cents);
      final amount = usdFromCents(value.abs().toString());
      result = value == BigInt.zero
          ? amount
          : '${copy.profitOrLossWord(cents)} $amount';
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      // Without server totals the figures cover the loaded records only.
      if (summary == null) Text(copy.loadedPortfolioTitle),
      GoldBorders(
        child: DetailKpiGrid(tiles: [
          DetailKpiTile(copy.netInvested, usdFromCents(net),
              side: AlignmentDirectional.centerStart),
          DetailKpiTile(copy.resultsTitle, result,
              side: AlignmentDirectional.centerEnd),
        ]),
      ),
      if (refunds != '0')
        Text('${copy.investedLabel} ${usdFromCents(gross)} · '
            '${copy.refundedLabel} ${usdFromCents(refunds)}'),
    ]);
  }
}
