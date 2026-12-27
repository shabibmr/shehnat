import 'dart:math';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_bloc.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_state.dart';
import 'package:shehnat_investor/features/investor_data/presentation/financial_scope.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/participation/data.dart';

/// Drops the zeros the server pads decimals with; the value is unchanged.
String shownQuantity(String value) =>
    value.contains('.') ? value.replaceFirst(RegExp(r'\.?0+$'), '') : value;

const _pageSize = 100;

/// The first items of one card, read together with the cards around it. Shows
/// nothing until loaded, or when the server does not return this card.
class CardQuantities extends StatelessWidget {
  const CardQuantities(
    this.cards,
    this.index, {
    super.key,
    this.hideEmpty = false,
    this.style,
  });
  final List<QuantityPair> cards;
  final int index;

  /// Leaves out the line that says nothing is recorded.
  final bool hideEmpty;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final start = index - index % _pageSize;
    final bloc = context.watch<FinancialScope>().quantitySummaries(
      cards.sublist(start, min(start + _pageSize, cards.length)),
    );
    return BlocBuilder<
      ReadBloc<Map<QuantityPair, QuantitySummary>>,
      ReadState<Map<QuantityPair, QuantitySummary>>
    >(
      bloc: bloc,
      builder: (context, state) {
        final summary = state is ReadReady<Map<QuantityPair, QuantitySummary>>
            ? state.value[cards[index]]
            : null;
        if (summary == null || (hideEmpty && summary.lines.isEmpty)) {
          return const SizedBox.shrink();
        }
        final copy = InvestorStrings.of(context);
        return Text(
          summary.lines.isEmpty
              ? copy.noQuantitiesRecorded
              : [
                  for (final line in summary.lines)
                    '${shownQuantity(line.quantity)} ${line.unit}',
                  if (summary.moreLines > 0)
                    copy.moreQuantities(summary.moreLines),
                ].join(' · '),
          style: style ?? Theme.of(context).textTheme.bodyLarge,
        );
      },
    );
  }
}
