import 'package:flutter_bloc/flutter_bloc.dart' show ReadContext, WatchContext;
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/investor_data/presentation/financial_scope.dart';
import 'package:shehnat_investor/features/portfolio/domain/listing_group.dart';
import 'package:shehnat_investor/features/portfolio/presentation/holding_filter.dart';
import 'package:shehnat_investor/features/portfolio/presentation/portfolio_holding_row.dart';
import 'package:shehnat_investor/features/portfolio/presentation/portfolio_overview.dart';
import 'package:shehnat_investor/features/profile/presentation/reports/statement_export_bar.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/participation/journey_page.dart';
import 'package:shehnat_investor/widgets/card_quantities.dart';
import 'package:shehnat_investor/widgets/investor_feedback.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

/// Investor trades/holdings list under the Account tab.
class MyTradesPage extends StatelessWidget {
  const MyTradesPage({super.key, this.initialGroup = ListingGroup.ongoing});

  final ListingGroup initialGroup;

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    final scope = context.watch<FinancialScope>();
    return JourneyPage(
      id: 'PROF-08',
      title: copy.screenTitle('PROF-08'),
      pullToRefresh: true,
      refresh: () => context.read<FinancialScope>().refreshPortfolioReads(),
      child: InvestorReadView(
        bloc: scope.portfolio,
        hasMore: (value) => value.hasMore,
        builder: (portfolio) {
          final items = portfolio.items;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PortfolioOverview(portfolio: portfolio),
              const SizedBox(height: ShehnatSpace.space3),
              if (items.isEmpty && !portfolio.hasMore)
                ShehnatEmptyState(
                  illustration: ShehnatArt.shipment,
                  title: copy.noTradesRecorded,
                  action: ShehnatButton(
                    label: copy.exploreOpportunities,
                    onPressed: () => context.go('/shipments'),
                  ),
                )
              else ...[
                HoldingFilter(
                  key: ValueKey(scope),
                  portfolio: portfolio,
                  initialGroup: initialGroup,
                  onSelected: (group) => context.go(_tradesLocation(group)),
                  tile: (holding) => PortfolioHoldingRow(
                    holding,
                    quantities: CardQuantities(
                      [
                        for (final card in portfolio.items)
                          (listingId: card.id, versionId: card.versionId),
                      ],
                      portfolio.items.indexOf(holding),
                      hideEmpty: true,
                    ),
                  ),
                ),
                const SizedBox(height: ShehnatSpace.space2),
                StatementExportBar(
                  filePrefix: 'trades-statement',
                  onExport: (from, through, format) => context
                      .read<InvestorApi>()
                      .tradesStatement(
                        from: from,
                        through: through,
                        format: format,
                      ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

String _tradesLocation(ListingGroup group) => group == ListingGroup.ongoing
    ? '/profile/my-trades'
    : Uri(
        path: '/profile/my-trades',
        queryParameters: {'group': group.name},
      ).toString();
