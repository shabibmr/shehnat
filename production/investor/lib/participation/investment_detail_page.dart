import 'package:shehnat_investor/widgets/term_help.dart';
import 'package:shehnat_investor/features/portfolio/presentation/holding_settlement.dart';
import 'package:shehnat_investor/widgets/investor_hero_art.dart';
import 'package:shehnat_investor/widgets/segmented_tabs.dart';
import 'package:shehnat_investor/widgets/kyc_required.dart';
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
        ReadContext,
        WatchContext;
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_event.dart';
import 'package:go_router/go_router.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/money.dart';
import 'package:shehnat_investor/widgets/investor_feedback.dart';

import 'package:shehnat_investor/features/investor_data/presentation/financial_scope.dart';


import 'shipment_timeline.dart';
import 'data.dart'
    show
        Holding,
        HoldingData,
        ListingProgress;
import 'journey_page.dart';

class InvestmentDetailPage extends StatelessWidget {
  const InvestmentDetailPage({
    super.key,
    required this.listingId,
    this.versionId,
  });
  final String listingId;
  final String? versionId;
  @override
  Widget build(BuildContext c) => JourneyPage(
    id: 'INV-03',
    title: InvestorStrings.of(c).yourContribution,
    refresh: () {
      final scope = c.read<FinancialScope>();
      scope.holding(listingId, versionId: versionId).add(const ReadRequested());
      final holding = scope.holding(listingId, versionId: versionId).state;
      // Without a route version, progress waits for the holding's revision.
      final revision =
          versionId ??
          (holding is ReadReady<HoldingData>
              ? holding.value.holding.versionId
              : null);
      if (versionId != null || holding is ReadReady<HoldingData>) {
        scope
            .progress(listingId, versionId: revision)
            .add(const ReadRequested());
      }
      if (holding is ReadReady<HoldingData>) {
        scope
            .quantities(listingId, versionId: holding.value.holding.versionId)
            .add(const ReadRequested());
        scope.postedReturns.add(const ReadRequested());
        scope.postedReturnsSummary.add(const ReadRequested());
      }
    },
    child: _HoldingDetailTabs(listingId: listingId, versionId: versionId),
  );
}

class _HoldingDetailTabs extends StatefulWidget {
  const _HoldingDetailTabs({required this.listingId, this.versionId});
  final String listingId;
  final String? versionId;

  @override
  State<_HoldingDetailTabs> createState() => _HoldingDetailTabsState();
}

class _HoldingDetailTabsState extends State<_HoldingDetailTabs> {
  int _tab = 0;

