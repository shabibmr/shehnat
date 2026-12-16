import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/l10n/information_strings.dart';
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
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ShehnatSummaryCard(
        title: summary == null ? copy.loadedPortfolioTitle : copy.accountPortfolioTitle,
        primary: ShehnatDisplayValue(copy.infoNetCapital, usdFromCents(net), numeric: true),
        metrics: [
          ShehnatDisplayValue(copy.infoContributions, usdFromCents(gross), numeric: true),
          ShehnatDisplayValue(copy.recordedRefunds, usdFromCents(refunds), numeric: true),
        ],
        metadata: [
          if (summary == null) copy.portfolioLoadedScope,
          copy.portfolioScope,
        ],
      ),
      const SizedBox(height: ShehnatSpace.space2),
      ShehnatPanel(title: copy.portfolio, child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (summary != null) Text(copy.accountHoldingCount(summary.holdingCount)),
          if (counts != null) ShehnatMetricGroup(items: [
            ShehnatDisplayValue(copy.infoActiveHoldings, counts.live, numeric: true),
            ShehnatDisplayValue(copy.infoCompletedHoldings, counts.completed, numeric: true),
            ShehnatDisplayValue(copy.infoCancelledOtherHoldings, counts.other, numeric: true),
          ]),
          Text(copy.loadedHoldingCount(portfolio.items.length)),
        ],
      )),
    ]);
  }
}
