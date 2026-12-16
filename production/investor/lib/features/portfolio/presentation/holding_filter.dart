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
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                copy.listingFilter,
                style: Theme.of(context).textTheme.titleMedium,
              ),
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
              if (portfolio.hasMore)
                ShehnatCallout(message: copy.loadedHoldingsOnly),
              if (visible.isEmpty) ShehnatEmptyState(title: copy.noMatchingHoldings, illustration: ShehnatArt.portfolio),
              for (final holding in visible) tile(holding),
            ],
          );
        },
      ),
    );
  }
}