  @override
  Widget build(BuildContext c) {
    final copy = InvestorStrings.of(c);
    final listingId = widget.listingId;
    final versionId = widget.versionId;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InvestorReadView(
          bloc: c.watch<FinancialScope>().holding(
            listingId,
            versionId: versionId,
          ),
          hasMore: (value) => value.hasMore,
          builder: (json) {
            final h = json.holding;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _heroCard(c, h),
                sectionGap,
                ShehnatSegmentedTabs(
                  tabs: [
                    (key: const Key('holding-tab-overview'), label: copy.holdingTabOverview),
                    (key: const Key('holding-tab-tracking'), label: copy.holdingTabTracking),
                    (key: const Key('holding-tab-financials'), label: copy.holdingTabFinancials),
                    (key: const Key('holding-tab-payouts'), label: copy.holdingTabPayouts),
                  ],
                  selectedIndex: _tab,
                  onSelected: (index) => setState(() => _tab = index),
                ),
                sectionGap,
                switch (_tab) {
                  1 => _trackingTab(c, listingId, versionId),
                  2 => _financialsTab(c, listingId, versionId),
                  3 => _payoutsTab(c, h),
                  _ => _overviewTab(c, json, listingId),
                },
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _heroCard(BuildContext c, Holding h) {
    final t = ShehnatTokens.of(c);
    final text = Theme.of(c).textTheme;
    final largeText = MediaQuery.textScalerOf(c).scale(16) > 22;
    final art = InvestorHeroArt(
      tradeIllustration(h.name),
      size: 64,
    );
    final title = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 2,
      children: [
        Semantics(
          header: true,
          child: Text(
            h.name,
            style: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
        ),
        DefaultTextStyle.merge(
          style: text.bodySmall?.copyWith(color: t.inkMuted),
          child: _HoldingStage(
            listingId: widget.listingId,
            versionId: h.versionId,
            stage: h.stage,
          ),
        ),
      ],
    );
    final amount = Text(
      usdFromCents(h.contributedCents),
      style: text.headlineSmall?.copyWith(
        fontWeight: FontWeight.w700,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
    return Material(
      color: t.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(ShehnatRadius.card),
        side: BorderSide(color: t.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: largeText
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 10,
                children: [
                  Row(
                    spacing: 12,
                    children: [art, Expanded(child: title)],
                  ),
                  amount,
                ],
              )
            : Row(
                spacing: 12,
                children: [art, Expanded(child: title), amount],
              ),
      ),
    );
  }

  Widget _kpiTile(BuildContext c, String label, String value) {
    final t = ShehnatTokens.of(c);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: t.line),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: ShehnatMetricGroup(
          maxColumns: 1,
          items: [ShehnatDisplayValue(label, value, numeric: true)],
        ),
      ),
    );
  }

  Widget _overviewTab(BuildContext c, HoldingData json, String listingId) {
    final copy = InvestorStrings.of(c);
    final h = json.holding;
    final contributions = json.contributions;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, bounds) {
            final singleColumn =
                bounds.maxWidth < 300 ||
                MediaQuery.textScalerOf(context).scale(16) > 22;
            final contributed = _kpiTile(
              c,
              copy.totalContributed,
              usdFromCents(h.contributedCents),
            );
            final refunded = _kpiTile(
              c,
              copy.recordedRefunds,
              usdFromCents(h.refundedCents),
            );
            final last = _kpiTile(
              c,
              copy.lastContribution,
              formatInstantText(c, h.lastContributionAt),
            );
            if (singleColumn) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 10,
                children: [contributed, refunded, last],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 10,
              children: [
                Row(
                  spacing: 10,
                  children: [
                    Expanded(child: contributed),
                    Expanded(child: refunded),
                  ],
                ),
                last,
              ],
            );
          },
        ),
        TermHelp(title: copy.helpShipmentTitle, body: copy.helpShipmentBody),
        sectionGap,
        ShipmentQuantitiesPanel(listingId: listingId, versionId: h.versionId),
        sectionGap,
        if (json.hasMore)
          ShehnatCallout(message: copy.moreContributionReferencesAreAvailable),
        ShehnatPanel(
          title: copy.yourRecordedContributions,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final row in contributions) ...[
                ShehnatTransactionTile(
                  title: copy.infoContributed,
                  amount: usdFromCents(row.amountCents),
                  timestamp: formatInstantText(c, row.createdAt),
                ),
                const Divider(),
              ],
            ],
          ),
        ),
        sectionGap,
        ShehnatButton(
          label: copy.viewListing,
          onPressed: () => c.push('/shipments/$listingId'),
          variant: ShehnatButtonVariant.secondary,
        ),
      ],
    );
  }

  Widget _trackingTab(BuildContext c, String listingId, String? versionId) {
    final copy = InvestorStrings.of(c);
    final t = ShehnatTokens.of(c);
    return _HoldingRevision(
      listingId: listingId,
      versionId: versionId,
      builder: (revision) => _ProgressSection(
        bloc: c.watch<FinancialScope>().progress(
          listingId,
          versionId: revision,
        ),
        builder: (progress) {
          final schedule = progress.schedule;
          final original =
              progress.originalCycleDays ?? schedule?.originalCycleDays;
          final effective =
              progress.effectiveCycleDays ?? schedule?.effectiveCycleDays;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                copy.currentApprovedListingStage(
                  listingStageName(copy, progress),
                ),
              ),
              sectionGap,
              Material(
                color: t.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(ShehnatRadius.card),
                  side: BorderSide(color: t.line),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 4,
                    children: [
                      ShehnatSectionHeader(title: copy.shipmentSchedule),
                      if (original != null)
                        Text(copy.originalPlannedCycleDays('$original')),
                      if (effective != null)
                        Text(copy.effectivePlannedCycleDays('$effective')),
                      if (original != null &&
                          effective != null &&
                          original != effective)
                        Text(copy.approvedScheduleChange),
                      if (schedule == null)
                        Text(copy.fundingBasedScheduleUnavailableFor)
                      else if (schedule.fundedAt == null)
                        Text(copy.fundingBasedForecastUnavailable)
                      else ...[
                        Text(
                          copy.recordedFundingTime(
                            formatInstantText(c, '${schedule.fundedAt}'),
                          ),
                        ),
                        Text(
                          copy.revisedExpectedShipmentCompletion(
                            formatDateText('${schedule.revisedExpectedAt}'),
                          ),
                        ),
                        if (schedule.late)
                          ShehnatCallout(message: copy.theServerReportsThatThe),
                      ],
                    ],
                  ),
                ),
              ),
              sectionGap,
              if (progress.shipments.isEmpty)
                ShehnatEmptyState(
                  illustration: ShehnatArt.shipment,
                  title: copy.noShipmentProgressRecorded,
                )
              else ...[
                Text(copy.milestonesRecordedOnly),
                sectionGap,
              ],
              for (final shipment in progress.shipments)
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: ShehnatPanel(
                    title: shipment.name,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          copy.shipmentStageLine(
                            '${shipment.number}',
                            shipmentStageName(copy, shipment, shipment.stage),
                          ),
                        ),
                        Text(
                          copy.plannedStartDay('${shipment.plannedStartDays}'),
                        ),
                        Text(copy.recordedMilestones),
                        ShipmentMilestoneTimeline(
                          shipment: shipment,
                          labelForStage: (stage) =>
                              shipmentStageName(copy, shipment, stage),
                          emptyLabel: copy.noMilestones,
                        ),
                        ShipmentCollectionView(collection: shipment.collection),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _financialsTab(BuildContext c, String listingId, String? versionId) {
    final copy = InvestorStrings.of(c);
    return _HoldingRevision(
      listingId: listingId,
      versionId: versionId,
      builder: (revision) => _ProgressSection(
        bloc: c.watch<FinancialScope>().progress(
          listingId,
          versionId: revision,
        ),
        builder: (progress) => ShehnatPanel(
          title: copy.infoOperationalAmounts,
          child: ShehnatMetricGroup(
            minimumCellWidth: 136,
            maxColumns: 2,
            items: [
              ShehnatDisplayValue(
                copy.dealAmount,
                usdFromCents(progress.dealAmountCents),
                numeric: true,
              ),
              ShehnatDisplayValue(
                copy.infoPaidExpenses,
                usdFromCents(progress.paidExpenseCents),
                numeric: true,
              ),
              ShehnatDisplayValue(
                copy.infoReceivedSales,
                usdFromCents(progress.receivedSaleCents),
                numeric: true,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _payoutsTab(BuildContext c, Holding h) {
    final copy = InvestorStrings.of(c);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InvestorCompactPanel(
          title: copy.holdingSettlementTitle,
          child: InvestorReadView(
            quietForKyc: true,
            bloc: c.watch<FinancialScope>().postedReturnsSummary,
            builder: (summary) => InvestorReadView(
              quietForKyc: true,
              bloc: c.watch<FinancialScope>().postedReturns,
              hasMore: (value) => value.hasMore,
              builder: (returns) => HoldingSettlement(
                holding: h,
                summary: summary,
                returns: returns,
              ),
            ),
          ),
        ),
        TermHelp(title: copy.helpRealisedTitle, body: copy.helpRealisedBody),
      ],
    );
  }
}

/// A holding's own record cannot tell a write-off from a sale. At stage 5 the
/// progress is read, and no stage is named until it answers.
class _HoldingStage extends StatelessWidget {
  const _HoldingStage({
    required this.listingId,
    required this.versionId,
    required this.stage,
  });
  final String listingId;
  final String? versionId;
  final int stage;

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    if (stage != 5) return Text(copy.shipmentStage(copy.homeStage(stage)));
    return BlocBuilder<ReadBloc<ListingProgress>, ReadState<ListingProgress>>(
      bloc: context.watch<FinancialScope>().progress(
        listingId,
        versionId: versionId,
      ),
      builder: (context, state) => state is ReadReady<ListingProgress>
          ? Text(copy.shipmentStage(listingStageName(copy, state.value)))
          : const SizedBox.shrink(),
    );
  }
}

/// A KYC refusal is asked for elsewhere on the page, so it leaves no heading.
class _ProgressSection extends StatelessWidget {
  const _ProgressSection({required this.bloc, required this.builder});
  final ReadBloc<ListingProgress> bloc;
  final Widget Function(ListingProgress) builder;

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<ReadBloc<ListingProgress>, ReadState<ListingProgress>>(
        bloc: bloc,
        builder: (context, state) =>
            state is ReadFailed<ListingProgress> &&
                refusedForKyc(context, state.error)
            ? const SizedBox.shrink()
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ShehnatSectionHeader(
                    title: InvestorStrings.of(context).shipmentProgress,
                  ),
                  InvestorReadView(bloc: bloc, builder: builder),
                ],
              ),
      );
}

/// The route's version, else the version of the loaded holding, so progress
/// is never read for a different revision than the one on screen.
class _HoldingRevision extends StatelessWidget {
  const _HoldingRevision({
    required this.listingId,
    required this.versionId,
    required this.builder,
  });
  final String listingId;
  final String? versionId;
  final Widget Function(String? revision) builder;

  @override
  Widget build(BuildContext context) {
    if (versionId != null) return builder(versionId);
    return BlocBuilder<ReadBloc<HoldingData>, ReadState<HoldingData>>(
      bloc: context.watch<FinancialScope>().holding(listingId),
      builder: (context, state) => state is ReadReady<HoldingData>
          ? builder(state.value.holding.versionId)
          : const SizedBox.shrink(),
    );
  }
}
