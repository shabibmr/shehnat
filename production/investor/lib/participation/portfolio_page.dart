import 'package:shehnat_investor/widgets/card_quantities.dart';
import 'package:shehnat_investor/features/portfolio/presentation/holding_filter.dart';
import 'package:shehnat_investor/features/portfolio/presentation/portfolio_holding_row.dart';
import 'package:shehnat_investor/features/portfolio/presentation/portfolio_overview.dart';
import 'package:shehnat_investor/features/portfolio/presentation/posted_statement.dart';
import 'package:shehnat_investor/features/portfolio/domain/listing_group.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart' show WatchContext;
import 'package:go_router/go_router.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/widgets/investor_feedback.dart';

import 'package:shehnat_investor/features/investor_data/presentation/financial_scope.dart';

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
  Widget build(BuildContext c) {
    final scope = c.watch<FinancialScope>();
    final quantityStyle = Theme.of(c).textTheme.bodyMedium;
    return JourneyPage(
      id: 'INV-01',
      pullToRefresh: true,
      title: InvestorStrings.of(c).myShipments,
      refresh: scope.refreshPortfolioReads,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (showPostedStatement) ...[
            _PostedStatementSection(showEmpty: true),
            sectionGap,
            TextButton(
              onPressed: () => c.go(_portfolioLocation(initialGroup)),
              child: Text(InvestorStrings.of(c).viewHoldings),
            ),
          ],
          InvestorReadView(
            bloc: scope.portfolio,
            hasMore: (value) => value.hasMore,
            builder: (json) {
              final items = json.items;
              final cards = [
                for (final card in items)
                  (listingId: card.id, versionId: card.versionId),
              ];
              final indices = {
                for (final (index, item) in items.indexed)
                  (item.id, item.versionId): index,
              };
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  PortfolioOverview(portfolio: json),
                  const SizedBox(height: 16),
                  if (items.isEmpty && !json.hasMore)
                    ShehnatEmptyState(
                      illustration: ShehnatArt.shipment,
                      title: InvestorStrings.of(c).noContributionsYet,
                      action: ShehnatButton(
                        label: InvestorStrings.of(c).exploreOpportunities,
                        onPressed: () => c.go('/shipments'),
                      ),
                    )
                  else
                    HoldingFilter(
                      key: ValueKey(scope),
                      portfolio: json,
                      initialGroup: initialGroup,
                      onSelected: (group) => c.go(
                        _portfolioLocation(
                          group,
                          statement: showPostedStatement,
                        ),
                      ),
                      tile: (h) => PortfolioHoldingRow(
                        h,
                        quantities: CardQuantities(
                          cards,
                          indices[(h.id, h.versionId)] ?? 0,
                          hideEmpty: true,
                          style: quantityStyle,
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

String _portfolioLocation(ListingGroup group, {bool statement = false}) {
  final params = <String, String>{
    if (group != ListingGroup.ongoing) 'group': group.name,
    if (statement) 'statement': 'posted',
  };
  return params.isEmpty
      ? '/portfolio'
      : Uri(path: '/portfolio', queryParameters: params).toString();
}
