import 'package:shehnat_investor/widgets/keyboard_focus_region.dart';
import 'package:shehnat_investor/widgets/investor_hero_art.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_bloc.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_state.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_state.dart';
import 'package:shehnat_investor/widgets/investor_decorative_motion.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/l10n/information_strings.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_bloc.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_state.dart';


import 'package:shehnat_investor/l10n/instant_format.dart';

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
import 'shipment_timeline.dart';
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

class _ShipmentDetailBody extends StatelessWidget {
  const _ShipmentDetailBody({required this.listingId});
  final String listingId;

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
        final ready = state is ReadReady<ListingDetail> ? state.value : null;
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
                builder: (d) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _OpportunityOverview(d),
                    if (short) ...[sectionGap, _actions(c, d, canInvest)],
                    if (ShipmentDetailPage._open(d) && !canInvest) ...[
                      sectionGap,
                      InvestorNotice(message: copy.investmentReviewOnlyHint),
                    ],
                    _ShipmentTracking(
                      listingId: listingId,
                      invested: invested,
                    ),
                    sectionGap,
                    _details(c, d),
                  ],
                ),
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

  Widget _details(BuildContext c, ListingDetail d) {
    final copy = InvestorStrings.of(c);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ShehnatSectionHeader(title: copy.wholeShipment),
        ShehnatMetricGroup(
          inline: true,
          items: [
            _money(InvestorStrings().infoExpectedProceeds, d.listing.expectedSaleCents),
            _money(
              InvestorStrings().infoExpectedMargin,
              (BigInt.parse(d.listing.expectedSaleCents) -
                      BigInt.parse(d.listing.fundingTargetCents))
                  .toString(),
            ),
          ],
        ),
        InvestorReadView(
          bloc: c.watch<FinancialScope>().fundingAllocation(listingId),
          builder: (allocation) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Divider(height: 1),
              ShehnatMetricGroup(
                inline: true,
                items: [
                  if (allocation.depositWaived)
                    _money(
                      InvestorStrings().infoTreasuryStandIn,
                      allocation.treasuryStandInCents!,
                    )
                  else
                    _money(
                      copy.brokerDepositShare(shownQuantity(d.listing.managerCapitalPct)),
                      allocation.progress.managerDepositCents,
                    ),
                ],
              ),
              if (allocation.depositWaived)
                Text(copy.brokerDepositRequirementWaived),
            ],
          ),
        ),
        if (d.listing.shareholder.isShareholderListing)
          ShareholderTerms(d.listing.shareholder),
        sectionGap,
        ShehnatSectionHeader(title: copy.goods),
        InvestorReadView(
          bloc: c.watch<FinancialScope>().quantities(listingId),
          builder: QuantityLines.new,
        ),
        sectionGap,
        const _RiskWarning(),
        if (ShipmentDetailPage._open(d)) ...[
          sectionGap,
          InvestorReadView(
            bloc: c.watch<FinancialScope>().fundingAllocation(listingId),
            builder: (allocation) => InvestmentCalculator(
              key: ValueKey(d.listing.id),
              detail: d,
              funding: allocation,
            ),
          ),
        ],
        if (d.listingNumber case final reference?) ...[
          sectionGap,
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: SelectableText(
              copy.listingReference(reference),
              style: Theme.of(c).textTheme.bodySmall,
            ),
          ),
        ],
      ],
    );
  }

  ShehnatDisplayValue _money(String label, String cents) =>
      ShehnatDisplayValue(label, usdFromCents(cents), numeric: true);
}

