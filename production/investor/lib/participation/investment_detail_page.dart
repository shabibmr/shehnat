import 'package:shehnat_investor/widgets/term_help.dart';
import 'package:shehnat_investor/features/portfolio/presentation/holding_settlement.dart';
import 'package:shehnat_investor/widgets/investor_hero_art.dart';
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
        HoldingData,
        ListingDetail,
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
    illustration: ShehnatArt.portfolio,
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
    child: Column(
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
            final contributions = json.contributions;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(h.name, style: Theme.of(c).textTheme.headlineSmall),
                sectionGap,
                ShehnatSummaryCard(
                  title: InvestorStrings.of(c).yourContributionRecords,
                  primary: ShehnatDisplayValue(
                    InvestorStrings.of(c).totalContributed,
                    usdFromCents(h.contributedCents),
                    numeric: true,
                  ),
                  metrics: [
                    ShehnatDisplayValue(
                      InvestorStrings.of(c).recordedRefunds,
                      usdFromCents(h.refundedCents),
                      numeric: true,
                    ),
                  ],
                  metadata: [
                    '${InvestorStrings.of(c).lastContribution}: ${formatInstantText(c, h.lastContributionAt)}',
                  ],
                ),
                sectionGap,
                InvestorCompactPanel(
                  title: InvestorStrings.of(c).holdingSettlementTitle,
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
                TermHelp(
                  title: InvestorStrings.of(c).helpRealisedTitle,
                  body: InvestorStrings.of(c).helpRealisedBody,
                ),
                sectionGap,
                _HoldingStage(
                  listingId: listingId,
                  versionId: h.versionId,
                  stage: h.stage,
                ),
                TermHelp(
                  title: InvestorStrings.of(c).helpShipmentTitle,
                  body: InvestorStrings.of(c).helpShipmentBody,
                ),
                sectionGap,
                ShipmentQuantitiesPanel(
                  listingId: listingId,
                  versionId: h.versionId,
                ),
                sectionGap,
                if (json.hasMore)
                  ShehnatCallout(
                    message: InvestorStrings.of(c)
                        .moreContributionReferencesAreAvailable,
                  ),
                ShehnatPanel(
                  title: InvestorStrings.of(c).yourRecordedContributions,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final row in contributions) ...[
                        ShehnatTransactionTile(
                          title: InvestorStrings.of(c).infoContributed,
                          amount: usdFromCents(row.amountCents),
                          timestamp: formatInstantText(c, row.createdAt),
                        ),
                        const Divider(),
                      ],
                    ],
                  ),
                ),
                sectionGap,
                sectionGap,
                _InvestMore(listingId: listingId),
              ],
            );
          },
        ),
        sectionGap,
        _HoldingRevision(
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
                    InvestorStrings.of(c).currentApprovedListingStage(
                      listingStageName(InvestorStrings.of(c), progress),
                    ),
                  ),
                  InvestorArtPanel(
                    title: InvestorStrings.of(c).shipmentSchedule,
                    artwork: const InvestorHeroArt(
                      InvestorIllustration.tracking,
                      size: 84,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (original != null)
                          Text(
                            InvestorStrings.of(c)
                                .originalPlannedCycleDays('$original'),
                          ),
                        if (effective != null)
                          Text(
                            InvestorStrings.of(c)
                                .effectivePlannedCycleDays('$effective'),
                          ),
                        if (original != null &&
                            effective != null &&
                            original != effective)
                          Text(InvestorStrings.of(c).approvedScheduleChange),
                        if (schedule == null)
                          Text(
                            InvestorStrings.of(c)
                                .fundingBasedScheduleUnavailableFor,
                          )
                        else if (schedule.fundedAt == null)
                          Text(
                            InvestorStrings.of(c)
                                .fundingBasedForecastUnavailable,
                          )
                        else ...[
                          Text(
                            InvestorStrings.of(c).recordedFundingTime(
                              formatInstantText(c, '${schedule.fundedAt}'),
                            ),
                          ),
                          Text(
                            InvestorStrings.of(
                              c,
                            ).revisedExpectedShipmentCompletion(
                              formatDateText('${schedule.revisedExpectedAt}'),
                            ),
                          ),
                          if (schedule.late)
                            ShehnatCallout(
                              message: InvestorStrings.of(c)
                                  .theServerReportsThatThe,
                            ),
                        ],
                      ],
                    ),
                  ),
                  ShehnatPanel(
                    title: InvestorStrings.of(c).infoOperationalAmounts,
                    child: ShehnatMetricGroup(
                      minimumCellWidth: 136,
                      maxColumns: 2,
                      items: [
                        ShehnatDisplayValue(
                          InvestorStrings.of(c).dealAmount,
                          usdFromCents(progress.dealAmountCents),
                          numeric: true,
                        ),
                        ShehnatDisplayValue(
                          InvestorStrings.of(c).infoPaidExpenses,
                          usdFromCents(progress.paidExpenseCents),
                          numeric: true,
                        ),
                        ShehnatDisplayValue(
                          InvestorStrings.of(c).infoReceivedSales,
                          usdFromCents(progress.receivedSaleCents),
                          numeric: true,
                        ),
                      ],
                    ),
                  ),
                  if (progress.shipments.isEmpty)
                    ShehnatEmptyState(
                      illustration: ShehnatArt.shipment,
                      title: InvestorStrings.of(c).noShipmentProgressRecorded,
                    )
                  else ...[
                    Text(InvestorStrings.of(c).milestonesRecordedOnly),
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
                              InvestorStrings.of(c).shipmentStageLine(
                                '${shipment.number}',
                                shipmentStageName(
                                  InvestorStrings.of(c),
                                  shipment,
                                  shipment.stage,
                                ),
                              ),
                            ),
                            Text(
                              InvestorStrings.of(
                                c,
                              ).plannedStartDay('${shipment.plannedStartDays}'),
                            ),
                            Text(InvestorStrings.of(c).recordedMilestones),
                            ShipmentMilestoneTimeline(
                              shipment: shipment,
                              labelForStage: (stage) => shipmentStageName(
                                InvestorStrings.of(c),
                                shipment,
                                stage,
                              ),
                              emptyLabel: InvestorStrings.of(c).noMilestones,
                            ),
                            ShipmentCollectionView(
                              collection: shipment.collection,
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ],
    ),
  );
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

/// Shown only while the shipment still takes money.
class _InvestMore extends StatelessWidget {
  const _InvestMore({required this.listingId});
  final String listingId;

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<ReadBloc<ListingDetail>, ReadState<ListingDetail>>(
        bloc: context.watch<FinancialScope>().listing(listingId),
        builder: (context, state) =>
            state is ReadReady<ListingDetail> &&
                state.value.status == 'live' &&
                BigInt.parse(state.value.remainingCents) > BigInt.zero
            ? ShehnatButton(
                label: InvestorStrings.of(context).investMore,
                onPressed: () => context.push('/portfolio/$listingId/invest'),
              )
            : const SizedBox.shrink(),
      );
}
