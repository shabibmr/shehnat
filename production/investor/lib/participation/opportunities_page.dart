import 'package:shehnat_investor/widgets/card_quantities.dart';
import 'package:shehnat_investor/widgets/opportunity_card.dart';
import 'package:shehnat_investor/widgets/kyc_required.dart';
import 'package:shehnat_investor/widgets/investor_art_panel.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';


import 'package:shehnat_investor/features/discovery/data/discovery_repository.dart';
import 'package:shehnat_investor/features/discovery/presentation/bloc/discovery_bloc.dart';
import 'package:shehnat_investor/features/discovery/presentation/bloc/discovery_event.dart';
import 'package:shehnat_investor/features/discovery/presentation/bloc/discovery_state.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart'
    show
        BlocConsumer,
        BlocProvider,
        ReadContext,
        WatchContext;
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/widgets/investor_feedback.dart';

import 'package:shehnat_investor/features/authentication/domain/repositories/session_repository.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_state.dart';
import 'package:shehnat_investor/features/investor_data/presentation/financial_scope.dart';


import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_bloc.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_event.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_state.dart';
import 'data.dart' show PortfolioData;
import 'journey_page.dart';

class OpportunitiesPage extends StatelessWidget {
  const OpportunitiesPage({super.key});
  @override
  Widget build(BuildContext c) {
    final authBloc = c.watch<AuthBloc>();
    final auth = authBloc.state;
    if (auth is! AuthAuthenticated || !authBloc.isCurrentSession(auth.account)) {
      return const SizedBox.shrink();
    }
    final api = c.watch<InvestorApi>();
    final account = auth.account;
    final bloc = c.read<AuthBloc>();
    final session = c.read<SessionRepository?>();
    final scope = c.watch<FinancialScope>();
    if (scope.isClosed) return const SizedBox.shrink();
    return BlocProvider<DiscoveryBloc>.value(
      key: ObjectKey(scope),
      value: scope.discovery(
        () => DiscoveryBloc(
          DiscoveryRepository(api),
          isCurrent: () {
            final now = bloc.state;
            return !scope.isClosed &&
                now is AuthAuthenticated &&
                bloc.isCurrentSession(account) &&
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

/// Ascending orders for Explore; [newest] keeps the server's order.
enum _Sort { newest, cycle }

class _DiscoveryView extends StatefulWidget {
  const _DiscoveryView();
  @override
  State<_DiscoveryView> createState() => _DiscoveryViewState();
}

class _DiscoveryViewState extends State<_DiscoveryView> {
  final _search = TextEditingController();
  bool _showFilters = false;
  _Sort _sort = _Sort.newest;
  late final ReadBloc<PortfolioData> _portfolio;

  // Explore hides what the investor already holds, so it needs every page of
  // holdings, not only the first.
  void _readAllHoldings(ReadState<PortfolioData> state) {
    if (state case ReadReady(:final value, pageError: null)
        when value.hasMore) {
      _portfolio.add(const ReadMoreRequested());
    }
  }

  @override
  void initState() {
    super.initState();
    _portfolio = context.read<FinancialScope>().portfolio;
    _readAllHoldings(_portfolio.state);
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
  Widget build(BuildContext c) =>
      BlocConsumer<ReadBloc<PortfolioData>, ReadState<PortfolioData>>(
        bloc: _portfolio,
        listener: (_, holdings) => _readAllHoldings(holdings),
        builder: (c, holdings) => _explore(c, holdings),
      );

  // A sort is only right over every page, not only the loaded ones.
  void _readAllListings(DiscoveryState state) {
    if (_sort != _Sort.newest &&
        !state.loading &&
        !state.loadingMore &&
        !state.pageFailed &&
        !state.refreshFailed &&
        (state.data?.hasMore ?? false)) {
      context.read<DiscoveryBloc>().add(const DiscoveryMoreRequested());
    }
  }

  Widget _explore(
    BuildContext c,
    ReadState<PortfolioData> holdings,
  ) => BlocConsumer<DiscoveryBloc, DiscoveryState>(
    listener: (_, state) => _readAllListings(state),
    builder: (c, state) {
      final bloc = c.read<DiscoveryBloc>();
      final data = state.data;
      final options = state.options;
      final filters = state.filters;
      // If holdings cannot be read, everything stays listed.
      final held = <String>{
        if (holdings case ReadReady(:final value))
          for (final item in value.items) item.id.toLowerCase(),
      };
      final checking = switch (holdings) {
        ReadLoading() => true,
        ReadReady(:final value, pageError: null) => value.hasMore,
        _ => false,
      };
      final listings = [
        if (data != null && !checking)
          for (final item in data.listings)
            if (!held.contains(item.id.toLowerCase())) item,
      ];
      if (_sort == _Sort.cycle) {
        listings.sort((a, b) => a.cycleDays.compareTo(b.cycleDays));
      }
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
                    query: query ?? _search.text,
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
        title: InvestorStrings.of(context).navExplore,
        pullToRefresh: true,
        refresh: () {
          bloc.add(const DiscoveryRefreshRequested());
          _portfolio.add(const ReadRequested(silent: true));
        },
        actions: [
          if (options != null)
            PopupMenuButton<_Sort>(
              key: const Key('discovery-sort'),
              tooltip: InvestorStrings.of(context).sortOpportunities,
              icon: const Icon(Icons.sort),
              initialValue: _sort,
              onSelected: (sort) {
                setState(() => _sort = sort);
                _readAllListings(bloc.state);
              },
              itemBuilder: (context) {
                final copy = InvestorStrings.of(context);
                return [
                  for (final (value, label) in [
                    (_Sort.newest, copy.sortNewest),
                    (_Sort.cycle, copy.sortByCycle),
                  ])
                    CheckedPopupMenuItem(
                      value: value,
                      checked: value == _sort,
                      child: Text(label),
                    ),
                ];
              },
            ),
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
            if (state.loading || (data != null && checking))
              const InvestorLoading(),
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
            if (state.refreshFailed) ...[
              InvestorNotice(
                message: InvestorStrings.of(context).discoveryRefreshFailed,
                tone: ShehnatCalloutTone.attention,
              ),
              ShehnatButton(
                label: InvestorStrings.of(context).retry,
                onPressed: () => bloc.add(const DiscoveryRefreshRequested()),
                variant: ShehnatButtonVariant.secondary,
              ),
            ],
            if (data != null && !checking) ...[
              if (listings.isEmpty)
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
                      for (final (index, item) in listings.indexed)
                        SizedBox(
                          key: ValueKey(item.id),
                          width: width,
                          child: DetailReadLease(
                            listingId: item.id,
                            child: OpportunityCard(
                              item,
                              quantities: CardQuantities(
                                [
                                  for (final card in listings)
                                    (listingId: card.id, versionId: null),
                                ],
                                index,
                                hideEmpty: true,
                              ),
                              categoryName:
                                  data.options.categories[item.categoryId],
                              origin:
                                  data.options.countries[item.originCountryId],
                              destination: data
                                  .options
                                  .countries[item.destinationCountryId],
                            ),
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
              if (data.hasMore && !state.refreshFailed)
                ShehnatButton(
                  label: state.pageFailed
                      ? InvestorStrings.of(context).retryMoreOpportunities
                      : InvestorStrings.of(context).loadMoreOpportunities,
                  onPressed: state.loadingMore || state.loading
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