/// The short warning stays on the page; the full text is one tap away.
class _RiskWarning extends StatelessWidget {
  const _RiskWarning();

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: ShehnatCallout(
            lead: copy.understandTheRisk,
            tone: ShehnatCalloutTone.attention,
            message: copy.capitalAtRiskShort,
          ),
        ),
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
        Center(
          child: InvestorDecorativeMotion(
            key: ValueKey(d.listing.id),
            child: InvestorHeroArt(
              tradeIllustration(d.listing.name),
              key: const Key('opportunity-detail-art'),
              size: 144,
            ),
          ),
        ),
        Semantics(
          header: true,
          child: Text(d.listing.name, style: text.headlineSmall),
        ),
        Text('${d.origin} → ${d.destination}', style: text.bodyMedium),
        const SizedBox(height: ShehnatSpace.space3),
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
        const SizedBox(height: ShehnatSpace.space1),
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
        const SizedBox(height: ShehnatSpace.space2),
        Text('${copy.overviewMinimum} '
            '${usdFromCents(d.listing.minimumInvestmentCents)}'),
        Wrap(
          children: [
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

/// Where the shipment is now. Someone invested can open the whole record;
/// anyone else sees only what needs attention: overdue or unreadable.
class _ShipmentTracking extends StatelessWidget {
  const _ShipmentTracking({required this.listingId, required this.invested});
  final String listingId;
  final bool invested;

  @override
  Widget build(BuildContext context) {
    final progress = context.watch<FinancialScope>().progress(listingId);
    return BlocBuilder<ReadBloc<ListingProgress>, ReadState<ListingProgress>>(
      bloc: progress,
      builder: (context, state) {
        if (!invested && state is ReadLoading<ListingProgress>) {
          return const SizedBox.shrink();
        }
        return InvestorReadView(
          bloc: progress,
          builder: (progress) {
            final copy = InvestorStrings.of(context);
            final schedule = progress.schedule;
            final late = schedule != null &&
                schedule.fundedAt != null &&
                schedule.late;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (invested) ...[
                  sectionGap,
                  Material(
                    type: MaterialType.transparency,
                    child: ExpansionTile(
                      key: const PageStorageKey('shipment-tracking'),
                      tilePadding: EdgeInsets.zero,
                      expandedCrossAxisAlignment: CrossAxisAlignment.start,
                      title: Text(copy.shipmentTracking),
                      subtitle: Text(listingStageName(copy, progress)),
                      children: _record(context, progress),
                    ),
                  ),
                ],
                if (late) ...[
                  sectionGap,
                  ShehnatCallout(message: copy.theServerReportsTheOperational),
                ],
              ],
            );
          },
        );
      },
    );
  }

  List<Widget> _record(BuildContext context, ListingProgress progress) {
    final copy = InvestorStrings.of(context);
    final schedule = progress.schedule;
    final original =
        progress.originalCycleDays ?? schedule?.originalCycleDays;
    final effective =
        progress.effectiveCycleDays ?? schedule?.effectiveCycleDays;
    return [
      ShehnatMetricGroup(
        inline: true,
        items: [
          for (final (label, cents) in [
            (InvestorStrings().infoExpectedCost, progress.expectedCostCents),
            (InvestorStrings().infoPaidExpenses, progress.paidExpenseCents),
            (InvestorStrings().infoReceivedSales, progress.receivedSaleCents),
          ])
            if (cents != '0')
              ShehnatDisplayValue(label, usdFromCents(cents), numeric: true),
        ],
      ),
      if (original != null)
        Text(copy.originalPlannedCycleDays2(original.toString())),
      if (effective != null)
        Text(copy.effectivePlannedCycleDays2(effective.toString())),
      if (schedule == null || schedule.fundedAt == null)
        Text(copy.fundingBasedShipmentForecastUnavailable)
      else ...[
        Text(
          copy.recordedFundingTime2(
            formatInstantText(context, '${schedule.fundedAt}'),
          ),
        ),
        Text(
          copy.expectedOperationalCompletion(
            formatDateText('${schedule.revisedExpectedAt}'),
          ),
        ),
      ],
      if (progress.shipments.isEmpty) Text(copy.noShipmentMilestonesReturned),
      for (final shipment in progress.shipments)
        Padding(
          padding: const EdgeInsets.only(top: ShehnatSpace.space2),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ShehnatSectionHeader(
                title: shipment.name.trim().isEmpty
                    ? copy.shipmentTitle(shipment.number)
                    : shipment.name,
              ),
              Text(
                copy.shipmentStage2(
                  '${shipment.number}',
                  shipmentStageName(copy, shipment, shipment.stage),
                ),
              ),
              Text(copy.plannedStartDay2('${shipment.plannedStartDays}')),
              ShipmentMilestoneTimeline(
                shipment: shipment,
                labelForStage: (stage) =>
                    shipmentStageName(copy, shipment, stage),
                emptyLabel: copy.noRecordedMilestonesForThis,
              ),
              ShipmentCollectionView(
                collection: shipment.collection,
                hideZero: true,
              ),
            ],
          ),
        ),
    ];
  }
}
