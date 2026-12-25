import 'package:shehnat_investor/widgets/card_quantities.dart';
import 'package:shehnat_investor/features/portfolio/presentation/holding_filter.dart';
import 'package:shehnat_investor/features/portfolio/presentation/portfolio_overview.dart';
import 'package:shehnat_investor/features/portfolio/presentation/posted_statement.dart';
import 'package:shehnat_investor/features/portfolio/domain/listing_group.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/l10n/information_strings.dart';



import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart'
    show
        ReadContext,
        WatchContext;
import 'package:go_router/go_router.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/money.dart';
import 'package:shehnat_investor/widgets/investor_feedback.dart';

import 'package:shehnat_investor/features/investor_data/presentation/financial_scope.dart';


import 'package:shehnat_investor/widgets/opportunity_card.dart';
import 'package:shehnat_investor/participation/data.dart';

import 'journey_page.dart';

class PortfolioPage extends StatelessWidget {
  const PortfolioPage({
    super.key,
    this.initialGroup = ListingGroup.ongoing,
    this.showPostedStatement = false,
  });
  final ListingGroup initialGroup;
  final bool showPostedStatement;
  @override
  Widget build(BuildContext c) => JourneyPage(
    id: 'INV-01',
    pullToRefresh: true,
    title: InvestorStrings.of(c).myShipments,
    refresh: () => c.read<FinancialScope>().refreshPortfolioReads(),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showPostedStatement) ...[
          _PostedStatementSection(showEmpty: true),
          sectionGap,
          TextButton(
            onPressed: () => c.go('/portfolio'),
            child: Text(InvestorStrings.of(c).viewHoldings),
          ),
        ],
        InvestorReadView(
          bloc: c.watch<FinancialScope>().portfolio,
          hasMore: (value) => value.hasMore,
          builder: (json) {
            final items = json.items;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PortfolioOverview(portfolio: json),
                const SizedBox(height: 16),
                if (items.isEmpty && !json.hasMore)
                  ShehnatEmptyState(
                    illustration: ShehnatArt.portfolio,
                    title: InvestorStrings.of(c).noContributionsYet,
                    action: ShehnatButton(
                      label: InvestorStrings.of(c).exploreOpportunities,
                      illustration: ShehnatArt.shipment,
                      onPressed: () => c.go('/shipments'),
                    ),
                  )
                else
                  HoldingFilter(
                    key: ValueKey(c.read<FinancialScope>()),
                    portfolio: json,
                    initialGroup: initialGroup,
                    onSelected: (group) => c.go(
                      _portfolioLocation(group, statement: showPostedStatement),
                    ),
                    tile: (h) => _HoldingRow(
                      h,
                      quantities: CardQuantities(
                        [
                          for (final card in json.items)
                            (listingId: card.id, versionId: card.versionId),
                        ],
                        json.items.indexOf(h),
                        hideEmpty: true,
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
        if (!showPostedStatement) ...[
          sectionGap,
          _PostedStatementSection(quietForKyc: true),
        ],
      ],
    ),
  );
}

class _PostedStatementSection extends StatelessWidget {
  const _PostedStatementSection({
    this.showEmpty = false,
    this.quietForKyc = false,
  });
  final bool showEmpty, quietForKyc;
  @override
  Widget build(BuildContext c) => InvestorReadView(
    quietForKyc: quietForKyc,
    bloc: c.watch<FinancialScope>().postedReturnsSummary,
    builder: (summary) => InvestorReadView(
      bloc: c.watch<FinancialScope>().postedReturns,
      hasMore: (value) => value.hasMore,
      builder: (returns) => PostedSettlementView(
        summary: summary,
        returns: returns,
        showHistory: true,
        showEmpty: showEmpty,
        onOpenHolding: (id, versionId) =>
            c.push(holdingLocation(id, versionId: versionId)),
      ),
    ),
  );
}

/// One shipment: the investor's money, and the ship along its stages.
class _HoldingRow extends StatelessWidget {
  const _HoldingRow(this.holding, {required this.quantities});
  final Holding holding;
  final Widget quantities;

  @override
  Widget build(BuildContext context) {
    final h = holding;
    final copy = InvestorStrings.of(context);
    final text = Theme.of(context).textTheme;
    final amount = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Semantics(
            label:
                '${copy.infoContributed} ${usdFromCents(h.contributedCents)}',
            excludeSemantics: true,
            child: ShehnatFitText(
              usdFromCents(h.contributedCents),
              textDirection: TextDirection.ltr,
              style: text.titleMedium?.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ),
        const Icon(Icons.chevron_right),
      ],
    );
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        key: ValueKey('holding-${h.id}-${h.versionId}'),
        onTap: () =>
            context.push(holdingLocation(h.id, versionId: h.versionId)),
        child: Padding(
          padding: const EdgeInsets.only(top: ShehnatSpace.space2),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: ShehnatSpace.space2,
                children: [
                  Text(h.name, style: text.titleMedium),
                  amount,
                ],
              ),
              // The words below say the stage; the bar only pictures it.
              if (h.stage >= 0 && h.stage <= 6)
                ExcludeSemantics(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: ShehnatSpace.space1,
                    ),
                    child: ShehnatFundingProgress(
                      basisPoints: h.stage * 10000 ~/ 6,
                      label: '',
                      unavailableLabel: '',
                      marker: const SailingShip(),
                    ),
                  ),
                ),
              // Stage 5 is a sale or a write-off. The list cannot tell which;
              // the holding page can.
              Wrap(
                spacing: ShehnatSpace.space2,
                children: [
                  Text(
                    h.stage == 5
                        ? copy.soldOrWrittenOff
                        : copy.homeStage(h.stage),
                  ),
                  if (h.status != 'live') Text(copy.listingStatus(h.status)),
                  quantities,
                ],
              ),
              if (h.refundedCents != '0')
                Text('${copy.refundedLabel} ${usdFromCents(h.refundedCents)}'),
              if (h.dealAmountCents case final deal?)
                Text(
                  '${copy.dealAmount} ${usdFromCents(deal)}',
                  style: text.bodySmall,
                ),
              const SizedBox(height: ShehnatSpace.space2),
              const Divider(height: 1),
            ],
          ),
        ),
      ),
    );
  }
}

String _portfolioLocation(ListingGroup group, {bool statement = false}) {
  final params = <String, String>{
    if (group != ListingGroup.ongoing) 'group': group.name,
    if (statement) 'statement': 'posted',
  };
  return params.isEmpty
      ? '/portfolio'
      : Uri(path: '/portfolio', queryParameters: params).toString();
}
