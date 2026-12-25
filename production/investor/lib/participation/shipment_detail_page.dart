import 'package:shehnat_investor/widgets/keyboard_focus_region.dart';
import 'package:shehnat_investor/widgets/investor_hero_art.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_bloc.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_state.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_state.dart';
import 'package:shehnat_investor/widgets/investor_decorative_motion.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_bloc.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_state.dart';



import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart'
    show
        BlocBuilder,
        BlocProvider,
        ReadContext,
        WatchContext;
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_event.dart';
import 'package:go_router/go_router.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/money.dart';
import 'package:shehnat_investor/widgets/investor_feedback.dart';
import 'package:shehnat_investor/widgets/investor_layout.dart';
import 'package:shehnat_investor/widgets/investor_funding_progress.dart';
import 'package:shehnat_investor/widgets/card_quantities.dart' show shownQuantity;
import 'package:shehnat_investor/widgets/opportunity_card.dart' show SailingShip;

import 'package:shehnat_investor/features/participation/presentation/bloc/investment_calculator_cubit.dart';
import 'package:shehnat_investor/features/participation/presentation/investment_calculator.dart';
import 'package:shehnat_investor/features/investor_data/presentation/financial_scope.dart';


import 'package:shehnat_investor/api/api_client.dart';
import 'data.dart'
    show
        ListingDetail,
        CurrentFundingAllocation,
        HoldingData,
        ListingProgress;
import 'journey_page.dart';

class ShipmentDetailPage extends StatelessWidget {
  const ShipmentDetailPage({super.key, required this.listingId});
  final String listingId;

  static bool _open(ListingDetail d) =>
      d.status == 'live' && BigInt.parse(d.remainingCents) > BigInt.zero;

  static String _fundingReason(ListingDetail d, InvestorStrings copy) =>
      switch (d.status) {
        'live' when BigInt.parse(d.remainingCents) == BigInt.zero => copy.fundingFull,
        'expired' => copy.fundingExpired,
        'cancelled' => copy.fundingCancelled,
        'sold' => copy.fundingSold,
        'completed' || 'funded' => copy.fundingClosed,
        _ => copy.fundingUnavailable,
      };

  @override
  Widget build(BuildContext c) {
    final scope = c.watch<FinancialScope>();
    return BlocProvider(
      key: ValueKey((scope, listingId)),
      create: (_) => InvestmentCalculatorCubit(),
      child: _ShipmentDetailBody(listingId: listingId),
    );
  }
}

class _ShipmentDetailBody extends StatefulWidget {
  const _ShipmentDetailBody({required this.listingId});
  final String listingId;
  @override
  State<_ShipmentDetailBody> createState() => _ShipmentDetailBodyState();
}

class _ShipmentDetailBodyState extends State<_ShipmentDetailBody> {
  bool _holdingKnown = false, _leaving = false;
  String get listingId => widget.listingId;

