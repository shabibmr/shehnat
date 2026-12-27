import 'package:shehnat_investor/widgets/keyboard_focus_region.dart';
import 'package:shehnat_investor/widgets/investor_hero_art.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_bloc.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_state.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_state.dart';
import 'package:shehnat_investor/theme/shehnat_theme.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/l10n/information_strings.dart';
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
import 'package:shehnat_investor/widgets/card_quantities.dart' show CardQuantities, shownQuantity;
import 'package:shehnat_investor/widgets/segmented_tabs.dart';
import 'package:shehnat_investor/widgets/shared.dart';

import 'package:shehnat_investor/features/participation/domain/investment_projection.dart'
    show formatMillionthsPercent, percentMillionths;
import 'package:shehnat_investor/features/participation/presentation/bloc/investment_calculator_cubit.dart';
import 'package:shehnat_investor/features/participation/presentation/investment_calculator.dart';
import 'package:shehnat_investor/features/investor_data/presentation/financial_scope.dart';


import 'package:shehnat_investor/l10n/instant_format.dart';
import 'opportunity_stage_timeline.dart';
import 'data.dart'
    show
        ListingDetail,
        CurrentFundingAllocation,
        ListingProgress;
import 'journey_page.dart';

class OpportunityDetailPage extends StatelessWidget {
  const OpportunityDetailPage({super.key, required this.listingId});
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
      child: _OpportunityDetailBody(listingId: listingId),
    );
  }
}

class _OpportunityDetailBody extends StatelessWidget {
  const _OpportunityDetailBody({required this.listingId});
  final String listingId;

  void _refresh(BuildContext c) {
    final scope = c.read<FinancialScope>();
    scope.listing(listingId).add(const ReadRequested());
    scope.fundingAllocation(listingId).add(const ReadRequested());
    scope.progress(listingId).add(const ReadRequested());
    scope
        .quantitySummaries([(listingId: listingId, versionId: null)])
        .add(const ReadRequested());
  }

