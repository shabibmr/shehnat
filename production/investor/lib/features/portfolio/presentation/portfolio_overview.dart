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
    final counts = summary?.statusCounts;
    final text = Theme.of(context).textTheme;
    return ShehnatPanel(
      title: summary == null ? copy.loadedPortfolioTitle : copy.accountPortfolioTitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(copy.portfolioGross(usdAmountFromCents(gross))),
          Text(copy.portfolioRefunded(usdAmountFromCents(refunds))),
          const SizedBox(height: ShehnatSpace.space1),
          const Divider(),
          Text(
            copy.portfolioNet(usdAmountFromCents(net)),
            style: text.titleLarge?.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: ShehnatSpace.space1),
          if (summary != null) Text(copy.accountHoldingCount(summary.holdingCount)),
          if (counts != null) ...[
            Text(copy.activeHoldingCount(counts.live)),
            Text(copy.completedHoldingCount(counts.completed)),
            Text(copy.remainingStatusCount(counts.other)),
          ],
          Text(copy.loadedHoldingCount(portfolio.items.length)),
          if (summary == null) Text(copy.portfolioLoadedScope),
          Text(copy.portfolioScope, style: text.bodySmall),
        ],
      ),
    );
  }
}
