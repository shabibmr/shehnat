import 'package:shehnat_investor/features/portfolio/presentation/holding_filter.dart';
import 'package:shehnat_investor/features/portfolio/presentation/portfolio_holding_row.dart';
import 'package:shehnat_investor/features/portfolio/presentation/portfolio_overview.dart';
import 'package:shehnat_investor/features/portfolio/presentation/posted_statement.dart';
import 'package:shehnat_investor/features/portfolio/domain/listing_group.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart' show BlocBuilder, WatchContext;
import 'package:go_router/go_router.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/widgets/investor_feedback.dart';

import 'package:shehnat_investor/features/investor_data/presentation/financial_scope.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_bloc.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_state.dart';

import 'data.dart';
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
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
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
                      tile: (h) => PortfolioHoldingRow(h),
                      noOngoingTitle: InvestorStrings.of(c).noLiveShipments,
                    ),
                  const SizedBox(height: 16),
                  BlocBuilder<
                    ReadBloc<PostedReturnsSummary>,
                    ReadState<PostedReturnsSummary>
                  >(
                    bloc: scope.postedReturnsSummary,
                    // A failed read is reported by the statement below.
                    builder: (_, state) => PortfolioTotals(
                      portfolio: json,
                      profitLossCents: switch (state) {
                        ReadReady(:final value)
                            when value.allocationCount != '0' =>
                          value.profitLossCents,
                        _ => null,
                      },
                    ),
                  ),
                ],
              );
            },
          ),
          if (!showPostedStatement) ...[
            sectionGap,
            _PostedStatementSection(quietForKyc: true, warningsOnly: true),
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
    this.warningsOnly = false,
  });
  final bool showEmpty, quietForKyc;

  /// Leaves out the totals and the per-shipment rows.
  final bool warningsOnly;
  @override
  Widget build(BuildContext c) => InvestorReadView(
    quietForKyc: quietForKyc,
    bloc: c.watch<FinancialScope>().postedReturnsSummary,
    builder: (summary) => InvestorReadView(
      bloc: c.watch<FinancialScope>().postedReturns,
      hasMore: warningsOnly ? null : (PostedReturns value) => value.hasMore,
      builder: (returns) => PostedSettlementView(
        summary: summary,
        returns: returns,
        showHistory: !warningsOnly,
        showEmpty: showEmpty,
        showTotals: !warningsOnly,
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
