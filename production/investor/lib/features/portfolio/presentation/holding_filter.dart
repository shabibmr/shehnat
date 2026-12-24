import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/participation/data.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

import '../domain/listing_group.dart';

final class _FilterCubit extends Cubit<ListingGroup> {
  _FilterCubit(super.initialState);
  void select(ListingGroup value) => emit(value);
}

class HoldingFilter extends StatelessWidget {
  const HoldingFilter({super.key, required this.portfolio, required this.tile,
    this.initialGroup = ListingGroup.all, this.onSelected});
  final ListingGroup initialGroup;
  final ValueChanged<ListingGroup>? onSelected;
  final PortfolioData portfolio;
  final Widget Function(Holding) tile;

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    return BlocProvider(
      create: (_) => _FilterCubit(initialGroup),
      child: BlocBuilder<_FilterCubit, ListingGroup>(
        builder: (context, group) {
          final visible = portfolio.items
              .where((h) => group.includes(h.status))
              .toList();
          final summary = portfolio.summary;
          // The server counts cancelled and other listings together, so those
          // two filters have no total of their own.
          final total = switch (group) {
            ListingGroup.all => summary?.holdingCount,
            ListingGroup.active => summary?.statusCounts?.live,
            ListingGroup.completed => summary?.statusCounts?.completed,
            ListingGroup.cancelled || ListingGroup.other => null,
          };
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ShehnatSectionHeader(title: copy.listingFilter),
              const SizedBox(height: ShehnatSpace.space1),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final option in ListingGroup.values)
                    ChoiceChip(
                      label: Text(copy.listingGroup(option)),
                      selected: group == option,
                      onSelected: (_) {
                        context.read<_FilterCubit>().select(option);
                        onSelected?.call(option);
                      },
                    ),
                ],
              ),
              if (portfolio.hasMore) ...[
                const SizedBox(height: ShehnatSpace.space1),
                ShehnatCallout(message: copy.partialHoldings(
                  portfolio.items.length, summary?.holdingCount)),
              ],
              const SizedBox(height: ShehnatSpace.space1),
              Text(total == null
                ? copy.holdingsInFilter(visible.length)
                : copy.holdingsShownOfTotal(visible.length, total)),
              if (visible.isEmpty) ShehnatEmptyState(title: copy.noMatchingHoldings, illustration: ShehnatArt.portfolio),
              if (visible.isNotEmpty) ...[
                const SizedBox(height: ShehnatSpace.space1),
                LayoutBuilder(builder: (context, box) {
                  final columns = box.maxWidth >= 860 &&
                    MediaQuery.textScalerOf(context).scale(16) <= 22 ? 2 : 1;
                  final width = (box.maxWidth - (columns - 1) * ShehnatSpace.space2) / columns;
                  return Wrap(spacing: ShehnatSpace.space2, runSpacing: ShehnatSpace.space1,
                    children: [
                      for (final holding in visible)
                        SizedBox(key: ValueKey((holding.id, holding.versionId)),
                          width: width, child: tile(holding)),
                    ]);
                }),
              ],
            ],
          );
        },
      ),
    );
  }
}
