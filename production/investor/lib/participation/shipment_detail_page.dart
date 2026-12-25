import 'package:shehnat_investor/widgets/keyboard_focus_region.dart';
import 'package:shehnat_investor/widgets/investor_hero_art.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_bloc.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_state.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_state.dart';
import 'package:shehnat_investor/widgets/investor_decorative_motion.dart';
import 'package:shehnat_investor/widgets/investor_art_panel.dart';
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

import 'package:shehnat_investor/features/participation/presentation/bloc/investment_calculator_cubit.dart';
import 'package:shehnat_investor/features/participation/presentation/investment_calculator.dart';
import 'package:shehnat_investor/features/investor_data/presentation/financial_scope.dart';


import 'package:shehnat_investor/api/api_client.dart';
import 'shipment_timeline.dart';
import 'data.dart'
    show
        ListingDetail,
        CurrentFundingAllocation,
        HoldingData;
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
  final _calculatorAnchor = GlobalKey();
  String get listingId => widget.listingId;

  void _openCalculator() {
    final target = _calculatorAnchor.currentContext;
    if (target == null || !target.mounted) return;
    Scrollable.ensureVisible(
      target,
      alignment: 0,
      duration: Duration.zero,
    );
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
            actions: [
              IconButton(
                tooltip: copy.refresh,
                onPressed: () {
                  final scope = c.read<FinancialScope>();
                  scope.listing(listingId).add(const ReadRequested());
                  scope.fundingAllocation(listingId).add(const ReadRequested());
                  scope.progress(listingId).add(const ReadRequested());
                  scope.holding(listingId).add(const ReadRequested());
                  scope.quantities(listingId).add(const ReadRequested());
                },
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          // Two focus regions, or Tab jumps between the page and the buttons.
          body: KeyboardFocusRegion(child: InvestorContent(
            storageKey: const ValueKey('SHP-03'),
            layout: InvestorPageLayout.detail,
            child: InvestorReadView(
              bloc: listing,
              builder: (d) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _OpportunityOverview(d),
                  if (invested) ...[
                    sectionGap,
                    _CurrentOpportunityPlan(
                      listingId: listingId,
                      title: copy.shipmentTracking,
                    ),
                  ],
                  if (short) ...[sectionGap, _actions(c, d, canInvest)],
                  if (ShipmentDetailPage._open(d) && !canInvest) ...[
                    sectionGap,
                    InvestorNotice(message: copy.investmentReviewOnlyHint),
                  ],
                  sectionGap,
                  _details(c, d, invested: invested),
                ],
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
      if (ShipmentDetailPage._open(ready)) ...[
        ShehnatButton(
          key: const Key('open-investment-calculator'),
          label: copy.calculatePossibleReturn,
          onPressed: _openCalculator,
          variant: ShehnatButtonVariant.secondary,
        ),
        const SizedBox(height: ShehnatSpace.space1),
      ] else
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

  Widget _details(BuildContext c, ListingDetail d, {required bool invested}) {
    final copy = InvestorStrings.of(c);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InvestorCompactPanel(
          title: copy.participationTerms,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ShehnatMetricGroup(
                minimumCellWidth: 136,
                maxColumns: 2,
                items: [
                  _money(
                    InvestorStrings().infoExpectedProceeds,
                    d.listing.expectedSaleCents,
                  ),
                  _money(
                    InvestorStrings().infoExpectedMargin,
                    (BigInt.parse(d.listing.expectedSaleCents) -
                            BigInt.parse(d.listing.fundingTargetCents))
                        .toString(),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(InvestorStrings().expectedSaleMinusExpectedCost),
              if (!d.listing.shareholder.depositWaived)
                Text(copy.dealBrokerDepositOfThe(d.listing.managerCapitalPct)),
              if (d.listing.shareholder.isShareholderListing)
                ShareholderTerms(d.listing.shareholder),
            ],
          ),
        ),
        sectionGap,
        InvestorCompactPanel(
          title: copy.fundingOverview,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ShehnatMetricGroup(
                minimumCellWidth: 136,
                maxColumns: 2,
                items: [
                  _money(copy.fundingTarget, d.listing.fundingTargetCents),
                  _money(copy.fundsRaised, d.raisedCents),
                ],
              ),
              InvestorReadView(
                bloc: c.watch<FinancialScope>().fundingAllocation(listingId),
                builder: (allocation) => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ShehnatMetricGroup(
                      minimumCellWidth: 136,
                      maxColumns: 2,
                      items: [
                        if (allocation.depositWaived)
                          _money(
                            InvestorStrings().infoTreasuryStandIn,
                            allocation.treasuryStandInCents!,
                          )
                        else
                          _money(
                            InvestorStrings().infoBrokerDeposit,
                            allocation.progress.managerDepositCents,
                          ),
                      ],
                    ),
                    if (allocation.depositWaived)
                      Text(InvestorStrings().brokerDepositRequirementWaived),
                  ],
                ),
              ),
            ],
          ),
        ),
        sectionGap,
        ShipmentQuantitiesPanel(listingId: listingId),
        sectionGap,
        ShehnatCallout(
          lead: copy.understandTheRisk,
          tone: ShehnatCalloutTone.attention,
          message:
              '${copy.expectedFiguresAreProjectionsNot} '
              '${InvestorStrings().projectedSaleProceedsAreFor}',
        ),
        if (ShipmentDetailPage._open(d)) ...[
          sectionGap,
          InvestorReadView(
            key: _calculatorAnchor,
            bloc: c.watch<FinancialScope>().fundingAllocation(listingId),
            builder: (allocation) => InvestmentCalculator(
              key: ValueKey(d.listing.id),
              detail: d,
              funding: allocation,
            ),
          ),
        ],
        if (!invested) ...[
          sectionGap,
          _CurrentOpportunityPlan(
            listingId: listingId,
            title: InvestorStrings().currentOperationalShipmentPlan,
          ),
        ],
        sectionGap,
        if (d.listingNumber case final reference?) ...[
          sectionGap,
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: SelectableText(
              InvestorStrings().listingReference(reference),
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

/// Main opportunity facts share the same scroll as the detailed terms. This
/// avoids a nested scroll region on compact or large-text displays.
class _OpportunityOverview extends StatelessWidget {
  const _OpportunityOverview(this.d);
  final ListingDetail d;

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    final text = Theme.of(context).textTheme;
    return InvestorCompactPanel(
      key: const Key('opportunity-overview'),
      child: Column(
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
            const SizedBox(height: ShehnatSpace.space1),
            Text(
              ShipmentDetailPage._open(d)
                  ? copy.homeStage(0)
                  : ShipmentDetailPage._fundingReason(d, copy),
              style: text.labelLarge,
            ),
            const SizedBox(height: ShehnatSpace.space2),
            ShehnatMetricGroup(
              minimumCellWidth: 136,
              maxColumns: 2,
              items: [
                ShehnatDisplayValue(
                  copy.overviewMinimum,
                  usdFromCents(d.listing.minimumInvestmentCents),
                  numeric: true,
                ),
                ShehnatDisplayValue(
                  copy.overviewCycle,
                  copy.demoCycleDays(d.listing.cycleDays),
                ),
              ],
            ),
            Text(
              copy.plannedCycleDaysAfterFull('${d.listing.cycleDays}'),
              style: text.bodySmall,
            ),
            const SizedBox(height: ShehnatSpace.space2),
            ShehnatFundingProgress(
              basisPoints: fundingBasisPoints(
                d.raisedCents, d.listing.fundingTargetCents,
              ),
              label: copy.fundingProgressRoundedDown,
              unavailableLabel: copy.fundingProgressUnavailable,
            ),
            const SizedBox(height: ShehnatSpace.space1),
            ShehnatMetricGroup(
              minimumCellWidth: 136,
              maxColumns: 2,
              items: [
                ShehnatDisplayValue(
                  copy.dealAmount,
                  usdFromCents(d.listing.dealAmountCents),
                  numeric: true,
                ),
                ShehnatDisplayValue(
                  copy.overviewRemaining,
                  usdFromCents(d.remainingCents),
                  numeric: true,
                ),
                ShehnatDisplayValue(
                  copy.overviewProfitShare,
                  '${d.listing.investorProfitPct}%',
                  numeric: true,
                ),
              ],
            ),
          ],
      ),
    );
  }
}

/// Independent current operational projection, not a pinned investment review.
class _CurrentOpportunityPlan extends StatelessWidget {
  const _CurrentOpportunityPlan({
    required this.listingId,
    required this.title,
  });
  final String listingId, title;

  @override
  Widget build(BuildContext context) => InvestorCompactPanel(
    title: title,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InvestorReadView(
          bloc: context.watch<FinancialScope>().progress(listingId),
          builder: (progress) {
            final schedule = progress.schedule;
            final original =
                progress.originalCycleDays ?? schedule?.originalCycleDays;
            final effective =
                progress.effectiveCycleDays ?? schedule?.effectiveCycleDays;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  InvestorStrings().currentOperationalStage(
                    listingStageName(InvestorStrings.of(context), progress),
                  ),
                ),
                ShehnatMetricGroup(
                  minimumCellWidth: 136,
                  items: [
                    ShehnatDisplayValue(
                      InvestorStrings().infoExpectedCost,
                      usdFromCents(progress.expectedCostCents),
                      numeric: true,
                    ),
                  ],
                ),
                const Divider(),
                ShehnatMetricGroup(
                  minimumCellWidth: 136,
                  maxColumns: 2,
                  items: [
                    ShehnatDisplayValue(
                      InvestorStrings().infoPaidExpenses,
                      usdFromCents(progress.paidExpenseCents),
                      numeric: true,
                    ),
                    ShehnatDisplayValue(
                      InvestorStrings().infoReceivedSales,
                      usdFromCents(progress.receivedSaleCents),
                      numeric: true,
                    ),
                  ],
                ),
                if (original != null)
                  Text(
                    InvestorStrings().originalPlannedCycleDays2(
                      original.toString(),
                    ),
                  ),
                if (effective != null)
                  Text(
                    InvestorStrings().effectivePlannedCycleDays2(
                      effective.toString(),
                    ),
                  ),
                if (schedule == null || schedule.fundedAt == null)
                  Text(
                    InvestorStrings().fundingBasedShipmentForecastUnavailable,
                  )
                else ...[
                  Text(
                    InvestorStrings().recordedFundingTime2(
                      formatInstantText(context, '${schedule.fundedAt}'),
                    ),
                  ),
                  Text(
                    InvestorStrings().expectedOperationalCompletion(
                      formatDateText('${schedule.revisedExpectedAt}'),
                    ),
                  ),
                  if (schedule.late)
                    ShehnatCallout(
                      message: InvestorStrings().theServerReportsTheOperational,
                    ),
                ],
                if (progress.shipments.isEmpty)
                  Text(InvestorStrings().noShipmentMilestonesReturned),
                for (final shipment in progress.shipments)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ShehnatSectionHeader(
                          title: shipment.name.trim().isEmpty
                              ? InvestorStrings.of(context)
                                    .shipmentTitle(shipment.number)
                              : shipment.name,
                        ),
                        Text(
                          InvestorStrings().shipmentStage2(
                            '${shipment.number}',
                            shipmentStageName(
                              InvestorStrings.of(context),
                              shipment,
                              shipment.stage,
                            ),
                          ),
                        ),
                        Text(
                          InvestorStrings().plannedStartDay2(
                            '${shipment.plannedStartDays}',
                          ),
                        ),
                        ShipmentMilestoneTimeline(
                          shipment: shipment,
                          labelForStage: (stage) => shipmentStageName(
                            InvestorStrings.of(context),
                            shipment,
                            stage,
                          ),
                          emptyLabel:
                              InvestorStrings().noRecordedMilestonesForThis,
                        ),
                        ShipmentCollectionView(collection: shipment.collection),
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    ),
  );
}
