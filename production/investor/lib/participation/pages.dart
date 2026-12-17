import 'package:shehnat_investor/widgets/opportunity_card.dart';
import 'package:shehnat_investor/widgets/kyc_required.dart';
import 'package:shehnat_investor/widgets/investor_art_panel.dart';
import 'package:shehnat_investor/features/portfolio/presentation/holding_filter.dart';
import 'package:shehnat_investor/features/portfolio/presentation/portfolio_overview.dart';
import 'package:shehnat_investor/features/portfolio/presentation/posted_statement.dart';
import 'package:shehnat_investor/features/portfolio/domain/listing_group.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/l10n/information_strings.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_bloc.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_state.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_bloc.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_state.dart';

import 'dart:async';

import 'package:shehnat_investor/features/activity/domain/account_event.dart';
import 'package:shehnat_investor/l10n/instant_format.dart';
import 'package:shehnat_investor/features/home/presentation/home_overview.dart';
import 'package:shehnat_investor/widgets/investor_companion.dart';
import 'package:shehnat_investor/features/discovery/data/discovery_repository.dart';
import 'package:shehnat_investor/features/discovery/presentation/bloc/discovery_bloc.dart';
import 'package:shehnat_investor/features/discovery/presentation/bloc/discovery_event.dart';
import 'package:shehnat_investor/features/discovery/presentation/bloc/discovery_state.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart'
    show
        BlocBuilder,
        BlocConsumer,
        BlocListener,
        BlocProvider,
        ReadContext,
        WatchContext;
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_event.dart';
import 'package:go_router/go_router.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/models/records.dart';
import 'package:shehnat_investor/money.dart';
import 'package:shehnat_investor/widgets/investor_feedback.dart';
import 'package:shehnat_investor/widgets/investor_financial.dart';
import 'package:shehnat_investor/widgets/investor_layout.dart';
import 'package:shehnat_investor/widgets/investor_funding_progress.dart';
import 'package:shehnat_investor/demo/demo_controls.dart';
import 'package:shehnat_investor/widgets/trade_art.dart';

import 'package:shehnat_investor/features/participation/presentation/bloc/participation_bloc.dart';
import 'package:shehnat_investor/features/participation/domain/investment_projection.dart';
import 'package:shehnat_investor/features/participation/presentation/bloc/investment_calculator_cubit.dart';
import 'package:shehnat_investor/features/participation/presentation/investment_calculator.dart';
import 'package:shehnat_investor/features/participation/presentation/bloc/participation_event.dart';
import 'package:shehnat_investor/features/participation/presentation/bloc/participation_state.dart';
import 'package:shehnat_investor/features/authentication/domain/repositories/session_repository.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_state.dart';
import 'package:shehnat_investor/features/investor_data/presentation/financial_scope.dart';

import 'package:shehnat_investor/features/wallet_statement/presentation/wallet_statement_view.dart';

import 'submission.dart';
import 'data.dart'
    show ShipmentCollection, PortfolioData, ParticipationContext, ListingDetail,
        CurrentFundingAllocation;

String _amount(String cents) => usdAmountFromCents(cents);
const _gap = SizedBox(height: 12);

String _holdingLocation(String id, {String? versionId}) => Uri(
  pathSegments: ['', 'portfolio', id],
  queryParameters: versionId == null ? null : {'versionId': versionId},
).toString();

/// A route owns its detail reads until it leaves the navigation stack.
class DetailReadLease extends StatelessWidget {
  const DetailReadLease({
    super.key,
    required this.listingId,
    required this.child,
  });
  final String listingId;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final scope = context.watch<FinancialScope>();
    return _DetailReadLease(
      key: ValueKey((scope, listingId)),
      scope: scope,
      id: listingId,
      child: child,
    );
  }
}

class _DetailReadLease extends StatefulWidget {
  const _DetailReadLease({
    super.key,
    required this.scope,
    required this.id,
    required this.child,
  });
  final FinancialScope scope;
  final String id;
  final Widget child;
  @override
  State<_DetailReadLease> createState() => _DetailReadLeaseState();
}

class _DetailReadLeaseState extends State<_DetailReadLease> {
  @override
  void initState() {
    super.initState();
    widget.scope.retainListing(widget.id);
  }

  @override
  void dispose() {
    widget.scope.releaseListing(widget.id);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

String _bpsPercent(int bps) =>
    '${bps ~/ 100}.${(bps % 100).toString().padLeft(2, '0')}%';

class _ShareholderTerms extends StatelessWidget {
  const _ShareholderTerms(this.terms);
  final ShareholderDisclosure terms;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(InvestorStrings.of(context).shareholderListing),
      if (terms.depositWaived) ...[
        Text(InvestorStrings.of(context).dealBrokerDepositWaived),
        if (terms.standInCents != null)
          Text(
            InvestorStrings.of(context)
                .treasuryStandInUsd(_amount(terms.standInCents!)),
          ),
        if (terms.standInBps != null)
          Text(
            InvestorStrings.of(context)
                .standInShareOfFunding(_bpsPercent(terms.standInBps!)),
          ),
      ],
      if (terms.shareholderShareBps != null && terms.reserveShareBps != null)
        Text(
          InvestorStrings.of(context).shareholderReserveSplit(
            _bpsPercent(terms.shareholderShareBps!),
            _bpsPercent(terms.reserveShareBps!),
          ),
        ),
    ],
  );
}

class JourneyPage extends StatelessWidget {
  const JourneyPage({
    super.key,
    required this.id,
    required this.title,
    required this.child,
    this.refresh,
    this.illustration,
    this.actions = const [],
    this.emerald = false,
  });

  /// Deep-emerald app bar for the two showcase screens.
  final bool emerald;
  final List<Widget> actions;
  final String id, title;
  final ShehnatArt? illustration;
  final Widget child;
  final VoidCallback? refresh;
  @override
  Widget build(BuildContext c) => Scaffold(
    key: Key('screen-$id'),
    appBar: AppBar(
      backgroundColor: emerald ? ShehnatTokens.of(c).signatureBg : null,
      foregroundColor: emerald ? ShehnatTokens.of(c).signatureInk : null,
      iconTheme: emerald
          ? IconThemeData(color: ShehnatTokens.of(c).signatureAccent)
          : null,
      actionsIconTheme: emerald
          ? IconThemeData(color: ShehnatTokens.of(c).signatureAccent)
          : null,
      titleTextStyle: emerald
          ? Theme.of(c).textTheme.headlineSmall?.copyWith(
              color: ShehnatTokens.of(c).signatureInk,
              fontWeight: FontWeight.w700,
            )
          : null,
      shape: emerald
          ? const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(
                bottom: Radius.circular(ShehnatRadius.panel),
              ),
            )
          : null,
      title: Semantics(header: true, child: Text(title)),
      actions: [
        if (refresh != null)
          IconButton(
            tooltip: InvestorStrings.of(c).refresh,
            onPressed: refresh,
            icon: const Icon(Icons.refresh),
          ),
        ...actions,
      ],
    ),
    body: InvestorContent(
      storageKey: ValueKey('$id:$title'),
      layout: switch (id) {
        'DASH-01' ||
        'SHP-01' ||
        'INV-01' ||
        'WAL-01' => InvestorPageLayout.dashboard,
        'SHP-03' || 'INV-03' => InvestorPageLayout.detail,
        'SHP-11' => InvestorPageLayout.detailedForm,
        _ => InvestorPageLayout.legacy,
      },
      child: illustration == null
          ? child
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: ShehnatIllustration(illustration!, size: 88),
                ),
                const SizedBox(height: ShehnatSpace.space1),
                child,
              ],
            ),
    ),
  );
}

