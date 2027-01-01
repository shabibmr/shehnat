import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_bloc.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_state.dart';
import 'package:shehnat_investor/features/investor_data/presentation/financial_scope.dart';
import 'package:shehnat_investor/l10n/information_strings.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/money.dart';
import 'package:shehnat_investor/participation/data.dart';
import 'package:shehnat_investor/features/portfolio/domain/listing_group.dart';
import 'package:shehnat_investor/features/portfolio/presentation/portfolio_holding_row.dart';
import 'package:shehnat_investor/widgets/investor_feedback.dart';

/// Home lists at most this many on-going holdings; My Shipments has them all.
const homePreviewHoldings = 3;

/// Invested amounts and on-going holdings. Takes no space when
/// no shipment is on-going, so it carries its own gap below.
class HomeHoldingsSummary extends StatelessWidget {
  const HomeHoldingsSummary({super.key, required this.hideAmounts});
  final bool hideAmounts;

  @override
  Widget build(BuildContext context) {
    final scope = context.watch<FinancialScope>();
    return BlocBuilder<ReadBloc<PortfolioData>, ReadState<PortfolioData>>(
      bloc: scope.portfolio,
      builder: (context, state) =>
          state is ReadReady<PortfolioData> && _ongoing(state.value).isEmpty
          ? const SizedBox.shrink()
          : Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _panel(context, scope),
            ),
    );
  }

  // The same meaning as the On-going tab in My Shipments.
  Iterable<Holding> _ongoing(PortfolioData p) =>
      p.items.where((h) => ListingGroup.ongoing.includes(h.status));

  Widget _panel(BuildContext context, FinancialScope scope) {
    return InvestorReadView(
      quietForKyc: true,
      bloc: scope.portfolio,
      builder: (p) {
        final summary = p.summary;
        final shown = _ongoing(p).take(homePreviewHoldings);
        final gross =
            summary?.contributedCents ??
            p.items
                .fold(
                  BigInt.zero,
                  (sum, h) => sum + BigInt.parse(h.contributedCents),
                )
                .toString();
        final refunds =
            summary?.refundedCents ??
            p.items
                .fold(
                  BigInt.zero,
                  (sum, h) => sum + BigInt.parse(h.refundedCents),
                )
                .toString();
        final copy = InvestorStrings.of(context);
        final title = summary == null
            ? (p.hasMore
                  ? copy.portfolioLoadedPage
                  : copy.portfolioLoadedRecords)
            : copy.yourShipments;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(
                title,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            ShehnatMetricGroup(
              inline: true,
              items: [
                if (!hideAmounts)
                  ShehnatDisplayValue(
                    copy.infoContributions,
                    usdFromCents(gross),
                    numeric: true,
                  ),
                if (!hideAmounts && refunds != '0')
                  ShehnatDisplayValue(
                    copy.recordedRefunds,
                    usdFromCents(refunds),
                    numeric: true,
                  ),
              ],
            ),
            if (summary == null && p.hasMore)
              Text(copy.partialSummaryMoreHoldingsAre),
            for (final holding in shown)
              Padding(
                padding: const EdgeInsets.only(top: ShehnatSpace.space2),
                child: PortfolioHoldingRow(holding, hideAmounts: hideAmounts),
              ),
            TextButton(
              key: const Key('home-shipments-show-all'),
              onPressed: () => context.go('/portfolio'),
              child: Text(copy.homeShowAllShipments),
            ),
          ],
        );
      },
    );
  }
}
