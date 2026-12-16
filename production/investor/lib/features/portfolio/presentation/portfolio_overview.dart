import 'package:shehnat_investor/features/portfolio/presentation/recorded_investment_journey.dart';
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
      illustration: ShehnatArt.portfolio,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PortfolioRecordedFact(copy.portfolioNet(usdAmountFromCents(net)), emphasis: true),
          const SizedBox(height: ShehnatSpace.space1),
          ShehnatDataGrid(maxColumns: 2, children: [
            PortfolioRecordedFact(copy.portfolioGross(usdAmountFromCents(gross))),
            PortfolioRecordedFact(copy.portfolioRefunded(usdAmountFromCents(refunds))),
            if (summary != null) ShehnatFact(copy.accountHoldingCount(summary.holdingCount), separator: ': '),
            if (counts != null) ...[
              ShehnatFact(copy.activeHoldingCount(counts.live), separator: ': '),
              ShehnatFact(copy.completedHoldingCount(counts.completed), separator: ': '),
              ShehnatFact(copy.remainingStatusCount(counts.other), separator: ': '),
            ],
            ShehnatFact(copy.loadedHoldingCount(portfolio.items.length), separator: ': '),
          ]),
          const SizedBox(height: ShehnatSpace.space2),
          if (summary == null) Text(copy.portfolioLoadedScope),
          Text(copy.portfolioScope, style: text.bodySmall),
        ],
      ),
    );
  }
}