class HomePage extends StatelessWidget {
  const HomePage({super.key});
  @override
  Widget build(BuildContext c) {
    final auth = c.watch<AuthBloc>();
    final session = auth.state;
    if (session is! AuthAuthenticated ||
        !auth.isCurrentSession(session.account)) {
      return const SizedBox.shrink();
    }
    final scope = c.watch<FinancialScope>();
    if (scope.isClosed) return const SizedBox.shrink();
    final access = c.watch<AccessBloc>().state;
    final knownUnverified =
        access is AccessReady &&
        access.account.id == session.account.accountId &&
        access.account.accountType == 'customer' &&
        access.account.partyId == access.party.id &&
        access.party.kycStatus != 'approved';
    return JourneyPage(
      id: 'DASH-01',
      title: InvestorStrings.of(c).overview,
      actions: const [HomeNotificationBell()],
      emerald: true,
      refresh: () {
        scope.refreshDashboardReads();
        final portfolio = scope.portfolio.state;
        if (portfolio is ReadReady<PortfolioData>) {
          for (final holding
              in portfolio.value.items
                  .where((h) => h.status == 'live')
                  .take(3)) {
            scope
                .progress(holding.id, versionId: holding.versionId)
                .add(const ReadRequested());
          }
        }
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          HomeWalletOverview(key: ObjectKey(scope)),
          _gap,
          if (c.read<DemoEntry?>() case final entry?
              when entry.showOnHome(knownUnverified: knownUnverified)) ...[
            DemoInvitationCard(onPressed: entry.enter),
            _gap,
          ],
          InvestorReadView(
            quietForKyc: true,
            bloc: c.watch<FinancialScope>().portfolio,
            builder: (p) {
              final summary = p.summary;
              final statusCounts = summary?.statusCounts;
              final active = p.items
                  .where((h) => h.status == 'live')
                  .take(3)
                  .toList();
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
              final copy = InvestorStrings.of(c);
              return InvestorCompactPanel(
                title: summary == null
                    ? (p.hasMore
                          ? copy.portfolioLoadedPage
                          : copy.portfolioLoadedRecords)
                    : copy.yourShipments,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ShehnatMetricGroup(
                      minimumCellWidth: 120,
                      maxColumns: 2,
                      items: [
                        ShehnatDisplayValue(
                          copy.infoContributions,
                          usdFromCents(gross),
                          numeric: true,
                        ),
                        if (refunds != '0')
                          ShehnatDisplayValue(
                            copy.recordedRefunds,
                            usdFromCents(refunds),
                            numeric: true,
                          ),
                        if (statusCounts != null && statusCounts.other != '0')
                          ShehnatDisplayValue(
                            copy.overviewOther,
                            statusCounts.other,
                            numeric: true,
                          ),
                      ],
                    ),
                    if (summary == null && p.hasMore)
                      Text(copy.partialSummaryMoreHoldingsAre),
                    if (summary?.holdingCount == '0' ||
                        (summary == null && !p.hasMore && p.items.isEmpty))
                      Text(copy.homeNoHoldings),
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
                          builder: (progress) {
                            final when = progress.schedule?.revisedExpectedAt;
                            return Material(
                              type: MaterialType.transparency,
                              child: ListTile(
                                key: ValueKey(
                                  'dashboard-operational-${holding.id}',
                                ),
                                contentPadding: EdgeInsets.zero,
                                dense: true,
                                title: Text(holding.name),
                                subtitle: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    _StageDots(stage: progress.stage),
                                    Text(copy.homeStage(progress.stage)),
                                    Text(
                                      when == null
                                          ? copy.infoCompletionUnavailable
                                          : copy.infoOperationalCompletion(
                                              formatDateText(when),
                                            ),
                                    ),
                                  ],
                                ),
                                trailing: const Icon(Icons.chevron_right),
                                onTap: () => c.go(
                                  _holdingLocation(
                                    holding.id,
                                    versionId: holding.versionId,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    TextButton(
                      onPressed: () => c.go('/portfolio'),
                      child: Text(copy.viewAllHoldings),
                    ),
                  ],
                ),
              );
            },
          ),
          _gap,
          const HomeNextAction(),
          _gap,
          const HomePostedOverview(),
          _gap,
          const _HomeLatestNotice(),
          ShehnatSectionHeader(
            title: InvestorStrings.of(c).exploreOpportunities,
          ),
          const SizedBox(height: 16),
          InvestorReadView(
            quietForKyc: true,
            bloc: c.watch<FinancialScope>().listings,
            builder: (items) => items.isEmpty
                ? ShehnatEmptyState(
                    illustration: ShehnatArt.shipment,
                    title: InvestorStrings.of(c).noOpportunitiesAvailable,
                    body: InvestorStrings.of(c)
                        .newApprovedOpportunitiesWillAppear,
                  )
                : SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 12,
                      children: [
                        for (final item in items.take(3))
                          SizedBox(
                            width: 272,
                            child: DetailReadLease(
                              listingId: item.id,
                              child: OpportunityCard(item, compact: true),
                            ),
                          ),
                      ],
                    ),
                  ),
          ),
          ShehnatButton(
            label: InvestorStrings.of(c).viewAllOpportunities,
            illustration: ShehnatArt.shipment,
            onPressed: () => c.go('/shipments'),
            variant: ShehnatButtonVariant.secondary,
          ),
        ],
      ),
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

class _HomeLatestNotice extends StatelessWidget {
  const _HomeLatestNotice();
  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    return BlocBuilder<
      ReadBloc<List<AccountEvent>>,
      ReadState<List<AccountEvent>>
    >(
      bloc: context.watch<FinancialScope>().activity,
      builder: (context, state) {
        if (state is! ReadReady<List<AccountEvent>>)
          return const SizedBox.shrink();
        final notices = state.value.where(
          (e) => e.kind == AccountEventKind.inbox,
        );
        if (notices.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(bottom: ShehnatSpace.space2),
          child: InvestorArtPanel(
            title: copy.homeLatestNotice,
            illustration: ShehnatArt.notification,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(formatInstant(context, notices.first.occurredAt)),
                TextButton(
                  onPressed: () => context.go('/profile/notifications'),
                  child: Text(copy.homeOpenLatestNotice),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class ShipmentsPage extends StatelessWidget {
  const ShipmentsPage({super.key});
  @override
  Widget build(BuildContext c) {
    final auth = c.watch<AuthBloc>().state;
    if (auth is! AuthAuthenticated) return const SizedBox.shrink();
    final api = c.watch<InvestorApi>();
    final account = auth.account;
    final bloc = c.read<AuthBloc>();
    final session = c.read<SessionRepository?>();
    final scope = c.watch<FinancialScope>();
    return BlocProvider<DiscoveryBloc>.value(
      key: ObjectKey(scope),
      value: scope.discovery(
        () => DiscoveryBloc(
          DiscoveryRepository(api),
          isCurrent: () {
            final now = bloc.state;
            return now is AuthAuthenticated &&
                identical(now.account, account) &&
                (session is! ObservableGoogleSessionRepository ||
                    session.currentIdentity == account.providerUid);
          },
        )..add(const DiscoveryRefreshRequested()),
      ),
      child: const _DiscoveryView(),
    );
  }
}

class _DiscoveryView extends StatefulWidget {
  const _DiscoveryView();
  @override
  State<_DiscoveryView> createState() => _DiscoveryViewState();
}

class _DiscoveryViewState extends State<_DiscoveryView> {
  final _search = TextEditingController();
  bool _showFilters = false;
  @override
  void initState() {
    super.initState();
    final filters = context.read<DiscoveryBloc>().state.filters;
    _search.text = filters.query;
    _showFilters = filters != allOpportunities;
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) => BlocBuilder<DiscoveryBloc, DiscoveryState>(
    builder: (c, state) {
      final bloc = c.read<DiscoveryBloc>();
      final data = state.data;
      final options = state.options;
      final filters = state.filters;
      void change({
        String? query,
        String? category,
        String? origin,
        String? destination,
        bool clear = false,
      }) {
        final current = bloc.state.filters;
        bloc.add(
          DiscoveryFiltersChanged(
            clear
                ? allOpportunities
                : (
                    query: query ?? current.query,
                    category: category == ''
                        ? null
                        : category ?? current.category,
                    origin: origin == '' ? null : origin ?? current.origin,
                    destination: destination == ''
                        ? null
                        : destination ?? current.destination,
                  ),
          ),
        );
      }

      Widget filter(
        String label,
        Map<String, String> options,
        String? value,
        ValueChanged<String?> onChange,
      ) => DropdownButtonFormField<String>(
        key: ValueKey('$label:$value'),
        initialValue: options.containsKey(value) ? value : '',
        isExpanded: true,
        decoration: InputDecoration(labelText: label),
        items: [
          DropdownMenuItem(
            value: '',
            child: Text(InvestorStrings.of(context).all),
          ),
          for (final entry in options.entries)
            DropdownMenuItem(value: entry.key, child: Text(entry.value)),
        ],
        onChanged: onChange,
      );
      return JourneyPage(
        id: 'SHP-01',
        title: InvestorStrings.of(context).opportunities,
        refresh: () => bloc.add(const DiscoveryRefreshRequested()),
        emerald: true,
        actions: [
          if (options != null)
            IconButton(
              key: const Key('discovery-filters'),
              tooltip: InvestorStrings.of(context).searchAndFilters,
              isSelected: _showFilters,
              icon: const Icon(Icons.search),
              onPressed: () => setState(() => _showFilters = !_showFilters),
            ),
        ],
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (options != null && _showFilters)
              InvestorCompactPanel(
                title: InvestorStrings.of(context).searchAndFilters,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextFormField(
                      key: const Key('discovery-search'),
                      controller: _search,
                      maxLength: 100,
                      decoration: InputDecoration(
                        labelText: InvestorStrings.of(context)
                            .searchOpportunities,
                        counterText: '',
                      ),
                      onChanged: (v) => change(query: v),
                    ),
                    filter(
                      InvestorStrings.of(context).category,
                      options.categories,
                      filters.category,
                      (v) => change(category: v),
                    ),
                    filter(
                      InvestorStrings.of(context).originCountry,
                      options.countries,
                      filters.origin,
                      (v) => change(origin: v),
                    ),
                    filter(
                      InvestorStrings.of(context).destinationCountry,
                      options.countries,
                      filters.destination,
                      (v) => change(destination: v),
                    ),
                    TextButton(
                      onPressed: () {
                        _search.clear();
                        change(clear: true);
                      },
                      child: Text(InvestorStrings.of(context).clearFilters),
                    ),
                  ],
                ),
              ),
            if (options != null && options.categories.isNotEmpty)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  spacing: ShehnatSpace.space2,
                  children: [
                    for (final entry in {
                      '': InvestorStrings.of(context).all,
                      ...options.categories,
                    }.entries)
                      _CategoryTab(
                        label: entry.value,
                        selected: (filters.category ?? '') == entry.key,
                        onTap: () => change(category: entry.key),
                      ),
                  ],
                ),
              ),
            if (state.loading) const InvestorLoading(),
            if (state.forbidden && kycUnfinished(context))
              const KycRequired()
            else if (state.failed) ...[
              ShehnatCallout(
                lead: InvestorStrings.of(context).unableToLoad,
                message: InvestorStrings.of(context)
                    .refreshToRetryShipmentDiscovery,
              ),
              ShehnatButton(
                label: InvestorStrings.of(context).retry,
                onPressed: () => bloc.add(const DiscoveryRefreshRequested()),
              ),
            ],
            if (data != null) ...[
              Text(
                InvestorStrings.of(context)
                    .opportunitiesShown('${data.listings.length}'),
              ),
              if (data.hasMore)
                Text(
                  InvestorStrings.of(context)
                      .moreMatchingOpportunitiesAreAvailable,
                ),
              if (data.listings.isEmpty)
                ShehnatEmptyState(
                  illustration: ShehnatArt.shipment,
                  title: filters == allOpportunities
                      ? InvestorStrings.of(context).noOpportunitiesAvailable
                      : InvestorStrings.of(context).noMatchingOpportunities,
                  body: InvestorStrings.of(context).refreshOrChangeYourFilters,
                ),
              LayoutBuilder(
                builder: (context, box) {
                  final columns =
                      box.maxWidth >= 820 &&
                          MediaQuery.textScalerOf(context).scale(16) <= 22
                      ? 2
                      : 1;
                  final width =
                      (box.maxWidth - (columns - 1) * ShehnatSpace.space2) /
                      columns;
                  return Wrap(
                    spacing: ShehnatSpace.space2,
                    runSpacing: ShehnatSpace.space1,
                    children: [
                      for (final item in data.listings)
                        SizedBox(
                          key: ValueKey(item.id),
                          width: width,
                          child: OpportunityCard(
                            item,
                            categoryName:
                                data.options.categories[item.categoryId],
                            origin:
                                data.options.countries[item.originCountryId],
                            destination: data
                                .options
                                .countries[item.destinationCountryId],
                          ),
                        ),
                    ],
                  );
                },
              ),
              if (state.pageFailed)
                InvestorNotice(
                  message: InvestorStrings.of(context)
                      .unableToLoadMoreOpportunities,
                ),
              if (state.loadingMore)
                const InvestorLoading(more: true, showLabel: false),
              if (data.hasMore)
                ShehnatButton(
                  label: state.pageFailed
                      ? InvestorStrings.of(context).retryMoreOpportunities
                      : InvestorStrings.of(context).loadMoreOpportunities,
                  onPressed: state.loadingMore
                      ? null
                      : () => bloc.add(const DiscoveryMoreRequested()),
                  variant: ShehnatButtonVariant.secondary,
                ),
            ],
          ],
        ),
      );
    },
  );
}

class _CategoryTab extends StatelessWidget {
  const _CategoryTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = ShehnatTokens.of(context);
    return Semantics(
      selected: selected,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              width: 2,
              color: selected ? t.signatureAccent : Colors.transparent,
            ),
          ),
        ),
        child: TextButton(
          style: TextButton.styleFrom(
            minimumSize: const Size(48, 48),
            foregroundColor: selected ? t.accentText : t.inkMuted,
          ),
          onPressed: onTap,
          child: Text(label),
        ),
      ),
    );
  }
}

