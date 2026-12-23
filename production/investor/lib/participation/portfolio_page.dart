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


import 'journey_page.dart';

class PortfolioPage extends StatelessWidget {
  const PortfolioPage({
    super.key,
    this.initialGroup = ListingGroup.all,
    this.showPostedStatement = false,
  });
  final ListingGroup initialGroup;
  final bool showPostedStatement;
  @override
  Widget build(BuildContext c) => JourneyPage(
    id: 'INV-01',
    illustration: ShehnatArt.portfolio,
    title: InvestorStrings.of(c).portfolio,
    refresh: () => c.read<FinancialScope>().refreshPortfolioReads(),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showPostedStatement) ...[
          _PostedStatementSection(showHistory: true),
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
                    body: InvestorStrings.of(c)
                        .yourConfirmedContributionsWillAppear,
                    action: ShehnatButton(
                      label: InvestorStrings.of(c).exploreOpportunities,
                      illustration: ShehnatArt.shipment,
                      onPressed: () => c.go('/shipments'),
                    ),
                  )
                else
                  HoldingFilter(
                    key: ValueKey((c.read<FinancialScope>(), initialGroup)),
                    portfolio: json,
                    initialGroup: initialGroup,
                    onSelected: (group) => c.go(
                      _portfolioLocation(group, statement: showPostedStatement),
                    ),
                    tile: (h) => Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: ShehnatPanel(
                        title: h.name,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            ShehnatMetricGroup(
                              minimumCellWidth: 136,
                              maxColumns: 1,
                              items: [
                                ShehnatDisplayValue(
                                  InvestorStrings.of(c).infoNetCapital,
                                  usdFromCents(h.netContributedCents),
                                  numeric: true,
                                  total: true,
                                ),
                              ],
                            ),
                            const Divider(),
                            ShehnatMetricGroup(
                              minimumCellWidth: 136,
                              maxColumns: 2,
                              items: [
                                ShehnatDisplayValue(
                                  InvestorStrings.of(c).infoContributed,
                                  usdFromCents(h.contributedCents),
                                  numeric: true,
                                ),
                                ShehnatDisplayValue(
                                  InvestorStrings.of(c).recordedRefunds,
                                  usdFromCents(h.refundedCents),
                                  numeric: true,
                                ),
                                if (h.dealAmountCents case final amount?)
                                  ShehnatDisplayValue(
                                    InvestorStrings.of(c).dealAmount,
                                    usdFromCents(amount),
                                    numeric: true,
                                  ),
                              ],
                            ),
                            CardQuantities([
                              for (final card in json.items)
                                (listingId: card.id, versionId: card.versionId),
                            ], json.items.indexOf(h)),
                            const SizedBox(height: 8),
                            Text(InvestorStrings.of(c).listingStatus(h.status)),
                            // Stage 5 is a sale or a write-off. The list cannot
                            // tell which; the holding page can.
                            Text(
                              InvestorStrings.of(c).shipmentStage(
                                h.stage == 5
                                    ? InvestorStrings.of(c).soldOrWrittenOff
                                    : InvestorStrings.of(c).homeStage(h.stage),
                              ),
                            ),
                            const SizedBox(height: 16),
                            ShehnatButton(
                              label: InvestorStrings.of(c).viewContribution,
                              onPressed: () => c.push(
                                holdingLocation(h.id, versionId: h.versionId),
                              ),
                              variant: ShehnatButtonVariant.secondary,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
        if (!showPostedStatement) ...[
          sectionGap,
          _PostedStatementSection(showHistory: true, quietForKyc: true),
        ],
      ],
    ),
  );
}

class _PostedStatementSection extends StatelessWidget {
  const _PostedStatementSection({
    required this.showHistory,
    this.quietForKyc = false,
  });
  final bool showHistory, quietForKyc;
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
        showHistory: showHistory,
        onOpenHolding: (id, versionId) =>
            c.push(holdingLocation(id, versionId: versionId)),
      ),
    ),
  );
}

String _portfolioLocation(ListingGroup group, {bool statement = false}) {
  final params = <String, String>{
    if (group != ListingGroup.all) 'group': group.name,
    if (statement) 'statement': 'posted',
  };
  return params.isEmpty
      ? '/portfolio'
      : Uri(path: '/portfolio', queryParameters: params).toString();
}
