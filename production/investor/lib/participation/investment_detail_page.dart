import 'package:shehnat_investor/widgets/term_help.dart';
import 'package:shehnat_investor/features/portfolio/presentation/holding_settlement.dart';
import 'package:shehnat_investor/widgets/investor_hero_art.dart';
import 'package:shehnat_investor/widgets/segmented_tabs.dart';
import 'package:shehnat_investor/widgets/shared.dart';
import 'package:shehnat_investor/widgets/kyc_required.dart';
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


import 'package:shehnat_investor/features/participation/domain/investment_projection.dart'
    show formatMillionthsPercent;
import 'opportunity_stage_timeline.dart';
import 'shipment_timeline.dart';
import 'data.dart'
    show
        Holding,
        HoldingData,
        ListingDetail,
        ListingProgress,
        ListingQuantities;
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
      scope.listing(listingId).add(const ReadRequested());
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
                  2 => _financialsTab(c, h, listingId, versionId),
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

  Widget _overviewTab(BuildContext c, HoldingData json, String listingId) {
    final copy = InvestorStrings.of(c);
    final h = json.holding;
    final contributions = json.contributions;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _HoldingFacts(listingId: listingId, holding: h),
        TermHelp(title: copy.helpShipmentTitle, body: copy.helpShipmentBody),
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
          onPressed: () => c.push('/opportunities/$listingId'),
          variant: ShehnatButtonVariant.secondary,
        ),
      ],
    );
  }

  Widget _trackingTab(BuildContext c, String listingId, String? versionId) {
    final copy = InvestorStrings.of(c);
    final t = ShehnatTokens.of(c);
    final text = Theme.of(c).textTheme;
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
            spacing: ShehnatSpace.space2,
            children: [
              Material(
                color: t.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(ShehnatRadius.card),
                  side: BorderSide(color: t.line),
                ),
                clipBehavior: Clip.antiAlias,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: ShehnatSpace.space1,
                    children: [
                      Row(
                        spacing: 12,
                        children: [
                          const InvestorHeroArt(
                            InvestorIllustration.tracking,
                            size: 48,
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              spacing: 6,
                              children: [
                                Text(
                                  copy.currentApprovedListingStage(
                                    listingStageName(copy, progress),
                                  ),
                                  style: text.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                if (progress.stage >= 0 && progress.stage <= 6)
                                  ExcludeSemantics(
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(4),
                                      child: LinearProgressIndicator(
                                        value: progress.stage / 6,
                                        minHeight: 6,
                                        backgroundColor: t.surfaceSubtle,
                                        valueColor: AlwaysStoppedAnimation(
                                          t.primary,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      Divider(height: 16, color: t.line),
                      ShehnatSectionHeader(title: copy.shipmentSchedule),
                      if (original != null)
                        _scheduleRow(
                          c,
                          Icons.schedule_outlined,
                          copy.originalPlannedCycleDays('$original'),
                        ),
                      if (effective != null)
                        _scheduleRow(
                          c,
                          Icons.event_repeat_outlined,
                          copy.effectivePlannedCycleDays('$effective'),
                        ),
                      if (original != null &&
                          effective != null &&
                          original != effective)
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: t.surfaceSubtle,
                            borderRadius: BorderRadius.circular(
                              ShehnatRadius.control,
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            child: Text(
                              copy.approvedScheduleChange,
                              style: text.bodySmall?.copyWith(
                                color: t.ink,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      if (schedule == null)
                        Text(
                          copy.fundingBasedScheduleUnavailableFor,
                          style: text.bodySmall?.copyWith(color: t.inkMuted),
                        )
                      else if (schedule.fundedAt == null)
                        Text(
                          copy.fundingBasedForecastUnavailable,
                          style: text.bodySmall?.copyWith(color: t.inkMuted),
                        )
                      else ...[
                        _scheduleRow(
                          c,
                          Icons.calendar_today_outlined,
                          copy.recordedFundingTime(
                            formatInstantText(c, '${schedule.fundedAt}'),
                          ),
                        ),
                        _scheduleRow(
                          c,
                          Icons.flag_outlined,
                          copy.revisedExpectedShipmentCompletion(
                            formatDateText('${schedule.revisedExpectedAt}'),
                          ),
                        ),
                        if (schedule.late)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: ShehnatCallout(
                              tone: ShehnatCalloutTone.attention,
                              message: copy.theServerReportsThatThe,
                            ),
                          ),
                      ],
                    ],
                  ),
                ),
              ),
              if (progress.shipments.isEmpty)
                Material(
                  color: t.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(ShehnatRadius.card),
                    side: BorderSide(color: t.line),
                  ),
                  child: ShehnatEmptyState(
                    illustration: ShehnatArt.shipment,
                    title: copy.noShipmentProgressRecorded,
                  ),
                )
              else
                Text(
                  copy.milestonesRecordedOnly,
                  style: text.bodySmall?.copyWith(color: t.inkMuted),
                ),
              for (final shipment in progress.shipments)
                Material(
                  color: t.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(ShehnatRadius.panel),
                    side: BorderSide(color: t.line),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: ShehnatSpace.space1,
                      children: [
                        Text(
                          shipment.name,
                          style: text.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            DecoratedBox(
                              decoration: BoxDecoration(
                                color: t.surfaceSubtle,
                                borderRadius: BorderRadius.circular(
                                  ShehnatRadius.control,
                                ),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                child: Text(
                                  copy.shipmentStageLine(
                                    '${shipment.number}',
                                    shipmentStageName(
                                      copy,
                                      shipment,
                                      shipment.stage,
                                    ),
                                  ),
                                  style: text.labelMedium?.copyWith(
                                    color: t.ink,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                            Text(
                              copy.plannedStartDay(
                                '${shipment.plannedStartDays}',
                              ),
                              style: text.bodySmall?.copyWith(
                                color: t.inkMuted,
                              ),
                            ),
                          ],
                        ),
                        Divider(height: 12, color: t.line),
                        Text(
                          copy.recordedMilestones,
                          style: text.labelLarge?.copyWith(color: t.inkMuted),
                        ),
                        ShipmentMilestoneTimeline(
                          shipment: shipment,
                          labelForStage: (stage) =>
                              shipmentStageName(copy, shipment, stage),
                          emptyLabel: copy.noMilestones,
                        ),
                        Divider(height: 12, color: t.line),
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

  Widget _scheduleRow(BuildContext c, IconData icon, String label) {
    final t = ShehnatTokens.of(c);
    final text = Theme.of(c).textTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, size: 16, color: t.inkMuted),
        ),
        Expanded(
          child: Text(
            label,
            style: text.bodySmall?.copyWith(
              color: t.ink,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }

  Widget _financialsTab(
    BuildContext c,
    Holding h,
    String listingId,
    String? versionId,
  ) {
    final copy = InvestorStrings.of(c);
    final t = ShehnatTokens.of(c);
    final text = Theme.of(c).textTheme;
    final positionCard = Material(
      color: t.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(ShehnatRadius.card),
        side: BorderSide(color: t.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: ShehnatSpace.space1,
          children: [
            Row(
              spacing: 10,
              children: [
                const ShehnatIllustration(ShehnatArt.wallet, size: 32),
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      copy.yourContributionRecords,
                      style: text.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            Divider(height: 8, color: t.line),
            _plainLedgerRow(
              c,
              copy.totalContributed,
              usdFromCents(h.contributedCents),
            ),
            if (h.refundedCents != '0')
              _plainLedgerRow(
                c,
                copy.recordedRefunds,
                usdFromCents(h.refundedCents),
              ),
          ],
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: ShehnatSpace.space2,
      children: [
        positionCard,
        _HoldingRevision(
          listingId: listingId,
          versionId: versionId,
          builder: (revision) {
            final bloc = c.watch<FinancialScope>().progress(
              listingId,
              versionId: revision,
            );
            return BlocBuilder<
              ReadBloc<ListingProgress>,
              ReadState<ListingProgress>
            >(
              bloc: bloc,
              builder: (context, state) =>
                  state is ReadFailed<ListingProgress> &&
                      refusedForKyc(context, state.error)
                  ? const SizedBox.shrink()
                  : InvestorReadView(
                      bloc: bloc,
                      builder: (progress) => Material(
                        color: t.surface,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(
                            ShehnatRadius.panel,
                          ),
                          side: BorderSide(color: t.line),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            spacing: ShehnatSpace.space1,
                            children: [
                              Row(
                                spacing: 10,
                                children: [
                                  const ShehnatIllustration(
                                    ShehnatArt.container,
                                    size: 36,
                                  ),
                                  Expanded(
                                    child: Semantics(
                                      header: true,
                                      child: Text(
                                        copy.infoOperationalAmounts,
                                        style: text.titleMedium?.copyWith(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              Divider(height: 8, color: t.line),
                              ShehnatMetricGroup(
                                inline: true,
                                items: [
                                  ShehnatDisplayValue(
                                    copy.dealAmount,
                                    usdFromCents(progress.dealAmountCents),
                                    numeric: true,
                                  ),
                                  ShehnatDisplayValue(
                                    copy.infoExpectedSale,
                                    usdFromCents(progress.expectedSaleCents),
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
                            ],
                          ),
                        ),
                      ),
                    ),
            );
          },
        ),
      ],
    );
  }

  Widget _plainLedgerRow(BuildContext c, String label, String value) {
    final t = ShehnatTokens.of(c);
    final text = Theme.of(c).textTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: ShehnatSpace.space1,
      children: [
        Expanded(
          child: Text(
            label,
            style: text.bodySmall?.copyWith(color: t.inkMuted),
          ),
        ),
        Text(
          value,
          textDirection: TextDirection.ltr,
          style: text.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
            color: t.ink,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }

  Widget _payoutsTab(BuildContext c, Holding h) {
    final copy = InvestorStrings.of(c);
    final t = ShehnatTokens.of(c);
    final text = Theme.of(c).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: ShehnatSpace.space2,
      children: [
        InvestorReadView(
          quietForKyc: true,
          bloc: c.watch<FinancialScope>().postedReturnsSummary,
          builder: (summary) => InvestorReadView(
            quietForKyc: true,
            bloc: c.watch<FinancialScope>().postedReturns,
            hasMore: (value) => value.hasMore,
            builder: (returns) {
              final hasSettled = returns.items.any(
                (row) =>
                    row.listingId == h.id && row.versionId == h.versionId,
              );
              return Material(
                color: t.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(ShehnatRadius.panel),
                  side: BorderSide(color: t.line),
                ),
                clipBehavior: Clip.antiAlias,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: ShehnatSpace.space1,
                    children: [
                      Row(
                        spacing: 12,
                        children: [
                          if (hasSettled)
                            const InvestorHeroArt(
                              InvestorIllustration.confirmation,
                              size: 44,
                            )
                          else
                            const ShehnatIllustration(
                              ShehnatArt.wallet,
                              size: 36,
                            ),
                          Expanded(
                            child: Semantics(
                              header: true,
                              child: Text(
                                copy.holdingSettlementTitle,
                                style: text.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      Divider(height: 12, color: t.line),
                      HoldingSettlement(
                        holding: h,
                        summary: summary,
                        returns: returns,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            color: t.surfaceSubtle,
            borderRadius: BorderRadius.circular(ShehnatRadius.card),
            border: Border.all(color: t.line),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: TermHelp(
              title: copy.helpRealisedTitle,
              body: copy.helpRealisedBody,
            ),
          ),
        ),
      ],
    );
  }
}

/// The shipment first, then this investor's money in it and how it is going.
/// A value that could not be read shows as a dash.
class _HoldingFacts extends StatelessWidget {
  const _HoldingFacts({required this.listingId, required this.holding});
  final String listingId;
  final Holding holding;

  @override
  Widget build(BuildContext context) {
    final scope = context.watch<FinancialScope>();
    final versionId = holding.versionId;
    final detailBloc = scope.listing(listingId);
    final progressBloc = scope.progress(listingId, versionId: versionId);
    final quantitiesBloc = scope.quantities(listingId, versionId: versionId);
    return BlocBuilder<ReadBloc<ListingDetail>, ReadState<ListingDetail>>(
      bloc: detailBloc,
      builder: (context, detail) =>
          BlocBuilder<
            ReadBloc<ListingProgress>,
            ReadState<ListingProgress>
          >(
            bloc: progressBloc,
            builder: (context, progress) => BlocBuilder<
              ReadBloc<ListingQuantities>,
              ReadState<ListingQuantities>
            >(
              bloc: quantitiesBloc,
              builder: (context, quantities) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ..._tiles(
                    context,
                    // Only the terms of the version held.
                    detail is ReadReady<ListingDetail> &&
                            (versionId == null ||
                                detail.value.approvedVersionId == versionId)
                        ? detail.value
                        : null,
                    progress is ReadReady<ListingProgress>
                        ? progress.value
                        : null,
                    quantities is ReadReady<ListingQuantities>
                        ? quantities.value
                        : null,
                  ),
                  // Why values are missing, with a retry. A KYC refusal is
                  // asked for elsewhere on the page.
                  if (progress is ReadFailed<ListingProgress> &&
                      !refusedForKyc(context, progress.error))
                    InvestorReadView(
                      bloc: progressBloc,
                      builder: (_) => const SizedBox.shrink(),
                    ),
                  if (quantities is ReadFailed<ListingQuantities>)
                    InvestorReadView(
                      quietForKyc: versionId != null,
                      bloc: quantitiesBloc,
                      builder: (_) => const SizedBox.shrink(),
                    ),
                ],
              ),
            ),
          ),
    );
  }

  List<Widget> _tiles(
    BuildContext context,
    ListingDetail? detail,
    ListingProgress? progress,
    ListingQuantities? quantities,
  ) {
    final copy = InvestorStrings.of(context);
    final deal = holding.dealAmountCents ?? progress?.dealAmountCents;
    final sale = progress?.expectedSaleCents;
    final total = deal == null ? BigInt.zero : BigInt.parse(deal);
    final schedule = progress?.schedule;
    DetailKpiTile text(String label, String? value) =>
        DetailKpiTile(label, value ?? '—', numeric: false);
    DetailKpiTile money(String label, String? cents) =>
        DetailKpiTile(label, cents == null ? '—' : usdFromCents(cents));
    return [
      DetailKpiGrid(
        tiles: [
          text(copy.overviewProduct, holding.name),
          if (quantities == null)
            text(copy.overviewQuantity, null)
          else
            DetailKpiTile.child(
              copy.overviewQuantity,
              QuantityLines(quantities),
            ),
          money(copy.overviewDealAmount, deal),
          money(copy.overviewSalesAmount, sale),
          text(copy.overviewSource, holding.origin ?? detail?.origin),
          text(
            copy.overviewDestination,
            holding.destination ?? detail?.destination,
          ),
        ],
      ),
      sectionGap,
      DetailKpiGrid(
        tiles: [
          money(copy.holdingInvested, holding.contributedCents),
          text(
            copy.holdingInvestedDate,
            formatDateText(holding.lastContributionAt),
          ),
          DetailKpiTile(
            copy.holdingContributionShare,
            total <= BigInt.zero
                ? '—'
                : formatMillionthsPercent(
                    BigInt.parse(holding.contributedCents) *
                        BigInt.from(1000000) ~/
                        total,
                  ),
          ),
          text(copy.overviewStartDate, _startDate(context, detail, progress)),
          DetailKpiTile.child(
            copy.holdingCurrentStage,
            _HoldingStage(
              listingId: listingId,
              versionId: holding.versionId,
              stage: holding.stage,
            ),
          ),
          money(copy.holdingCostTillNow, progress?.paidExpenseCents),
          text(
            copy.holdingHealth,
            schedule?.fundedAt == null
                ? null
                : schedule!.late
                ? copy.holdingOverdue
                : copy.holdingOnSchedule,
          ),
          if (holding.refundedCents != '0')
            money(copy.recordedRefunds, holding.refundedCents),
        ],
      ),
    ];
  }

  /// The date the Stages tab shows for the first stage.
  String? _startDate(
    BuildContext context,
    ListingDetail? detail,
    ListingProgress? progress,
  ) {
    if (detail == null) return null;
    final copy = InvestorStrings.of(context);
    final start = resolveOpportunityStages(detail, progress).first;
    return switch (start.dateKind) {
      StageDateKind.recorded => formatInstantText(context, start.instantText!),
      StageDateKind.estimated => copy.estimatedStageDate(
        formatDateText(start.calendarDate!.toIso8601String()),
      ),
      StageDateKind.pending => copy.overviewDateNotSet,
    };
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