  /// Someone already invested follows the shipment on its tracking page.
  void _openTracking(BuildContext c, String target) {
    _leaving = true;
    final router = GoRouter.of(c);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // First put the Explore tab back on its list, or coming back to that tab
      // would send the investor straight here again.
      router.go('/shipments');
      WidgetsBinding.instance.addPostFrameCallback((_) => router.go(target));
    });
  }

  void _refresh(BuildContext c) {
    final scope = c.read<FinancialScope>();
    scope.listing(listingId).add(const ReadRequested());
    scope.fundingAllocation(listingId).add(const ReadRequested());
    scope.progress(listingId).add(const ReadRequested());
    scope.holding(listingId).add(const ReadRequested());
    scope.quantities(listingId).add(const ReadRequested());
  }

  @override
  Widget build(BuildContext c) {
    final copy = InvestorStrings.of(c);
    final listing = c.watch<FinancialScope>().listing(listingId);
    // Only an investor in this Listing has a holding. Any other answer leaves
    // the page as it is, with the current plan at the bottom.
    final holding = c.watch<FinancialScope>().holding(listingId);
    return BlocBuilder<ReadBloc<ListingDetail>, ReadState<ListingDetail>>(
      bloc: listing,
      builder: (c, state) => BlocBuilder<
          ReadBloc<HoldingData>, ReadState<HoldingData>>(
      bloc: holding,
      builder: (c, held) {
        // Holding two revisions is refused as one record, but is still invested.
        final invested = held is ReadReady<HoldingData> ||
            (held is ReadFailed<HoldingData> &&
                held.error is ApiException &&
                (held.error as ApiException).code == 'portfolio_version_conflict');
        if (held is! ReadLoading<HoldingData>) _holdingKnown = true;
        // Only from the page in front, on the tab in front.
        if (invested &&
            !_leaving &&
            (ModalRoute.of(c)?.isCurrent ?? true) &&
            TickerMode.valuesOf(c).enabled) {
          _openTracking(
            c,
            held is ReadReady<HoldingData>
                ? holdingLocation(listingId)
                : '/portfolio',
          );
        }
        final ready = _holdingKnown && !invested && state is ReadReady<ListingDetail>
            ? state.value
            : null;
        final auth = c.watch<AuthBloc>();
        final session = auth.state;
        final access = c.watch<AccessBloc>().state;
        final canInvest = session is AuthAuthenticated &&
            auth.isCurrentSession(session.account) &&
            access is AccessReady && access.account.id == session.account.accountId &&
            access.canInvest;
        // On a short screen, such as a phone held sideways, pinned actions
        // leave no room for the details, so they scroll with the page.
        final short = MediaQuery.sizeOf(c).height < 500;
        return Scaffold(
          key: const Key('screen-SHP-03'),
          appBar: AppBar(
            title: Semantics(
              header: true,
              child: Text(copy.opportunityDetails),
            ),
          ),
          // Two focus regions, or Tab jumps between the page and the buttons.
          body: KeyboardFocusRegion(child: RefreshIndicator(
            onRefresh: () async => _refresh(c),
            child: InvestorContent(
              storageKey: const ValueKey('SHP-03'),
              layout: InvestorPageLayout.detail,
              child: InvestorReadView(
                bloc: listing,
                builder: (d) => !_holdingKnown
                    ? const InvestorLoading()
                    : invested
                    ? const SizedBox.shrink()
                    : _opportunity(c, d, canInvest: canInvest, short: short),
              ),
            ),
          )),
          bottomNavigationBar: ready == null || short
              ? null
              : KeyboardFocusRegion(child: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    child: Center(
                      heightFactor: 1,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 480),
                        child: SizedBox(
                          width: double.infinity,
                          child: _actions(c, ready, canInvest),
                        ),
                      ),
                    ),
                  ),
                )),
        );
      },
      ),
    );
  }

  Widget _actions(BuildContext c, ListingDetail ready, bool canInvest) {
    final copy = InvestorStrings.of(c);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
      if (!ShipmentDetailPage._open(ready))
        Text(ShipmentDetailPage._fundingReason(ready, copy),
            textAlign: TextAlign.center),
      ShehnatButton(
    label: canInvest || !ShipmentDetailPage._open(ready)
        ? copy.invest : copy.investmentReviewOnly,
    onPressed: ShipmentDetailPage._open(ready)
        ? () {
            final funding = c
                .read<FinancialScope>()
                .fundingAllocation(listingId)
                .state;
            final draft =
                funding
                    is ReadReady<
                      CurrentFundingAllocation
                    >
                ? c
                      .read<InvestmentCalculatorCubit>()
                      .draftFor(ready, funding.value)
                : null;
            c.push(
              '/shipments/$listingId/invest',
              extra: draft,
            );
          }
        : null,
      ),
      ],
    );
  }

  /// The facts needed to decide, and the calculator, in one screenful.
  Widget _opportunity(
    BuildContext c,
    ListingDetail d, {
    required bool canInvest,
    required bool short,
  }) {
    final copy = InvestorStrings.of(c);
    const gap = SizedBox(height: ShehnatSpace.space1);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _OpportunityOverview(d),
        if (short) ...[gap, _actions(c, d, canInvest)],
        if (ShipmentDetailPage._open(d) && !canInvest) ...[
          gap,
          InvestorNotice(message: copy.investmentReviewOnlyHint),
        ],
        _OverdueWarning(listingId: listingId),
        const Divider(height: ShehnatSpace.space1),
        if (ShipmentDetailPage._open(d))
          InvestorReadView(
            bloc: c.watch<FinancialScope>().fundingAllocation(listingId),
            builder: (allocation) => InvestmentCalculator(
              key: ValueKey(d.listing.id),
              detail: d,
              funding: allocation,
            ),
          ),
        Material(
          type: MaterialType.transparency,
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            minTileHeight: 48,
            minVerticalPadding: 0,
            title: Text(copy.moreDetails),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => c.push('/shipments/$listingId/details'),
          ),
        ),
        const Divider(height: 1),
        const _RiskWarning(),
      ],
    );
  }
}