  @override
  Widget build(BuildContext c) {
    final copy = InvestorStrings.of(c);
    final listing = c.watch<FinancialScope>().listing(listingId);
    return BlocBuilder<ReadBloc<ListingDetail>, ReadState<ListingDetail>>(
      bloc: listing,
      builder: (c, state) {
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
                builder: (d) => _OpportunityTabs(
                  listingId: listingId,
                  detail: d,
                  canInvest: canInvest,
                  shortAction: short ? _actions(c, d, canInvest) : null,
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
    );
  }

  Widget _actions(BuildContext c, ListingDetail ready, bool canInvest) {
    final copy = InvestorStrings.of(c);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
      if (!OpportunityDetailPage._open(ready))
        Text(OpportunityDetailPage._fundingReason(ready, copy),
            textAlign: TextAlign.center),
      ShehnatButton(
    label: canInvest || !OpportunityDetailPage._open(ready)
        ? copy.invest : copy.investmentReviewOnly,
    onPressed: OpportunityDetailPage._open(ready)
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
}

class _OpportunityTabs extends StatefulWidget {
  const _OpportunityTabs({
    required this.listingId,
    required this.detail,
    required this.canInvest,
    this.shortAction,
  });

  final String listingId;
  final ListingDetail detail;
  final bool canInvest;
  final Widget? shortAction;

  @override
  State<_OpportunityTabs> createState() => _OpportunityTabsState();
}

class _OpportunityTabsState extends State<_OpportunityTabs> {
  int _tab = 0;

  @override
  Widget build(BuildContext c) {
    final copy = InvestorStrings.of(c);
    final d = widget.detail;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _OpportunityOverview(d),
        if (widget.shortAction != null) ...[sectionGap, widget.shortAction!],
        sectionGap,
        _segmentedControl(c, copy),
        sectionGap,
        switch (_tab) {
          1 => _OpportunityStages(listingId: widget.listingId, detail: d),
          2 => _financials(c, d),
          3 => _calculator(c, d, copy),
          _ => _overview(c, d, copy),
        },
      ],
    );
  }

  Widget _segmentedControl(BuildContext c, InvestorStrings copy) =>
      ShehnatSegmentedTabs(
        tabs: [
          (key: const Key('opportunity-tab-overview'), label: copy.opportunityTabOverview),
          (key: const Key('opportunity-tab-stages'), label: copy.opportunityTabStages),
          (key: const Key('opportunity-tab-financials'), label: copy.opportunityTabFinancials),
          (key: const Key('opportunity-tab-calculator'), label: copy.opportunityTabCalculator),
        ],
        selectedIndex: _tab,
        onSelected: (index) => setState(() => _tab = index),
      );

  Widget _overview(BuildContext c, ListingDetail d, InvestorStrings copy) {
    final scope = c.watch<FinancialScope>();
    final progressBloc = scope.progress(widget.listingId);
    final allocationBloc = scope.fundingAllocation(widget.listingId);
    final share = percentMillionths(d.listing.investorProfitPct);
    String part(BigInt millionths) =>
        formatMillionthsPercent(millionths).replaceAll('%', '');
    final dates =
        BlocBuilder<ReadBloc<ListingProgress>, ReadState<ListingProgress>>(
          bloc: progressBloc,
          builder: (context, state) {
            // The same dates the Stages tab shows: first and last stage.
            final stages = resolveOpportunityStages(
              d,
              state is ReadReady<ListingProgress> ? state.value : null,
            );
            String date(OpportunityStageItem item) => switch (item.dateKind) {
              StageDateKind.recorded => formatInstantText(
                context,
                item.instantText!,
              ),
              StageDateKind.estimated => copy.estimatedStageDate(
                formatDateText(item.calendarDate!.toIso8601String()),
              ),
              StageDateKind.pending => copy.overviewDateNotSet,
            };
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _OverviewRow(copy.overviewStartDate, date(stages.first)),
                _OverviewRow(copy.overviewCompletionDate, date(stages.last)),
              ],
            );
          },
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (OpportunityDetailPage._open(d) && !widget.canInvest) ...[
          InvestorNotice(message: copy.investmentReviewOnlyHint),
          sectionGap,
        ],
        _OverviewRow(copy.overviewProduct, d.listing.name),
        _OverviewRow.child(
          copy.overviewQuantity,
          CardQuantities(
            [(listingId: widget.listingId, versionId: null)],
            0,
            style: Theme.of(c).textTheme.bodyMedium,
          ),
        ),
        _OverviewRow(copy.overviewSource, d.origin),
        _OverviewRow(copy.overviewDestination, d.destination),
        dates,
        _OverviewRow(
          copy.overviewDealAmount,
          usdFromCents(d.listing.dealAmountCents),
        ),
        _OverviewRow(
          copy.overviewSalesAmount,
          usdFromCents(d.listing.expectedSaleCents),
        ),
        BlocBuilder<
          ReadBloc<CurrentFundingAllocation>,
          ReadState<CurrentFundingAllocation>
        >(
          bloc: allocationBloc,
          builder: (context, state) {
            if (state is! ReadReady<CurrentFundingAllocation>) {
              return _OverviewRow.child(
                copy.financialsBrokersContribution,
                InvestorReadView(
                  bloc: allocationBloc,
                  builder: (_) => const SizedBox.shrink(),
                ),
              );
            }
            final funding = state.value;
            // A waived deposit is covered by the platform, not the broker.
            return funding.depositWaived
                ? _OverviewRow(
                    copy.infoTreasuryStandIn,
                    usdFromCents(funding.treasuryStandInCents!),
                  )
                : _OverviewRow(
                    copy.financialsBrokersContribution,
                    usdFromCents(funding.progress.managerDepositCents),
                  );
          },
        ),
        _OverviewRow(copy.fundsRaised, usdFromCents(d.raisedCents)),
        _OverviewRow(
          copy.overviewRemainingFunding,
          usdFromCents(d.remainingCents),
        ),
        _OverviewRow(
          copy.overviewProfitShareOffer,
          '${part(share)}:${part(BigInt.from(1000000) - share)}',
        ),
      ],
    );
  }

  Widget _financials(BuildContext c, ListingDetail d) {
    final copy = InvestorStrings.of(c);
    final t = ShehnatTokens.of(c);
    final text = Theme.of(c).textTheme;
    final target = BigInt.parse(d.listing.fundingTargetCents);
    final sale = BigInt.parse(d.listing.expectedSaleCents);
    final gross = sale - target;
    final halfUp = (sale + BigInt.from(50)) ~/ BigInt.from(100);
    final fee = gross > BigInt.zero
        ? (halfUp < gross ? halfUp : gross)
        : BigInt.zero;
    final net = gross - fee;
    final million = BigInt.from(1000000);
    final investorShare = percentMillionths(d.listing.investorProfitPct);
    final brokerShare = million - investorShare;
    final allocationBloc =
        c.watch<FinancialScope>().fundingAllocation(widget.listingId);

    Widget sectionCard({
      required String title,
      String? trailing,
      required List<Widget> children,
    }) {
      final headerText = Text(
        title,
        style: text.titleSmall?.copyWith(fontWeight: FontWeight.w600),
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
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: ShehnatSpace.space1,
            children: [
              Semantics(
                header: true,
                child: trailing == null
                    ? headerText
                    : Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        spacing: ShehnatSpace.space1,
                        children: [
                          Expanded(child: headerText),
                          Text(
                            trailing,
                            textAlign: TextAlign.end,
                            style: text.bodySmall?.copyWith(
                              color: t.inkMuted,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ],
                      ),
              ),
              ...children,
            ],
          ),
        ),
      );
    }

    Widget ledgerRow(
      String label,
      String value, {
      bool strong = false,
      Color? valueColor,
      bool numeric = true,
    }) {
      final labelStyle = strong
          ? text.bodySmall?.copyWith(color: t.ink, fontWeight: FontWeight.w600)
          : text.bodySmall?.copyWith(color: t.inkMuted);
      final valueStyle = (strong ? text.titleSmall : text.bodyMedium)?.copyWith(
        color: valueColor ?? t.ink,
        fontWeight: strong ? FontWeight.w700 : FontWeight.w600,
        fontFeatures: numeric ? const [FontFeature.tabularFigures()] : null,
      );
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: LayoutBuilder(
          builder: (context, bounds) {
            final stacked =
                !numeric ||
                bounds.maxWidth < 260 ||
                MediaQuery.textScalerOf(context).scale(16) > 22;
            if (stacked) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Text(label, style: labelStyle),
                  Text(
                    value,
                    textDirection: numeric ? TextDirection.ltr : null,
                    style: valueStyle,
                  ),
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              spacing: ShehnatSpace.space1,
              children: [
                Expanded(child: Text(label, style: labelStyle)),
                Text(
                  value,
                  textDirection: TextDirection.ltr,
                  textAlign: TextAlign.end,
                  style: valueStyle,
                ),
              ],
            );
          },
        ),
      );
    }

    final netColor = net.isNegative ? t.statusNegative : t.statusPositive;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: ShehnatSpace.space2,
      children: [
        sectionCard(
          title: copy.financialsTradeEstimate,
          trailing: copy.financialsDuration(d.listing.cycleDays),
          children: [
            DetailKpiGrid(
              tiles: [
                DetailKpiTile(
                  copy.dealAmountTitle,
                  usdFromCents(d.listing.dealAmountCents),
                ),
                DetailKpiTile(
                  copy.financialsEstimatedSales,
                  usdFromCents(d.listing.expectedSaleCents),
                ),
              ],
            ),
            const SizedBox(height: 2),
            DetailKpiTile(
              copy.financialsEstimatedNetProfit,
              usdFromCents(net.toString()),
            ),
          ],
        ),
        sectionCard(
          title: copy.financialsProfitSharing,
          children: [
            DetailKpiGrid(
              tiles: [
                DetailKpiTile(
                  copy.financialsInvestorShare,
                  formatMillionthsPercent(investorShare),
                ),
                DetailKpiTile(
                  copy.financialsBrokerShare,
                  formatMillionthsPercent(brokerShare),
                ),
              ],
            ),
            Divider(height: 16, color: t.line),
            Text(
              copy.financialsProfitBreakdown,
              style: text.labelLarge?.copyWith(
                fontWeight: FontWeight.w600,
                color: t.ink,
              ),
            ),
            ledgerRow(
              copy.financialsGrossProfit,
              usdFromCents(gross.toString()),
            ),
            Divider(height: 1, color: t.line.withValues(alpha: 0.5)),
            ledgerRow(
              copy.financialsEstimatedServiceFee,
              usdFromCents(fee.toString()),
            ),
            Divider(height: 1, color: t.line.withValues(alpha: 0.5)),
            ledgerRow(
              copy.financialsNetProfit,
              usdFromCents(net.toString()),
              strong: true,
              valueColor: netColor,
            ),
          ],
        ),
        BlocBuilder<
          ReadBloc<CurrentFundingAllocation>,
          ReadState<CurrentFundingAllocation>
        >(
          bloc: allocationBloc,
          builder: (context, allocationState) {
            final readyAllocation =
                allocationState is ReadReady<CurrentFundingAllocation>
                    ? allocationState.value
                    : null;
            final brokerCapital = readyAllocation == null
                ? BigInt.zero
                : readyAllocation.depositWaived
                ? BigInt.parse(readyAllocation.treasuryStandInCents!)
                : BigInt.parse(readyAllocation.progress.managerDepositCents);
            final investorsContribution = readyAllocation == null
                ? null
                : (target - brokerCapital);
            final investmentReceived = readyAllocation == null
                ? null
                : BigInt.parse(readyAllocation.progress.raisedCents) -
                    BigInt.parse(readyAllocation.progress.managerDepositCents);
            return sectionCard(
              title: copy.financialsFundingAndSettlement,
              children: [
                if (readyAllocation == null)
                  InvestorReadView(
                    bloc: allocationBloc,
                    builder: (_) => const SizedBox.shrink(),
                  )
                else ...[
                  ShehnatMetricGroup(
                    inline: true,
                    items: [
                      if (readyAllocation.depositWaived)
                        _money(
                          InvestorStrings().infoTreasuryStandIn,
                          readyAllocation.treasuryStandInCents!,
                        )
                      else
                        _money(
                          copy.financialsBrokersContribution,
                          readyAllocation.progress.managerDepositCents,
                        ),
                      if (investorsContribution != null &&
                          investorsContribution >= BigInt.zero)
                        ShehnatDisplayValue(
                          copy.financialsInvestorsContribution,
                          usdFromCents(investorsContribution.toString()),
                          numeric: true,
                        ),
                    ],
                  ),
                  if (investmentReceived != null &&
                      investmentReceived >= BigInt.zero) ...[
                    Divider(height: 1, color: t.line.withValues(alpha: 0.5)),
                    ledgerRow(
                      copy.financialsInvestmentReceived,
                      usdFromCents(investmentReceived.toString()),
                    ),
                  ],
                  Divider(height: 1, color: t.line.withValues(alpha: 0.5)),
                ],
                ledgerRow(
                  copy.financialsSettlement,
                  copy.financialsSettlementTerms,
                  numeric: false,
                ),
              ],
            );
          },
        ),
        if (d.listing.shareholder.isShareholderListing)
          ShareholderTerms(d.listing.shareholder),
      ],
    );
  }

  Widget _calculator(BuildContext c, ListingDetail d, InvestorStrings copy) {
    if (!OpportunityDetailPage._open(d)) {
      final t = ShehnatTokens.of(c);
      final text = Theme.of(c).textTheme;
      return Material(
        color: t.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(ShehnatRadius.card),
          side: BorderSide(color: t.line),
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            spacing: ShehnatSpace.space1,
            children: [
              const InvestorHeroArt(InvestorIllustration.calculator, size: 56),
              Text(
                copy.calculatorTitle,
                style: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
                textAlign: TextAlign.center,
              ),
              Text(
                OpportunityDetailPage._fundingReason(d, copy),
                style: text.bodyMedium?.copyWith(color: t.inkMuted),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }
    return InvestorReadView(
      bloc: c.watch<FinancialScope>().fundingAllocation(widget.listingId),
      builder: (allocation) => InvestmentCalculator(
        key: ValueKey(d.listing.id),
        detail: d,
        funding: allocation,
      ),
    );
  }

  ShehnatDisplayValue _money(String label, String cents) =>
      ShehnatDisplayValue(label, usdFromCents(cents), numeric: true);
}

/// One Overview fact: label, then value. Large text stacks them.
class _OverviewRow extends StatelessWidget {
  _OverviewRow(this.label, String value)
    : value = Text(value, textAlign: TextAlign.end);
  const _OverviewRow.child(this.label, this.value);
  final String label;
  final Widget value;

  @override
  Widget build(BuildContext context) {
    final t = ShehnatTokens.of(context);
    final text = Theme.of(context).textTheme;
    final name = Text(
      label,
      style: text.bodyMedium?.copyWith(color: t.inkMuted),
    );
    final styled = DefaultTextStyle.merge(
      style: text.bodyMedium?.copyWith(
        fontWeight: FontWeight.w600,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
      child: value,
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: t.line)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: MergeSemantics(
          child: MediaQuery.textScalerOf(context).scale(16) > 22
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [name, styled],
                )
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: ShehnatSpace.space2,
                  children: [
                    name,
                    Expanded(
                      child: Align(
                        alignment: AlignmentDirectional.topEnd,
                        child: styled,
                      ),
                    ),
                  ],
                ),
        ),
      ),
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
    final t = ShehnatTokens.of(context);
    final text = Theme.of(context).textTheme;
    final largeText = MediaQuery.textScalerOf(context).scale(16) > 22;
    final eta = d.listing.daysToStart(DateTime.now());
    final pct = shownQuantity(d.listing.investorProfitPct);
    final art = InvestorHeroArt(
      tradeIllustration(d.listing.name),
      key: const Key('opportunity-detail-art'),
      size: 64,
    );
    final title = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 2,
      children: [
        Semantics(
          header: true,
          child: Text(
            d.listing.name,
            style: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
        ),
        Text(
          '${d.origin} → ${d.destination}',
          style: text.bodySmall?.copyWith(color: t.inkMuted),
        ),
      ],
    );
    final trailing = Column(
      crossAxisAlignment: largeText
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.end,
      spacing: 2,
      children: [
        Semantics(
          label: '$pct% ${copy.overviewProfitShare}',
          excludeSemantics: true,
          child: Text(
            '$pct%',
            style: text.headlineSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: ShehnatColors.gold,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
        Text(
          copy.demoCycleDays(d.listing.cycleDays),
          style: text.labelMedium?.copyWith(color: t.inkMuted),
        ),
      ],
    );
    return Material(
      key: const Key('opportunity-overview'),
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
          spacing: 12,
          children: [
            if (largeText) ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                spacing: 12,
                children: [
                  art,
                  Expanded(child: title),
                ],
              ),
              trailing,
            ] else
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                spacing: 12,
                children: [
                  art,
                  Expanded(child: title),
                  trailing,
                ],
              ),
            _FundingBar(d, stacked: largeText),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 8,
              runSpacing: 4,
              children: [
                Text(
                  copy.fundedOfTotal(
                    usdFromCents(d.raisedCents),
                    usdFromCents(d.listing.fundingTargetCents),
                  ),
                  style: text.labelMedium?.copyWith(color: t.inkMuted),
                ),
                if (eta != null)
                  Text(
                    copy.tradeStartEta(eta),
                    semanticsLabel: copy.tradeStartsIn(eta),
                    style: text.labelMedium?.copyWith(color: t.inkMuted),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Funding progress, with the Deal Amount where the bar ends.
class _FundingBar extends StatelessWidget {
  const _FundingBar(this.d, {required this.stacked});
  final ListingDetail d;

  /// Large text puts the amount under the bar.
  final bool stacked;

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    final bar = ShehnatFundingProgress(
      basisPoints: fundingBasisPoints(
        d.raisedCents,
        d.listing.fundingTargetCents,
      ),
      marker: const InvestorHeroArt(InvestorIllustration.wallet, size: 44),
      label: copy.fundingProgressRoundedDown,
      unavailableLabel: copy.fundingProgressUnavailable,
    );
    final amount = Text(
      usdFromCents(d.listing.dealAmountCents),
      key: const Key('opportunity-deal-amount'),
      semanticsLabel:
          '${copy.dealAmountTitle} ${usdFromCents(d.listing.dealAmountCents)}',
      style: Theme.of(context).textTheme.titleMedium?.copyWith(
        fontWeight: FontWeight.w700,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
    return stacked
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              bar,
              Align(alignment: AlignmentDirectional.centerEnd, child: amount),
            ],
          )
        : Row(
            spacing: ShehnatSpace.space1,
            children: [
              Expanded(child: bar),
              amount,
            ],
          );
  }
}

/// Overall shipment stages timeline for an opportunity.
/// Live per-shipment execution tracking lives on InvestmentDetailPage (`/portfolio/:id`).
class _OpportunityStages extends StatelessWidget {
  const _OpportunityStages({
    required this.listingId,
    required this.detail,
  });
  final String listingId;
  final ListingDetail detail;

  @override
  Widget build(BuildContext context) {
    final progressBloc = context.watch<FinancialScope>().progress(listingId);
    return BlocBuilder<ReadBloc<ListingProgress>, ReadState<ListingProgress>>(
      bloc: progressBloc,
      builder: (context, state) {
        final ready = state is ReadReady<ListingProgress> ? state.value : null;
        return OpportunityStageTimeline(detail: detail, progress: ready);
      },
    );
  }
}
