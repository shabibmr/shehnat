import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/money.dart';
import 'package:shehnat_investor/participation/data.dart';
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