/// The short warning stays on the page; the full text is one tap away.
class _RiskWarning extends StatelessWidget {
  const _RiskWarning();

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    return Row(
      children: [
        Icon(Icons.warning_amber_outlined,
            semanticLabel: copy.understandTheRisk),
        const SizedBox(width: ShehnatSpace.space1),
        Expanded(child: Text(copy.capitalAtRiskShort)),
        IconButton(
          tooltip: copy.understandTheRisk,
          icon: const Icon(Icons.help_outline),
          onPressed: () => showDialog<void>(
            context: context,
            builder: (dialog) => AlertDialog(
              scrollable: true,
              title: Text(copy.understandTheRisk),
              content: Text(
                '${copy.expectedFiguresAreProjectionsNot} '
                '${copy.projectedSaleProceedsAreFor}',
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The one screenful that says what this is and how far funding has got.
class _OpportunityOverview extends StatelessWidget {
  const _OpportunityOverview(this.d);
  final ListingDetail d;

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    final text = Theme.of(context).textTheme;
    final eta = d.listing.daysToStart(DateTime.now());
    return Column(
      key: const Key('opportunity-overview'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            InvestorDecorativeMotion(
              key: ValueKey(d.listing.id),
              child: InvestorHeroArt(
                tradeIllustration(d.listing.name),
                key: const Key('opportunity-detail-art'),
                size: 48,
              ),
            ),
            const SizedBox(width: ShehnatSpace.space2),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    header: true,
                    child: Text(d.listing.name, style: text.titleLarge),
                  ),
                  Text('${d.origin} → ${d.destination}',
                      style: text.bodyMedium),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: ShehnatSpace.space1 / 2),
        MergeSemantics(
          child: Wrap(
            spacing: ShehnatSpace.space1,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text('${shownQuantity(d.listing.investorProfitPct)}%',
                  style: text.headlineMedium
                      ?.copyWith(fontWeight: FontWeight.w700)),
              Text(copy.overviewProfitShare, style: text.bodyMedium),
            ],
          ),
        ),
        const SizedBox(height: ShehnatSpace.space1 / 2),
        ShehnatFundingProgress(
          basisPoints: fundingBasisPoints(
            d.raisedCents, d.listing.fundingTargetCents,
          ),
          marker: const SailingShip(),
          label: copy.fundingProgressRoundedDown,
          unavailableLabel: copy.fundingProgressUnavailable,
        ),
        Text(copy.fundedOfTotal(
          usdFromCents(d.raisedCents),
          usdFromCents(d.listing.fundingTargetCents),
        )),
        Wrap(
          children: [
            Text('${copy.overviewMinimum} '
                '${usdFromCents(d.listing.minimumInvestmentCents)}'),
            const Text(' · '),
            Text('${copy.overviewCycle} '
                '${copy.demoCycleDays(d.listing.cycleDays)}'),
            if (eta != null) ...[
              const Text(' · '),
              Text(
                copy.tradeStartEta(eta),
                semanticsLabel: copy.tradeStartsIn(eta),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

/// Nothing unless the shipment is overdue, or that cannot be read.
class _OverdueWarning extends StatelessWidget {
  const _OverdueWarning({required this.listingId});
  final String listingId;

  @override
  Widget build(BuildContext context) {
    final progress = context.watch<FinancialScope>().progress(listingId);
    return BlocBuilder<ReadBloc<ListingProgress>, ReadState<ListingProgress>>(
      bloc: progress,
      builder: (context, state) => state is ReadLoading<ListingProgress>
          ? const SizedBox.shrink()
          : InvestorReadView(
              bloc: progress,
              builder: (progress) {
                final schedule = progress.schedule;
                if (schedule == null ||
                    schedule.fundedAt == null ||
                    !schedule.late) {
                  return const SizedBox.shrink();
                }
                return Padding(
                  padding: const EdgeInsets.only(top: ShehnatSpace.space1),
                  child: ShehnatCallout(
                    message: InvestorStrings.of(context)
                        .theServerReportsTheOperational,
                  ),
                );
              },
            ),
    );
  }
}
