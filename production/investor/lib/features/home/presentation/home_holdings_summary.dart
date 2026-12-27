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
import 'package:shehnat_investor/participation/journey_page.dart';
import 'package:shehnat_investor/widgets/investor_art_panel.dart';
import 'package:shehnat_investor/widgets/investor_feedback.dart';

/// Home previews a few active holdings initially and can expand to show all.
const homePreviewHoldings = 2;

/// Invested amounts and active holdings. Takes no space when
/// nothing is held, so it carries its own gap below.
class HomeHoldingsSummary extends StatefulWidget {
  const HomeHoldingsSummary({super.key, required this.hideAmounts});
  final bool hideAmounts;

  @override
  State<HomeHoldingsSummary> createState() => _HomeHoldingsSummaryState();
}

class _HomeHoldingsSummaryState extends State<HomeHoldingsSummary> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final scope = context.watch<FinancialScope>();
    return BlocBuilder<ReadBloc<PortfolioData>, ReadState<PortfolioData>>(
      bloc: scope.portfolio,
      builder: (context, state) =>
          state is ReadReady<PortfolioData> && _nothingHeld(state.value)
          ? const SizedBox.shrink()
          : Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _panel(context, scope),
            ),
    );
  }

  bool _nothingHeld(PortfolioData p) =>
      p.summary?.holdingCount == '0' ||
      (p.summary == null && !p.hasMore && p.items.isEmpty);

  Widget _panel(BuildContext context, FinancialScope scope) {
    return InvestorReadView(
      quietForKyc: true,
      bloc: scope.portfolio,
      builder: (p) {
        final summary = p.summary;
        final live = p.items.where((h) => h.status == 'live').toList();
        final active = _expanded
            ? live
            : live.take(homePreviewHoldings).toList();
        final canToggle = live.length > homePreviewHoldings;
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
        return InvestorCompactPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      title,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  TextButton(
                    onPressed: () => context.go('/portfolio'),
                    child: Text(copy.viewAllHoldings),
                  ),
                ],
              ),
              ShehnatMetricGroup(
                inline: true,
                items: [
                  if (!widget.hideAmounts)
                    ShehnatDisplayValue(
                      copy.infoContributions,
                      usdFromCents(gross),
                      numeric: true,
                    ),
                  if (!widget.hideAmounts && refunds != '0')
                    ShehnatDisplayValue(
                      copy.recordedRefunds,
                      usdFromCents(refunds),
                      numeric: true,
                    ),
                ],
              ),
              if (summary == null && p.hasMore)
                Text(copy.partialSummaryMoreHoldingsAre),
              for (final holding in active)
                DetailReadLease(
                  key: ValueKey((holding.id, holding.versionId)),
                  listingId: holding.id,
                  child: InvestorReadView(
                    quietForKyc: true,
                    bloc: scope.progress(
                      holding.id,
                      versionId: holding.versionId,
                    ),
                    builder: (progress) => Material(
                      type: MaterialType.transparency,
                      child: ListTile(
                        key: ValueKey('dashboard-operational-${holding.id}'),
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        title: Text(holding.name),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _StageDots(stage: progress.stage),
                            Text(listingStageName(copy, progress)),
                          ],
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => context.go(
                          holdingLocation(
                            holding.id,
                            versionId: holding.versionId,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              if (canToggle)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton(
                    key: const Key('home-shipments-toggle'),
                    onPressed: () => setState(() => _expanded = !_expanded),
                    child: Text(
                      _expanded
                          ? copy.homeShowFewerShipments
                          : copy.homeShowAllShipments,
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Position along the seven shipment stages; the words beside it name it.
class _StageDots extends StatelessWidget {
  const _StageDots({required this.stage});
  final int stage;

  @override
  Widget build(BuildContext context) {
    final t = ShehnatTokens.of(context);
    return ExcludeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          spacing: 4,
          children: [
            for (var i = 0; i <= 6; i++)
              Expanded(
                child: Container(
                  height: 4,
                  decoration: BoxDecoration(
                    color: i <= stage ? t.primary : t.surfaceSubtle,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