class ShipmentDetailPage extends StatelessWidget {
  const ShipmentDetailPage({super.key, required this.listingId});
  final String listingId;

  static bool _open(ListingDetail d) =>
      d.status == 'live' && BigInt.parse(d.remainingCents) > BigInt.zero;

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

  @override
  Widget build(BuildContext c) {
    final copy = InvestorStrings.of(c);
    final listing = c.watch<FinancialScope>().listing(listingId);
    return BlocBuilder<ReadBloc<ListingDetail>, ReadState<ListingDetail>>(
      bloc: listing,
      builder: (c, state) {
        final ready = state is ReadReady<ListingDetail> ? state.value : null;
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
                },
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          body: LayoutBuilder(
            builder: (c, box) => Column(
              children: [
                if (ready != null)
                  // Capped so large text or short screens still leave room below.
                  ConstrainedBox(
                    constraints: BoxConstraints(maxHeight: box.maxHeight * .5),
                    child: _OpportunityOverview(ready),
                  ),
                Expanded(
                  child: InvestorContent(
                    storageKey: const ValueKey('SHP-03'),
                    layout: InvestorPageLayout.detail,
                    child: InvestorReadView(
                      bloc: listing,
                      builder: (d) => _details(c, d),
                    ),
                  ),
                ),
              ],
            ),
          ),
          bottomNavigationBar: ready == null
              ? null
              : SafeArea(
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
                          child: ShehnatButton(
                            label: copy.invest,
                            onPressed: ShipmentDetailPage._open(ready)
                                ? () {
                                    final funding = c.read<FinancialScope>()
                                        .fundingAllocation(listingId).state;
                                    final draft = funding is ReadReady<CurrentFundingAllocation>
                                        ? c.read<InvestmentCalculatorCubit>().draftFor(ready, funding.value)
                                        : null;
                                    c.push('/shipments/$listingId/invest', extra: draft);
                                  }
                                : null,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
        );
      },
    );
  }

  Widget _details(BuildContext c, ListingDetail d) {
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
                _ShareholderTerms(d.listing.shareholder),
            ],
          ),
        ),
        _gap,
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
        if (ShipmentDetailPage._open(d)) ...[
          _gap,
          InvestorReadView(
            bloc: c.watch<FinancialScope>().fundingAllocation(listingId),
            builder: (allocation) => InvestmentCalculator(
              key: ValueKey(d.listing.id), detail: d, funding: allocation,
            ),
          ),
        ],
        _gap,
        _CurrentOpportunityPlan(listingId: listingId),
        _gap,
        ShehnatCallout(
          lead: copy.understandTheRisk,
          tone: ShehnatCalloutTone.attention,
          message:
              '${copy.expectedFiguresAreProjectionsNot} '
              '${InvestorStrings().projectedSaleProceedsAreFor}',
        ),
        if (d.listingNumber case final reference?) ...[
          _gap,
          SelectableText(
            InvestorStrings().listingReference(reference),
            style: Theme.of(c).textTheme.bodySmall,
          ),
        ],
      ],
    );
  }

  ShehnatDisplayValue _money(String label, String cents) =>
      ShehnatDisplayValue(label, usdFromCents(cents), numeric: true);
}

