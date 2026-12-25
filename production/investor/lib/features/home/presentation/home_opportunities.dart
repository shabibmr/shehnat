import 'dart:math';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/features/discovery/data/discovery_repository.dart';
import 'package:shehnat_investor/features/home/presentation/home_carousel.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_bloc.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_state.dart';
import 'package:shehnat_investor/features/investor_data/presentation/financial_scope.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/participation/journey_page.dart';
import 'package:shehnat_investor/widgets/card_quantities.dart';
import 'package:shehnat_investor/widgets/investor_feedback.dart';
import 'package:shehnat_investor/widgets/opportunity_card.dart';

/// The first three opportunities: a snapping row on phones, a [grid] when wide.
class HomeOpportunities extends StatelessWidget {
  const HomeOpportunities({super.key, this.grid = false});
  final bool grid;

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    final scope = context.watch<FinancialScope>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Semantics(
              header: true,
              child: Text(
                copy.exploreOpportunities,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            TextButton(
              onPressed: () => context.go('/shipments'),
              child: Text(copy.homeViewAll, semanticsLabel: copy.viewAllOpportunities),
            ),
          ],
        ),
        const SizedBox(height: ShehnatSpace.space1),
        InvestorReadView(
          quietForKyc: true,
          bloc: scope.listings,
          builder: (items) => items.isEmpty
              ? ShehnatEmptyState(
                  illustration: ShehnatArt.shipment,
                  title: copy.noOpportunitiesAvailable,
                  body: copy.newApprovedOpportunitiesWillAppear,
                )
              : BlocBuilder<
                  ReadBloc<DiscoveryOptions>,
                  ReadState<DiscoveryOptions>
                >(
                  bloc: scope.listingOptions,
                  builder: (context, metadata) {
                    final options = metadata is ReadReady<DiscoveryOptions>
                        ? metadata.value
                        : null;
                    final shown = items.take(3).toList();
                    final cards = [
                      for (final (index, item) in shown.indexed)
                        DetailReadLease(
                          key: ValueKey(item.id),
                          listingId: item.id,
                          child: OpportunityCard(
                            item,
                            compact: true,
                            categoryName: options?.categories[item.categoryId],
                            origin: options?.countries[item.originCountryId],
                            destination:
                                options?.countries[item.destinationCountryId],
                            quantities: CardQuantities(
                              [
                                for (final card in shown)
                                  (listingId: card.id, versionId: null),
                              ],
                              index,
                            ),
                          ),
                        ),
                    ];
                    if (!grid) return HomeCarousel(children: cards);
                    return LayoutBuilder(
                      builder: (context, bounds) {
                        const gap = ShehnatSpace.space2;
                        final columns = bounds.maxWidth >= 600 ? 2 : 1;
                        final width = max(
                          0.0,
                          (bounds.maxWidth - gap * (columns - 1)) / columns,
                        );
                        return Wrap(
                          spacing: gap,
                          runSpacing: gap,
                          children: [
                            for (final card in cards)
                              SizedBox(
                                key: card.key,
                                width: width,
                                child: card,
                              ),
                          ],
                        );
                      },
                    );
                  },
                ),
        ),
      ],
    );
  }
}