/// The figures that stay on screen while the details scroll.
class _OpportunityOverview extends StatelessWidget {
  const _OpportunityOverview(this.d);
  final ListingDetail d;

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    final text = Theme.of(context).textTheme;
    final tokens = ShehnatTokens.of(context);
    return DecoratedBox(
      key: const Key('opportunity-overview'),
      decoration: BoxDecoration(
        color: tokens.surface,
        border: Border(bottom: BorderSide(color: tokens.line)),
      ),
      child: SafeArea(
        top: false,
        bottom: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: InvestorPageLayout.detail.maximumWidth,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(d.listing.name, style: text.titleMedium),
                  Text('${d.origin} → ${d.destination}', style: text.bodySmall),
                  const SizedBox(height: 4),
                  if (!ShipmentDetailPage._open(d))
                    Text(copy.fundingUnavailable),
                  ShehnatFundingProgress(
                    basisPoints: fundingBasisPoints(
                      d.raisedCents,
                      d.listing.fundingTargetCents,
                    ),
                    label: copy.fundingProgressRoundedDown,
                    unavailableLabel: copy.fundingProgressUnavailable,
                  ),
                  ShehnatMetricGroup(
                    minimumCellWidth: 136,
                    maxColumns: 4,
                    items: [
                      ShehnatDisplayValue(
                        copy.overviewRemaining,
                        usdFromCents(d.remainingCents),
                        numeric: true,
                      ),
                      ShehnatDisplayValue(
                        copy.overviewMinimum,
                        usdFromCents(d.listing.minimumInvestmentCents),
                        numeric: true,
                      ),
                      ShehnatDisplayValue(
                        copy.overviewProfitShare,
                        '${d.listing.investorProfitPct}%',
                        numeric: true,
                      ),
                      ShehnatDisplayValue(
                        copy.overviewCycle,
                        copy.demoCycleDays(d.listing.cycleDays),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Independent current operational projection, not a pinned investment review.
class _CurrentOpportunityPlan extends StatelessWidget {
  const _CurrentOpportunityPlan({required this.listingId});
  final String listingId;

  @override
  Widget build(BuildContext context) => InvestorCompactPanel(
    title: InvestorStrings().currentOperationalShipmentPlan,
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
                    '${progress.stage}',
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
                        ShehnatSectionHeader(title: shipment.name),
                        Text(
                          InvestorStrings().shipmentStage2(
                            '${shipment.number}',
                            '${shipment.stage}',
                          ),
                        ),
                        Text(
                          InvestorStrings().plannedStartDay2(
                            '${shipment.plannedStartDays}',
                          ),
                        ),
                        if (shipment.milestones.isEmpty)
                          Text(InvestorStrings().noRecordedMilestonesForThis),
                        for (final milestone in shipment.milestones)
                          Text(
                            InvestorStrings().stageRecorded(
                              milestone.stage.toString(),
                              formatInstantText(context, milestone.recordedAt),
                            ),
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

// Scope the draft to the authenticated session and listing.
class InvestPage extends StatelessWidget {
  const InvestPage({super.key, required this.listingId, this.calculatorDraft});
  final String listingId;
  final InvestmentCalculatorDraft? calculatorDraft;

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthBloc>().state;
    if (auth is! AuthAuthenticated ||
        !context.read<AuthBloc>().isCurrentSession(auth.account))
      return const SizedBox.shrink();
    final api = context.watch<InvestorApi>();
    final store = context.read<PendingStore>();
    final scope = context.watch<FinancialScope>();
    if (scope.isClosed) return const SizedBox.shrink();
    return _InvestForm(
      key: ValueKey((listingId, scope)),
      scope: scope,
      account: auth.account,
      listingId: listingId,
      api: api,
      store: store,
      calculatorDraft: calculatorDraft,
    );
  }
}

class _InvestForm extends StatefulWidget {
  const _InvestForm({
    super.key,
    required this.listingId,
    required this.api,
    required this.store,
    required this.scope,
    required this.account,
    this.calculatorDraft,
  });
  final String listingId;
  final InvestmentCalculatorDraft? calculatorDraft;
  final InvestorApi api;
  final PendingStore store;
  final FinancialScope scope;
  final SessionAccount account;

  @override
  State<_InvestForm> createState() => _InvestState();
}

class _InvestState extends State<_InvestForm> {
  final _form = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  late final ParticipationBloc _bloc;

  @override
  void initState() {
    super.initState();
    // Prefill only. The existing review still verifies current approved terms,
    // available wallet, minimum, capacity, eligibility and risk consent.
    final draft = widget.calculatorDraft;
    if (draft != null && draft.listingId == widget.listingId &&
        RegExp(r'^[1-9][0-9]{0,9}
      api: widget.api,
      store: widget.store,
      listingId: widget.listingId,
      canDispatch: () {
        final current = access.state;
        return !access.isClosed &&
            current is AccessReady &&
            current.account.id == widget.account.accountId &&
            current.canInvest;
      },
      sessionIsCurrent: () =>
          mounted &&
          !widget.scope.isClosed &&
          auth.isCurrentSession(widget.account),
    );
  }

  @override
  void dispose() {
    unawaited(_bloc.close());
    _amountController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthBloc>();
    if (widget.scope.isClosed || !auth.isCurrentSession(widget.account))
      return const SizedBox.shrink();
    return BlocListener<
      ReadBloc<ParticipationContext>,
      ReadState<ParticipationContext>
    >(
      bloc: widget.scope.participation(widget.listingId),
      listener: (context, state) {
        final current = _bloc.state;
        if (_bloc.isClosed ||
            current.busy ||
            current.pending != null ||
            !current.accepted ||
            current.review == null ||
            current is ParticipationSucceeded)
          return;
        if (state is ReadReady<ParticipationContext> &&
            state.value.pending == null &&
            current.review != state.value.detail.review) {
          _bloc.add(const RiskAcknowledged(false));
        }
      },
      child: BlocConsumer<ParticipationBloc, ParticipationState>(
        bloc: _bloc,
        listenWhen: (previous, current) => current is ParticipationSucceeded,
        listener: (context, state) {
          if (!widget.scope.isClosed) {
            widget.scope.refreshAfterContribution(widget.listingId);
          }
        },
        builder: _buildState,
      ),
    );
  }

  Widget _buildState(BuildContext c, ParticipationState state) {
    if (widget.scope.isClosed ||
        !c.read<AuthBloc>().isCurrentSession(widget.account))
      return const SizedBox.shrink();
    final busy = state.busy;
    final accepted = state.accepted;
    final error = state.error;
    if (state case ParticipationSucceeded(:final receipt)) {
      return JourneyPage(
        id: 'SHP-11',
        illustration: ShehnatArt.portfolio,
        title: InvestorStrings.of(context).contributionConfirmed,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ShehnatReceiptCard(
              title: InvestorStrings.of(c).confirmedContribution,
              amount: ShehnatDisplayValue(
                InvestorStrings.of(c).fundsCommitted,
                usdFromCents(state.pending!.amountCents),
                numeric: true,
              ),
              status: const ShehnatStatusChip(status: ShehnatStatus.funded),
            ),
            _gap,
            if (receipt.replayed) ...[
              const SizedBox(height: 12),
              Text(
                InvestorStrings.of(context).theExistingContributionWasRecovered,
              ),
            ],
            _gap,
            _gap,
            ShehnatButton(
              label: InvestorStrings.of(context).viewInPortfolio,
              illustration: ShehnatArt.portfolio,
              onPressed: () {
                final review = state.pending?.review;
                // Legacy recoveries do not identify an exact historical
                // version. Do not guess a holding or substitute live terms.
                c.go(
                  review == null
                      ? '/portfolio'
                      : _holdingLocation(
                          widget.listingId,
                          versionId: review.listingVersionId,
                        ),
                );
              },
            ),
            const SizedBox(height: 16),
            ShehnatButton(
              label: InvestorStrings.of(context).viewWallet,
              illustration: ShehnatArt.wallet,
              onPressed: () => c.go('/wallet'),
              variant: ShehnatButtonVariant.secondary,
            ),
          ],
        ),
      );
    }
    return PopScope(
      canPop: !busy,
      child: JourneyPage(
        id: 'SHP-11',
        illustration: ShehnatArt.portfolio,
        title: InvestorStrings.of(context).participate,
        refresh: busy
            ? null
            : () => widget.scope
                  .participation(widget.listingId)
                  .add(const ReadRequested()),
        child: InvestorReadView(
          bloc: widget.scope.participation(widget.listingId),
          builder: (data) {
            if (widget.scope.isClosed ||
                !c.read<AuthBloc>().isCurrentSession(widget.account))
              return const SizedBox.shrink();
            if (data.account.id != widget.account.accountId ||
                data.detail.listing.id != widget.listingId) {
              return InvestorNotice(
                message: InvestorStrings.of(c)
                    .infoParticipationIdentityUnavailable,
                tone: ShehnatCalloutTone.attention,
              );
            }
            final pending = state.pending ?? data.pending,
                reviewAmount = pending?.amountCents ?? state.reviewAmount;
            final access = c.watch<AccessBloc>().state;
            final pinned = pending == null ? state.review : pending.review;
            final termsChanged =
                pending == null &&
                pinned != null &&
                pinned != data.detail.review;
            final ownedAccess =
                access is AccessReady &&
                access.account.id == data.account.id &&
                access.party.id == data.party.id &&
                access.canInvest;
            final canReview =
                ownedAccess &&
                data.eligible &&
                data.validWallet &&
                data.detail.status == 'live' &&
                BigInt.parse(data.detail.remainingCents) > BigInt.zero;
            final currentLimitError = pending == null && reviewAmount != null
                ? validateContribution(
                    reviewAmount,
                    data.wallet.walletBalanceCents,
                    data.detail.remainingCents,
                    data.detail.listing.minimumInvestmentCents,
                  )
                : null;
            final showReviewedTerms =
                pinned != null && pinned == data.detail.review;
            final newReviewValid = canReview && currentLimitError == null;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ShehnatHeading(data.detail.listing.name),
                const SizedBox(height: 16),
                ShehnatPanel(
                  child: ShehnatMetricGroup(
                    minimumCellWidth: 136,
                    maxColumns: 2,
                    items: [
                      ShehnatDisplayValue(
                        InvestorStrings.of(context).availableWalletBalance,
                        usdFromCents(data.wallet.walletBalanceCents),
                        numeric: true,
                      ),
                      ShehnatDisplayValue(
                        InvestorStrings.of(context).remainingFunding,
                        usdFromCents(data.detail.remainingCents),
                        numeric: true,
                      ),
                    ],
                  ),
                ),
                _gap,
                if (!ownedAccess || !data.eligible)
                  ShehnatCallout(
                    lead: InvestorStrings.of(context).verificationRequired,
                    message: InvestorStrings.of(context)
                        .anActiveApprovedInvestorAccount,
                  ),
                if (!data.validWallet)
                  ShehnatCallout(
                    lead: InvestorStrings().walletUnavailableForParticipation,
                    message: InvestorStrings().refreshToObtainAValid,
                  ),
                if (!data.wallet.financialExecutionEnabled) ...[
                  ShehnatCallout(
                    lead: InvestorStrings.of(context)
                        .participationIsNotAvailableYet,
                    message: InvestorStrings.of(context)
                        .youCanReviewTheOpportunity,
                  ),
                  const SizedBox(height: 16),
                ],
                if (pending != null) ...[
                  ShehnatCallout(
                    lead: InvestorStrings.of(context).unconfirmedSubmission,
                    message: InvestorStrings.of(context)
                        .aPreviousRequestMayHave,
                  ),
                  const SizedBox(height: 16),
                ],
                if (reviewAmount == null && error != null)
                  ShehnatCallout(
                    lead: InvestorStrings.of(context).notConfirmed,
                    message: error,
                  ),
                if (reviewAmount == null)
                  Form(
                    key: _form,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ShehnatTextField(
                          key: const Key('participation-amount'),
                          label: InvestorStrings.of(context)
                              .participationAmountUsd,
                          controller: _amountController,
                          enabled: canReview && !busy,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          helperText: InvestorStrings.of(context)
                              .minimumUsdYouMayFund(
                                _amount(
                                  data.detail.listing.minimumInvestmentCents,
                                ),
                              ),
                          validator: (v) {
                            try {
                              return validateContribution(
                                centsFromUsd(v ?? ''),
                                data.wallet.walletBalanceCents,
                                data.detail.remainingCents,
                                data.detail.listing.minimumInvestmentCents,
                              );
                            } on FormatException catch (e) {
                              return e.message;
                            }
                          },
                        ),
                        _gap,
                        ShehnatButton(
                          label: InvestorStrings.of(context).reviewContribution,
                          illustration: ShehnatArt.portfolio,
                          onPressed: canReview
                              ? () {
                                  if (_form.currentState!.validate()) {
                                    _bloc.add(
                                      AmountReviewed(
                                        centsFromUsd(_amountController.text),
                                        data.detail.review,
                                      ),
                                    );
                                  }
                                }
                              : null,
                        ),
                      ],
                    ),
                  )
                else ...[
                  if (termsChanged)
                    ShehnatCallout(
                      lead: InvestorStrings.of(context).approvedTermsChanged,
                      message: InvestorStrings.of(context)
                          .editTheAmountAndReview,
                    ),
                  if (pending != null)
                    ShehnatCallout(
                      lead: InvestorStrings.of(context).savedRequest,
                      message: pinned == null
                          ? InvestorStrings.of(context)
                                .legacyRequestRecoveryOnlyNo
                          : InvestorStrings.of(context).retryUsesSavedRequest,
                    ),
                  if (pending == null && !newReviewValid)
                    ShehnatCallout(
                      lead:
                          InvestorStrings().currentFundingOrEligibilityChanged,
                      message: currentLimitError ?? 'Refresh and review an eligible opportunity before confirming.',
                    ),
                  InvestorArtPanel(
                    title: InvestorStrings.of(context).reviewYourContribution,
                    illustration: ShehnatArt.documents,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ShehnatMetricGroup(
                          minimumCellWidth: 136,
                          maxColumns: 1,
                          items: [
                            ShehnatDisplayValue(
                              pending == null
                                  ? InvestorStrings().infoWalletDebit
                                  : InvestorStrings().infoRequestedWalletDebit,
                              usdFromCents(reviewAmount),
                              numeric: true,
                              total: true,
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        if (showReviewedTerms) ...[
                          Text(
                            'Investor share · ${data.detail.listing.investorProfitPct}% of net profit allocated across contributions',
                          ),
                          const SizedBox(height: 12),
                          if (data
                              .detail
                              .listing
                              .shareholder
                              .isShareholderListing)
                            _ShareholderTerms(data.detail.listing.shareholder),
                          Text(
                            'Financial rules · ${data.detail.ruleCode}, revision ${data.detail.ruleRevision}',
                          ),
                        ] else
                          Text(InvestorStrings().originalTermsAreNotAvailable),
                        const SizedBox(height: 12),
                        Text(
                          InvestorStrings.of(context)
                              .noProjectedPayoutIsPromised,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      pending == null
                          ? 'I have reviewed the terms and understand that capital is at risk.'
                          : 'I want to resolve the saved request using its original amount and terms.',
                    ),
                    value: accepted && !termsChanged,
                    onChanged: busy || termsChanged
                        ? null
                        : (v) => _bloc.add(RiskAcknowledged(v ?? false)),
                  ),
                  if (error != null) ...[
                    ShehnatCallout(
                      lead: InvestorStrings.of(context).notConfirmed,
                      message: error,
                    ),
                    const SizedBox(height: 16),
                  ],
                  ShehnatButton(
                    illustration: ShehnatArt.portfolio,
                    label: pending == null
                        ? InvestorStrings.of(context).confirmContribution
                        : InvestorStrings.of(context).retrySameContribution,
                    loading: busy,
                    onPressed:
                        !busy &&
                            accepted &&
                            !termsChanged &&
                            (pending != null || newReviewValid) &&
                            ownedAccess &&
                            data.eligible &&
                            data.wallet.financialExecutionEnabled &&
                            data.validWallet
                        ? () {
                            if (c.read<AccessBloc>().state.canInvest) {
                              _bloc.add(ContributionConfirmed(data));
                            }
                          }
                        : null,
                  ),
                  if (pending == null && !busy)
                    TextButton(
                      onPressed: () => _bloc.add(const AmountEditRequested()),
                      child: Text(InvestorStrings.of(context).editAmount),
                    ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class PortfolioPage extends StatelessWidget {
  const PortfolioPage({
    super.key,
    this.initialGroup = ListingGroup.all,
    this.showPostedStatement = false,
  });
  final ListingGroup initialGroup;
  final bool showPostedStatement;
  @override
  Widget build(BuildContext c) => JourneyPage(
    id: 'INV-01',
    illustration: ShehnatArt.portfolio,
    title: InvestorStrings.of(c).portfolio,
    refresh: () => c.read<FinancialScope>().refreshPortfolioReads(),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showPostedStatement) ...[
          _PostedStatementSection(showHistory: true),
          _gap,
          TextButton(
            onPressed: () => c.go('/portfolio'),
            child: Text(InvestorStrings.of(c).viewHoldings),
          ),
        ],
        InvestorReadView(
          bloc: c.watch<FinancialScope>().portfolio,
          hasMore: (value) => value.hasMore,
          builder: (json) {
            final items = json.items;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PortfolioOverview(portfolio: json),
                const SizedBox(height: 16),
                if (items.isEmpty && !json.hasMore)
                  ShehnatEmptyState(
                    illustration: ShehnatArt.portfolio,
                    title: InvestorStrings.of(c).noContributionsYet,
                    body: InvestorStrings.of(c)
                        .yourConfirmedContributionsWillAppear,
                    action: ShehnatButton(
                      label: InvestorStrings.of(c).exploreOpportunities,
                      illustration: ShehnatArt.shipment,
                      onPressed: () => c.go('/shipments'),
                    ),
                  )
                else
                  HoldingFilter(
                    key: ValueKey((c.read<FinancialScope>(), initialGroup)),
                    portfolio: json,
                    initialGroup: initialGroup,
                    onSelected: (group) => c.go(
                      _portfolioLocation(group, statement: showPostedStatement),
                    ),
                    tile: (h) => Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: ShehnatPanel(
                        title: h.name,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            ShehnatMetricGroup(
                              minimumCellWidth: 136,
                              maxColumns: 1,
                              items: [
                                ShehnatDisplayValue(
                                  InvestorStrings.of(c).infoNetCapital,
                                  usdFromCents(h.netContributedCents),
                                  numeric: true,
                                  total: true,
                                ),
                              ],
                            ),
                            const Divider(),
                            ShehnatMetricGroup(
                              minimumCellWidth: 136,
                              maxColumns: 2,
                              items: [
                                ShehnatDisplayValue(
                                  InvestorStrings.of(c).infoContributed,
                                  usdFromCents(h.contributedCents),
                                  numeric: true,
                                ),
                                ShehnatDisplayValue(
                                  InvestorStrings.of(c).recordedRefunds,
                                  usdFromCents(h.refundedCents),
                                  numeric: true,
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(InvestorStrings.of(c).listingStatus(h.status)),
                            Text(
                              InvestorStrings.of(c).shipmentStage('${h.stage}'),
                            ),
                            const SizedBox(height: 16),
                            ShehnatButton(
                              label: InvestorStrings.of(c).viewContribution,
                              onPressed: () => c.push(
                                _holdingLocation(h.id, versionId: h.versionId),
                              ),
                              variant: ShehnatButtonVariant.secondary,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
        if (!showPostedStatement) ...[
          _gap,
          _PostedStatementSection(showHistory: true, quietForKyc: true),
        ],
      ],
    ),
  );
}

class _PostedStatementSection extends StatelessWidget {
  const _PostedStatementSection({
    required this.showHistory,
    this.quietForKyc = false,
  });
  final bool showHistory, quietForKyc;
  @override
  Widget build(BuildContext c) => InvestorReadView(
    quietForKyc: quietForKyc,
    bloc: c.watch<FinancialScope>().postedReturnsSummary,
    builder: (summary) => InvestorReadView(
      bloc: c.watch<FinancialScope>().postedReturns,
      hasMore: (value) => value.hasMore,
      builder: (returns) => PostedSettlementView(
        summary: summary,
        returns: returns,
        showHistory: showHistory,
        onOpenHolding: (id, versionId) =>
            c.push(_holdingLocation(id, versionId: versionId)),
      ),
    ),
  );
}

String _portfolioLocation(ListingGroup group, {bool statement = false}) {
  final params = <String, String>{
    if (group != ListingGroup.all) 'group': group.name,
    if (statement) 'statement': 'posted',
  };
  return params.isEmpty
      ? '/portfolio'
      : Uri(path: '/portfolio', queryParameters: params).toString();
}

class ShipmentCollectionView extends StatelessWidget {
  const ShipmentCollectionView({super.key, required this.collection});
  final ShipmentCollection? collection;

  @override
  Widget build(BuildContext context) {
    final value = collection;
    if (value == null)
      return Text(InvestorStrings.of(context).collectionInformationUnavailable);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 12),
        Text(InvestorStrings.of(context).collectionStatus(value.label)),
        Text(
          InvestorStrings.of(context).collectionClosed(
            value.closed
                ? InvestorStrings.of(context).yes
                : InvestorStrings.of(context).no,
          ),
        ),
        ShehnatMetricGroup(
          minimumCellWidth: 136,
          maxColumns: 2,
          items: [
            if (value.expectedSaleCents != null)
              ShehnatDisplayValue(
                InvestorStrings.of(context).infoExpectedShipmentSale,
                usdFromCents(value.expectedSaleCents!),
                numeric: true,
              ),
            if (value.invoiceAmountCents != null)
              ShehnatDisplayValue(
                InvestorStrings.of(context).infoConfirmedShipmentInvoice,
                usdFromCents(value.invoiceAmountCents!),
                numeric: true,
              ),
            if (value.receivedCents != null)
              ShehnatDisplayValue(
                InvestorStrings.of(context).infoRecordedShipmentReceipts,
                usdFromCents(value.receivedCents!),
                numeric: true,
              ),
            if (value.approvedShortfallCents != null)
              ShehnatDisplayValue(
                InvestorStrings.of(context).infoApprovedShipmentShortfall,
                usdFromCents(value.approvedShortfallCents!),
                numeric: true,
              ),
            if (value.outstandingCents != null)
              ShehnatDisplayValue(
                InvestorStrings.of(context).infoOutstandingShipmentCollection,
                usdFromCents(value.outstandingCents!),
                numeric: true,
              ),
          ],
        ),
      ],
    );
  }
}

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
      scope
          .progress(listingId, versionId: versionId)
          .add(const ReadRequested());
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
                _gap,
                ShehnatSummaryCard(
                  title: InvestorStrings.of(c).yourContributionRecords,
                  primary: ShehnatDisplayValue(
                    InvestorStrings.of(c).infoNetCapital,
                    usdFromCents(h.netContributedCents),
                    numeric: true,
                  ),
                  metrics: [
                    ShehnatDisplayValue(
                      InvestorStrings.of(c).totalContributed,
                      usdFromCents(h.contributedCents),
                      numeric: true,
                    ),
                    ShehnatDisplayValue(
                      InvestorStrings.of(c).recordedRefunds,
                      usdFromCents(h.refundedCents),
                      numeric: true,
                    ),
                  ],
                  metadata: [
                    InvestorStrings.of(c).yourRecordedContributions,
                    '${InvestorStrings.of(c).lastContribution}: ${formatInstantText(c, h.lastContributionAt)}',
                  ],
                ),
                _gap,
                Text(InvestorStrings.of(c).shipmentStage('${h.stage}')),
                _gap,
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
                _gap,
                _gap,
                ShehnatButton(
                  label: InvestorStrings.of(c).viewListing,
                  onPressed: () => c.push('/shipments/$listingId'),
                  variant: ShehnatButtonVariant.secondary,
                ),
              ],
            );
          },
        ),
        _gap,
        ShehnatSectionHeader(title: InvestorStrings.of(c).shipmentProgress),
        InvestorReadView(
          quietForKyc: true,
          bloc: c.watch<FinancialScope>().progress(
            listingId,
            versionId: versionId,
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
                  InvestorStrings.of(c)
                      .currentApprovedListingStage('${progress.stage}'),
                ),
                InvestorArtPanel(
                  title: InvestorStrings.of(c).shipmentSchedule,
                  illustration: ShehnatArt.shipment,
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
                          InvestorStrings.of(c).fundingBasedForecastUnavailable,
                        )
                      else ...[
                        Text(
                          InvestorStrings.of(c).recordedFundingTime(
                            formatInstantText(c, '${schedule.fundedAt}'),
                          ),
                        ),
                        Text(
                          InvestorStrings.of(c)
                              .revisedExpectedShipmentCompletion(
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
                  ),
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
                              '${shipment.stage}',
                            ),
                          ),
                          Text(
                            InvestorStrings.of(
                              c,
                            ).plannedStartDay('${shipment.plannedStartDays}'),
                          ),
                          Text(InvestorStrings.of(c).recordedMilestones),
                          if (shipment.milestones.isEmpty)
                            Text(InvestorStrings.of(c).noMilestones)
                          else
                            ShehnatTimeline(
                              steps: [
                                for (final milestone in shipment.milestones)
                                  ShehnatMilestone(
                                    title: InvestorStrings.of(c).milestone(
                                      milestone.stage,
                                      formatInstantText(
                                        c,
                                        milestone.recordedAt,
                                      ),
                                    ),
                                    state: ShehnatStepState.done,
                                  ),
                              ],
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
      ],
    ),
  );
}

class WalletPage extends StatelessWidget {
  const WalletPage({super.key});
  @override
  Widget build(BuildContext c) => JourneyPage(
    id: 'WAL-01',
    title: InvestorStrings.of(c).wallet,
    refresh: () => c.read<FinancialScope>().refreshWalletReads(),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InvestorReadView(
          bloc: c.watch<FinancialScope>().wallet,
          builder: (w) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InvestorLedgerKpi(
                label: InvestorStrings.of(c).availableWalletBalance,
                cents: w.walletBalanceCents,
                currency: w.currency,
                signature: true,
                illustration: ShehnatArt.wallet,
              ),
              _gap,
              ShehnatPanel(
                title: InvestorStrings.of(c).separateHolds,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    InvestorLedgerRow(
                      label: InvestorStrings.of(c).withdrawalHold,
                      cents: w.withdrawalHoldCents,
                      currency: w.currency,
                    ),
                    InvestorLedgerRow(
                      label: InvestorStrings.of(c).complianceHold,
                      cents: w.complianceHoldCents,
                      currency: w.currency,
                    ),
                  ],
                ),
              ),
              if (w.withdrawalRestricted)
                ShehnatCallout(
                  lead: InvestorStrings.of(c).withdrawalsRestricted,
                  tone: ShehnatCalloutTone.attention,
                  message: InvestorStrings.of(c).yourAccountCurrentlyHasA,
                ),
            ],
          ),
        ),
        _gap,
        _gap,
        ShehnatSectionHeader(
          title: InvestorStrings.of(c).walletTransactionHistory,
        ),
        const SizedBox(height: 16),
        WalletStatementView(
          key: ObjectKey(c.watch<FinancialScope>().walletStatement),
          quietForKyc: true,
          bloc: c.watch<FinancialScope>().walletStatement,
          onExport: (from, through, format) => c
              .read<InvestorApi>()
              .walletStatement(from: from, through: through, format: format),
        ),
        _gap,
        ShehnatButton(
          label: InvestorStrings.of(c).addFunds,
          illustration: ShehnatArt.addFunds,
          onPressed: c.watch<AccessBloc>().state.canOpenWalletCommands
              ? () => c.push('/wallet/add')
              : null,
          variant: ShehnatButtonVariant.secondary,
        ),
        const SizedBox(height: 12),
        ShehnatButton(
          label: InvestorStrings.of(c).withdraw,
          illustration: ShehnatArt.withdraw,
          onPressed: c.watch<AccessBloc>().state.canOpenWalletCommands
              ? () => c.push('/wallet/withdraw')
              : null,
          variant: ShehnatButtonVariant.secondary,
        ),
      ],
    ),
  );
}
).hasMatch(draft.amountCents)) {
      _amountController.text = usdAmountFromCents(draft.amountCents);
    }
    final auth = context.read<AuthBloc>();
    final access = context.read<AccessBloc>();
    _bloc = ParticipationBloc(
      api: widget.api,
      store: widget.store,
      listingId: widget.listingId,
      canDispatch: () {
        final current = access.state;
        return !access.isClosed &&
            current is AccessReady &&
            current.account.id == widget.account.accountId &&
            current.canInvest;
      },
      sessionIsCurrent: () =>
          mounted &&
          !widget.scope.isClosed &&
          auth.isCurrentSession(widget.account),
    );
  }

  @override
  void dispose() {
    unawaited(_bloc.close());
    _amountController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthBloc>();
    if (widget.scope.isClosed || !auth.isCurrentSession(widget.account))
      return const SizedBox.shrink();
    return BlocListener<
      ReadBloc<ParticipationContext>,
      ReadState<ParticipationContext>
    >(
      bloc: widget.scope.participation(widget.listingId),
      listener: (context, state) {
        final current = _bloc.state;
        if (_bloc.isClosed ||
            current.busy ||
            current.pending != null ||
            !current.accepted ||
            current.review == null ||
            current is ParticipationSucceeded)
          return;
        if (state is ReadReady<ParticipationContext> &&
            state.value.pending == null &&
            current.review != state.value.detail.review) {
          _bloc.add(const RiskAcknowledged(false));
        }
      },
      child: BlocConsumer<ParticipationBloc, ParticipationState>(
        bloc: _bloc,
        listenWhen: (previous, current) => current is ParticipationSucceeded,
        listener: (context, state) {
          if (!widget.scope.isClosed) {
            widget.scope.refreshAfterContribution(widget.listingId);
          }
        },
        builder: _buildState,
      ),
    );
  }

  Widget _buildState(BuildContext c, ParticipationState state) {
    if (widget.scope.isClosed ||
        !c.read<AuthBloc>().isCurrentSession(widget.account))
      return const SizedBox.shrink();
    final busy = state.busy;
    final accepted = state.accepted;
    final error = state.error;
    if (state case ParticipationSucceeded(:final receipt)) {
      return JourneyPage(
        id: 'SHP-11',
        illustration: ShehnatArt.portfolio,
        title: InvestorStrings.of(context).contributionConfirmed,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ShehnatReceiptCard(
              title: InvestorStrings.of(c).confirmedContribution,
              amount: ShehnatDisplayValue(
                InvestorStrings.of(c).fundsCommitted,
                usdFromCents(state.pending!.amountCents),
                numeric: true,
              ),
              status: const ShehnatStatusChip(status: ShehnatStatus.funded),
            ),
            _gap,
            if (receipt.replayed) ...[
              const SizedBox(height: 12),
              Text(
                InvestorStrings.of(context).theExistingContributionWasRecovered,
              ),
            ],
            _gap,
            _gap,
            ShehnatButton(
              label: InvestorStrings.of(context).viewInPortfolio,
              illustration: ShehnatArt.portfolio,
              onPressed: () {
                final review = state.pending?.review;
                // Legacy recoveries do not identify an exact historical
                // version. Do not guess a holding or substitute live terms.
                c.go(
                  review == null
                      ? '/portfolio'
                      : _holdingLocation(
                          widget.listingId,
                          versionId: review.listingVersionId,
                        ),
                );
              },
            ),
            const SizedBox(height: 16),
            ShehnatButton(
              label: InvestorStrings.of(context).viewWallet,
              illustration: ShehnatArt.wallet,
              onPressed: () => c.go('/wallet'),
              variant: ShehnatButtonVariant.secondary,
            ),
          ],
        ),
      );
    }
    return PopScope(
      canPop: !busy,
      child: JourneyPage(
        id: 'SHP-11',
        illustration: ShehnatArt.portfolio,
        title: InvestorStrings.of(context).participate,
        refresh: busy
            ? null
            : () => widget.scope
                  .participation(widget.listingId)
                  .add(const ReadRequested()),
        child: InvestorReadView(
          bloc: widget.scope.participation(widget.listingId),
          builder: (data) {
            if (widget.scope.isClosed ||
                !c.read<AuthBloc>().isCurrentSession(widget.account))
              return const SizedBox.shrink();
            if (data.account.id != widget.account.accountId ||
                data.detail.listing.id != widget.listingId) {
              return InvestorNotice(
                message: InvestorStrings.of(c)
                    .infoParticipationIdentityUnavailable,
                tone: ShehnatCalloutTone.attention,
              );
            }
            final pending = state.pending ?? data.pending,
                reviewAmount = pending?.amountCents ?? state.reviewAmount;
            final access = c.watch<AccessBloc>().state;
            final pinned = pending == null ? state.review : pending.review;
            final termsChanged =
                pending == null &&
                pinned != null &&
                pinned != data.detail.review;
            final ownedAccess =
                access is AccessReady &&
                access.account.id == data.account.id &&
                access.party.id == data.party.id &&
                access.canInvest;
            final canReview =
                ownedAccess &&
                data.eligible &&
                data.validWallet &&
                data.detail.status == 'live' &&
                BigInt.parse(data.detail.remainingCents) > BigInt.zero;
            final currentLimitError = pending == null && reviewAmount != null
                ? validateContribution(
                    reviewAmount,
                    data.wallet.walletBalanceCents,
                    data.detail.remainingCents,
                    data.detail.listing.minimumInvestmentCents,
                  )
                : null;
            final showReviewedTerms =
                pinned != null && pinned == data.detail.review;
            final newReviewValid = canReview && currentLimitError == null;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ShehnatHeading(data.detail.listing.name),
                const SizedBox(height: 16),
                ShehnatPanel(
                  child: ShehnatMetricGroup(
                    minimumCellWidth: 136,
                    maxColumns: 2,
                    items: [
                      ShehnatDisplayValue(
                        InvestorStrings.of(context).availableWalletBalance,
                        usdFromCents(data.wallet.walletBalanceCents),
                        numeric: true,
                      ),
                      ShehnatDisplayValue(
                        InvestorStrings.of(context).remainingFunding,
                        usdFromCents(data.detail.remainingCents),
                        numeric: true,
                      ),
                    ],
                  ),
                ),
                _gap,
                if (!ownedAccess || !data.eligible)
                  ShehnatCallout(
                    lead: InvestorStrings.of(context).verificationRequired,
                    message: InvestorStrings.of(context)
                        .anActiveApprovedInvestorAccount,
                  ),
                if (!data.validWallet)
                  ShehnatCallout(
                    lead: InvestorStrings().walletUnavailableForParticipation,
                    message: InvestorStrings().refreshToObtainAValid,
                  ),
                if (!data.wallet.financialExecutionEnabled) ...[
                  ShehnatCallout(
                    lead: InvestorStrings.of(context)
                        .participationIsNotAvailableYet,
                    message: InvestorStrings.of(context)
                        .youCanReviewTheOpportunity,
                  ),
                  const SizedBox(height: 16),
                ],
                if (pending != null) ...[
                  ShehnatCallout(
                    lead: InvestorStrings.of(context).unconfirmedSubmission,
                    message: InvestorStrings.of(context)
                        .aPreviousRequestMayHave,
                  ),
                  const SizedBox(height: 16),
                ],
                if (reviewAmount == null && error != null)
                  ShehnatCallout(
                    lead: InvestorStrings.of(context).notConfirmed,
                    message: error,
                  ),
                if (reviewAmount == null)
                  Form(
                    key: _form,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ShehnatTextField(
                          key: const Key('participation-amount'),
                          label: InvestorStrings.of(context)
                              .participationAmountUsd,
                          controller: _amountController,
                          enabled: canReview && !busy,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          helperText: InvestorStrings.of(context)
                              .minimumUsdYouMayFund(
                                _amount(
                                  data.detail.listing.minimumInvestmentCents,
                                ),
                              ),
                          validator: (v) {
                            try {
                              return validateContribution(
                                centsFromUsd(v ?? ''),
                                data.wallet.walletBalanceCents,
                                data.detail.remainingCents,
                                data.detail.listing.minimumInvestmentCents,
                              );
                            } on FormatException catch (e) {
                              return e.message;
                            }
                          },
                        ),
                        _gap,
                        ShehnatButton(
                          label: InvestorStrings.of(context).reviewContribution,
                          illustration: ShehnatArt.portfolio,
                          onPressed: canReview
                              ? () {
                                  if (_form.currentState!.validate()) {
                                    _bloc.add(
                                      AmountReviewed(
                                        centsFromUsd(_amountController.text),
                                        data.detail.review,
                                      ),
                                    );
                                  }
                                }
                              : null,
                        ),
                      ],
                    ),
                  )
                else ...[
                  if (termsChanged)
                    ShehnatCallout(
                      lead: InvestorStrings.of(context).approvedTermsChanged,
                      message: InvestorStrings.of(context)
                          .editTheAmountAndReview,
                    ),
                  if (pending != null)
                    ShehnatCallout(
                      lead: InvestorStrings.of(context).savedRequest,
                      message: pinned == null
                          ? InvestorStrings.of(context)
                                .legacyRequestRecoveryOnlyNo
                          : InvestorStrings.of(context).retryUsesSavedRequest,
                    ),
                  if (pending == null && !newReviewValid)
                    ShehnatCallout(
                      lead:
                          InvestorStrings().currentFundingOrEligibilityChanged,
                      message: currentLimitError ?? 'Refresh and review an eligible opportunity before confirming.',
                    ),
                  InvestorArtPanel(
                    title: InvestorStrings.of(context).reviewYourContribution,
                    illustration: ShehnatArt.documents,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ShehnatMetricGroup(
                          minimumCellWidth: 136,
                          maxColumns: 1,
                          items: [
                            ShehnatDisplayValue(
                              pending == null
                                  ? InvestorStrings().infoWalletDebit
                                  : InvestorStrings().infoRequestedWalletDebit,
                              usdFromCents(reviewAmount),
                              numeric: true,
                              total: true,
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        if (showReviewedTerms) ...[
                          Text(
                            'Investor share · ${data.detail.listing.investorProfitPct}% of net profit allocated across contributions',
                          ),
                          const SizedBox(height: 12),
                          if (data
                              .detail
                              .listing
                              .shareholder
                              .isShareholderListing)
                            _ShareholderTerms(data.detail.listing.shareholder),
                          Text(
                            'Financial rules · ${data.detail.ruleCode}, revision ${data.detail.ruleRevision}',
                          ),
                        ] else
                          Text(InvestorStrings().originalTermsAreNotAvailable),
                        const SizedBox(height: 12),
                        Text(
                          InvestorStrings.of(context)
                              .noProjectedPayoutIsPromised,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      pending == null
                          ? 'I have reviewed the terms and understand that capital is at risk.'
                          : 'I want to resolve the saved request using its original amount and terms.',
                    ),
                    value: accepted && !termsChanged,
                    onChanged: busy || termsChanged
                        ? null
                        : (v) => _bloc.add(RiskAcknowledged(v ?? false)),
                  ),
                  if (error != null) ...[
                    ShehnatCallout(
                      lead: InvestorStrings.of(context).notConfirmed,
                      message: error,
                    ),
                    const SizedBox(height: 16),
                  ],
                  ShehnatButton(
                    illustration: ShehnatArt.portfolio,
                    label: pending == null
                        ? InvestorStrings.of(context).confirmContribution
                        : InvestorStrings.of(context).retrySameContribution,
                    loading: busy,
                    onPressed:
                        !busy &&
                            accepted &&
                            !termsChanged &&
                            (pending != null || newReviewValid) &&
                            ownedAccess &&
                            data.eligible &&
                            data.wallet.financialExecutionEnabled &&
                            data.validWallet
                        ? () {
                            if (c.read<AccessBloc>().state.canInvest) {
                              _bloc.add(ContributionConfirmed(data));
                            }
                          }
                        : null,
                  ),
                  if (pending == null && !busy)
                    TextButton(
                      onPressed: () => _bloc.add(const AmountEditRequested()),
                      child: Text(InvestorStrings.of(context).editAmount),
                    ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class PortfolioPage extends StatelessWidget {
  const PortfolioPage({
    super.key,
    this.initialGroup = ListingGroup.all,
    this.showPostedStatement = false,
  });
  final ListingGroup initialGroup;
  final bool showPostedStatement;
  @override
  Widget build(BuildContext c) => JourneyPage(
    id: 'INV-01',
    illustration: ShehnatArt.portfolio,
    title: InvestorStrings.of(c).portfolio,
    refresh: () => c.read<FinancialScope>().refreshPortfolioReads(),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showPostedStatement) ...[
          _PostedStatementSection(showHistory: true),
          _gap,
          TextButton(
            onPressed: () => c.go('/portfolio'),
            child: Text(InvestorStrings.of(c).viewHoldings),
          ),
        ],
        InvestorReadView(
          bloc: c.watch<FinancialScope>().portfolio,
          hasMore: (value) => value.hasMore,
          builder: (json) {
            final items = json.items;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PortfolioOverview(portfolio: json),
                const SizedBox(height: 16),
                if (items.isEmpty && !json.hasMore)
                  ShehnatEmptyState(
                    illustration: ShehnatArt.portfolio,
                    title: InvestorStrings.of(c).noContributionsYet,
                    body: InvestorStrings.of(c)
                        .yourConfirmedContributionsWillAppear,
                    action: ShehnatButton(
                      label: InvestorStrings.of(c).exploreOpportunities,
                      illustration: ShehnatArt.shipment,
                      onPressed: () => c.go('/shipments'),
                    ),
                  )
                else
                  HoldingFilter(
                    key: ValueKey((c.read<FinancialScope>(), initialGroup)),
                    portfolio: json,
                    initialGroup: initialGroup,
                    onSelected: (group) => c.go(
                      _portfolioLocation(group, statement: showPostedStatement),
                    ),
                    tile: (h) => Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: ShehnatPanel(
                        title: h.name,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            ShehnatMetricGroup(
                              minimumCellWidth: 136,
                              maxColumns: 1,
                              items: [
                                ShehnatDisplayValue(
                                  InvestorStrings.of(c).infoNetCapital,
                                  usdFromCents(h.netContributedCents),
                                  numeric: true,
                                  total: true,
                                ),
                              ],
                            ),
                            const Divider(),
                            ShehnatMetricGroup(
                              minimumCellWidth: 136,
                              maxColumns: 2,
                              items: [
                                ShehnatDisplayValue(
                                  InvestorStrings.of(c).infoContributed,
                                  usdFromCents(h.contributedCents),
                                  numeric: true,
                                ),
                                ShehnatDisplayValue(
                                  InvestorStrings.of(c).recordedRefunds,
                                  usdFromCents(h.refundedCents),
                                  numeric: true,
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(InvestorStrings.of(c).listingStatus(h.status)),
                            Text(
                              InvestorStrings.of(c).shipmentStage('${h.stage}'),
                            ),
                            const SizedBox(height: 16),
                            ShehnatButton(
                              label: InvestorStrings.of(c).viewContribution,
                              onPressed: () => c.push(
                                _holdingLocation(h.id, versionId: h.versionId),
                              ),
                              variant: ShehnatButtonVariant.secondary,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
        if (!showPostedStatement) ...[
          _gap,
          _PostedStatementSection(showHistory: true, quietForKyc: true),
        ],
      ],
    ),
  );
}

class _PostedStatementSection extends StatelessWidget {
  const _PostedStatementSection({
    required this.showHistory,
    this.quietForKyc = false,
  });
  final bool showHistory, quietForKyc;
  @override
  Widget build(BuildContext c) => InvestorReadView(
    quietForKyc: quietForKyc,
    bloc: c.watch<FinancialScope>().postedReturnsSummary,
    builder: (summary) => InvestorReadView(
      bloc: c.watch<FinancialScope>().postedReturns,
      hasMore: (value) => value.hasMore,
      builder: (returns) => PostedSettlementView(
        summary: summary,
        returns: returns,
        showHistory: showHistory,
        onOpenHolding: (id, versionId) =>
            c.push(_holdingLocation(id, versionId: versionId)),
      ),
    ),
  );
}

String _portfolioLocation(ListingGroup group, {bool statement = false}) {
  final params = <String, String>{
    if (group != ListingGroup.all) 'group': group.name,
    if (statement) 'statement': 'posted',
  };
  return params.isEmpty
      ? '/portfolio'
      : Uri(path: '/portfolio', queryParameters: params).toString();
}

class ShipmentCollectionView extends StatelessWidget {
  const ShipmentCollectionView({super.key, required this.collection});
  final ShipmentCollection? collection;

  @override
  Widget build(BuildContext context) {
    final value = collection;
    if (value == null)
      return Text(InvestorStrings.of(context).collectionInformationUnavailable);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 12),
        Text(InvestorStrings.of(context).collectionStatus(value.label)),
        Text(
          InvestorStrings.of(context).collectionClosed(
            value.closed
                ? InvestorStrings.of(context).yes
                : InvestorStrings.of(context).no,
          ),
        ),
        ShehnatMetricGroup(
          minimumCellWidth: 136,
          maxColumns: 2,
          items: [
            if (value.expectedSaleCents != null)
              ShehnatDisplayValue(
                InvestorStrings.of(context).infoExpectedShipmentSale,
                usdFromCents(value.expectedSaleCents!),
                numeric: true,
              ),
            if (value.invoiceAmountCents != null)
              ShehnatDisplayValue(
                InvestorStrings.of(context).infoConfirmedShipmentInvoice,
                usdFromCents(value.invoiceAmountCents!),
                numeric: true,
              ),
            if (value.receivedCents != null)
              ShehnatDisplayValue(
                InvestorStrings.of(context).infoRecordedShipmentReceipts,
                usdFromCents(value.receivedCents!),
                numeric: true,
              ),
            if (value.approvedShortfallCents != null)
              ShehnatDisplayValue(
                InvestorStrings.of(context).infoApprovedShipmentShortfall,
                usdFromCents(value.approvedShortfallCents!),
                numeric: true,
              ),
            if (value.outstandingCents != null)
              ShehnatDisplayValue(
                InvestorStrings.of(context).infoOutstandingShipmentCollection,
                usdFromCents(value.outstandingCents!),
                numeric: true,
              ),
          ],
        ),
      ],
    );
  }
}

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
      scope
          .progress(listingId, versionId: versionId)
          .add(const ReadRequested());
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
                _gap,
                ShehnatSummaryCard(
                  title: InvestorStrings.of(c).yourContributionRecords,
                  primary: ShehnatDisplayValue(
                    InvestorStrings.of(c).infoNetCapital,
                    usdFromCents(h.netContributedCents),
                    numeric: true,
                  ),
                  metrics: [
                    ShehnatDisplayValue(
                      InvestorStrings.of(c).totalContributed,
                      usdFromCents(h.contributedCents),
                      numeric: true,
                    ),
                    ShehnatDisplayValue(
                      InvestorStrings.of(c).recordedRefunds,
                      usdFromCents(h.refundedCents),
                      numeric: true,
                    ),
                  ],
                  metadata: [
                    InvestorStrings.of(c).yourRecordedContributions,
                    '${InvestorStrings.of(c).lastContribution}: ${formatInstantText(c, h.lastContributionAt)}',
                  ],
                ),
                _gap,
                Text(InvestorStrings.of(c).shipmentStage('${h.stage}')),
                _gap,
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
                _gap,
                _gap,
                ShehnatButton(
                  label: InvestorStrings.of(c).viewListing,
                  onPressed: () => c.push('/shipments/$listingId'),
                  variant: ShehnatButtonVariant.secondary,
                ),
              ],
            );
          },
        ),
        _gap,
        ShehnatSectionHeader(title: InvestorStrings.of(c).shipmentProgress),
        InvestorReadView(
          quietForKyc: true,
          bloc: c.watch<FinancialScope>().progress(
            listingId,
            versionId: versionId,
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
                  InvestorStrings.of(c)
                      .currentApprovedListingStage('${progress.stage}'),
                ),
                InvestorArtPanel(
                  title: InvestorStrings.of(c).shipmentSchedule,
                  illustration: ShehnatArt.shipment,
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
                          InvestorStrings.of(c).fundingBasedForecastUnavailable,
                        )
                      else ...[
                        Text(
                          InvestorStrings.of(c).recordedFundingTime(
                            formatInstantText(c, '${schedule.fundedAt}'),
                          ),
                        ),
                        Text(
                          InvestorStrings.of(c)
                              .revisedExpectedShipmentCompletion(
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
                  ),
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
                              '${shipment.stage}',
                            ),
                          ),
                          Text(
                            InvestorStrings.of(
                              c,
                            ).plannedStartDay('${shipment.plannedStartDays}'),
                          ),
                          Text(InvestorStrings.of(c).recordedMilestones),
                          if (shipment.milestones.isEmpty)
                            Text(InvestorStrings.of(c).noMilestones)
                          else
                            ShehnatTimeline(
                              steps: [
                                for (final milestone in shipment.milestones)
                                  ShehnatMilestone(
                                    title: InvestorStrings.of(c).milestone(
                                      milestone.stage,
                                      formatInstantText(
                                        c,
                                        milestone.recordedAt,
                                      ),
                                    ),
                                    state: ShehnatStepState.done,
                                  ),
                              ],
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
      ],
    ),
  );
}

class WalletPage extends StatelessWidget {
  const WalletPage({super.key});
  @override
  Widget build(BuildContext c) => JourneyPage(
    id: 'WAL-01',
    title: InvestorStrings.of(c).wallet,
    refresh: () => c.read<FinancialScope>().refreshWalletReads(),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InvestorReadView(
          bloc: c.watch<FinancialScope>().wallet,
          builder: (w) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InvestorLedgerKpi(
                label: InvestorStrings.of(c).availableWalletBalance,
                cents: w.walletBalanceCents,
                currency: w.currency,
                signature: true,
                illustration: ShehnatArt.wallet,
              ),
              _gap,
              ShehnatPanel(
                title: InvestorStrings.of(c).separateHolds,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    InvestorLedgerRow(
                      label: InvestorStrings.of(c).withdrawalHold,
                      cents: w.withdrawalHoldCents,
                      currency: w.currency,
                    ),
                    InvestorLedgerRow(
                      label: InvestorStrings.of(c).complianceHold,
                      cents: w.complianceHoldCents,
                      currency: w.currency,
                    ),
                  ],
                ),
              ),
              if (w.withdrawalRestricted)
                ShehnatCallout(
                  lead: InvestorStrings.of(c).withdrawalsRestricted,
                  tone: ShehnatCalloutTone.attention,
                  message: InvestorStrings.of(c).yourAccountCurrentlyHasA,
                ),
            ],
          ),
        ),
        _gap,
        _gap,
        ShehnatSectionHeader(
          title: InvestorStrings.of(c).walletTransactionHistory,
        ),
        const SizedBox(height: 16),
        WalletStatementView(
          key: ObjectKey(c.watch<FinancialScope>().walletStatement),
          quietForKyc: true,
          bloc: c.watch<FinancialScope>().walletStatement,
          onExport: (from, through, format) => c
              .read<InvestorApi>()
              .walletStatement(from: from, through: through, format: format),
        ),
        _gap,
        ShehnatButton(
          label: InvestorStrings.of(c).addFunds,
          illustration: ShehnatArt.addFunds,
          onPressed: c.watch<AccessBloc>().state.canOpenWalletCommands
              ? () => c.push('/wallet/add')
              : null,
          variant: ShehnatButtonVariant.secondary,
        ),
        const SizedBox(height: 12),
        ShehnatButton(
          label: InvestorStrings.of(c).withdraw,
          illustration: ShehnatArt.withdraw,
          onPressed: c.watch<AccessBloc>().state.canOpenWalletCommands
              ? () => c.push('/wallet/withdraw')
              : null,
          variant: ShehnatButtonVariant.secondary,
        ),
      ],
    ),
  );
}
