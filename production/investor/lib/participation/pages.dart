import 'package:shehnat_investor/features/portfolio/presentation/recorded_investment_journey.dart';
import 'package:shehnat_investor/features/portfolio/presentation/holding_filter.dart';
import 'package:shehnat_investor/features/portfolio/presentation/portfolio_overview.dart';
import 'package:shehnat_investor/features/portfolio/presentation/posted_statement.dart';
import 'package:shehnat_investor/features/portfolio/domain/listing_group.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_bloc.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_state.dart';
import 'package:shehnat_investor/l10n/instant_format.dart';

import 'dart:async';

import 'package:shehnat_investor/features/activity/presentation/account_activity_panel.dart';
import 'package:shehnat_investor/features/discovery/data/discovery_repository.dart';
import 'package:shehnat_investor/features/discovery/presentation/opportunity_widgets.dart';
import 'package:shehnat_investor/features/discovery/presentation/bloc/discovery_bloc.dart';
import 'package:shehnat_investor/features/discovery/presentation/bloc/discovery_event.dart';
import 'package:shehnat_investor/features/discovery/presentation/bloc/discovery_state.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart'
    show BlocBuilder, BlocConsumer, BlocListener, BlocProvider, ReadContext, WatchContext;
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_event.dart';
import 'package:go_router/go_router.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/models/records.dart';
import 'package:shehnat_investor/money.dart';
import 'package:shehnat_investor/widgets/investor_feedback.dart';
import 'package:shehnat_investor/widgets/investor_companion.dart';
import 'package:shehnat_investor/features/home/presentation/home_overview.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_state.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_bloc.dart';
import 'package:shehnat_investor/features/activity/domain/account_event.dart';
import 'package:shehnat_investor/widgets/investor_financial.dart';
import 'package:shehnat_investor/widgets/investor_layout.dart';
import 'package:shehnat_investor/widgets/investor_funding_progress.dart';
import 'package:shehnat_investor/demo/demo_controls.dart';
import 'package:shehnat_investor/widgets/trade_art.dart';

import 'package:shehnat_investor/features/participation/presentation/bloc/participation_bloc.dart';
import 'package:shehnat_investor/widgets/investor_dimensions.dart';
import 'package:shehnat_investor/features/participation/presentation/contribution_review_widgets.dart';
import 'package:shehnat_investor/features/participation/presentation/bloc/participation_event.dart';
import 'package:shehnat_investor/features/participation/presentation/bloc/participation_state.dart';
import 'package:shehnat_investor/features/authentication/domain/repositories/session_repository.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_state.dart';
import 'package:shehnat_investor/features/investor_data/presentation/financial_scope.dart';

import 'package:shehnat_investor/features/wallet_statement/presentation/wallet_statement_view.dart';

import 'submission.dart';
import 'data.dart' show ShipmentCollection, PortfolioData, Holding, ParticipationContext;

String _amount(String cents) => usdAmountFromCents(cents);
const _gap = SizedBox(height: 24);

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
          Text(InvestorStrings.of(context).treasuryStandInUsd(_amount(terms.standInCents!))),
        if (terms.standInBps != null)
          Text(
            InvestorStrings.of(context).standInShareOfFunding(_bpsPercent(terms.standInBps!)),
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
  });
  final String id, title;
  final ShehnatArt? illustration;
  final Widget child;
  final VoidCallback? refresh;
  @override
  Widget build(BuildContext c) => Scaffold(
    key: Key('screen-$id'),
    appBar: AppBar(
      title: Semantics(header: true, child: Text(title)),
      actions: [
        if (refresh != null)
          IconButton(
            tooltip: InvestorStrings.of(c).refresh,
            onPressed: refresh,
            icon: const Icon(Icons.refresh),
          ),
      ],
    ),
    body: InvestorContent(
      storageKey: ValueKey('$id:$title'),
      maxWidth: const {'DASH-01', 'SHP-01', 'INV-01', 'WAL-01'}.contains(id)
          ? 1120 : 720,
      child: illustration == null ? child : Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(alignment: AlignmentDirectional.centerStart,
            child: ShehnatIllustration(illustration!, size: 64)),
          const SizedBox(height: ShehnatSpace.space1),
          child,
        ],
      ),
    ),
  );
}

class _ListingTile extends StatefulWidget {
  const _ListingTile(this.listing,{super.key,this.categoryName,this.origin,this.destination,this.showFunding=false});
  final ListingSummary listing;
  final String? categoryName,origin,destination;
  final bool showFunding;
  @override
  State<_ListingTile> createState()=>_ListingTileState();
}
class _ListingTileState extends State<_ListingTile>{
  bool expanded=false;
  @override
  Widget build(BuildContext c){
    final listing=widget.listing;
    final copy=InvestorStrings.of(c);
    final show=widget.showFunding||expanded;
    return Padding(padding:const EdgeInsets.only(bottom:12),child:ShehnatPanel(
      child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        LayoutBuilder(builder:(context,box){
          final art=CommodityArt(name:listing.name,categoryName:widget.categoryName);
          final title=Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text(listing.name,style:Theme.of(c).textTheme.titleMedium),
            if(widget.categoryName case final category? when category.trim().isNotEmpty)
              Text(copy.productCategory(category)),
            if(listing.shareholder.isShareholderListing)Text(copy.shareholderListing2),
            if(listing.shareholder.depositWaived)Text(copy.depositWaived2),
          ]);
          if(box.maxWidth<260||MediaQuery.textScalerOf(c).scale(16)>22){
            return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[art,title]);
          }
          return Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
            art,const SizedBox(width:12),Expanded(child:title),
          ]);
        }),
        const SizedBox(height:ShehnatSpace.space1),
        OpportunityRoute(origin:widget.origin,destination:widget.destination),
        OpportunityMinimumCycle(cents:listing.minimumInvestmentCents,days:listing.cycleDays),
        Text(copy.exploreCycleCaution),
        if(show)
          DetailReadLease(key:ValueKey((listing.id,'card-funding')),listingId:listing.id,
            child:InvestorReadView(bloc:c.watch<FinancialScope>().fundingAllocation(listing.id),
              builder:(allocation){
                final p=allocation.progress;
                return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
                  Text(p.status=='live'&&BigInt.parse(p.remainingCents)>BigInt.zero?copy.fundingOpen:copy.fundingUnavailable),
                  OpportunityFunding(raised:p.raisedCents,target:p.targetCents),
                  InvestorPairedGroup(
                    first:InvestorMoneyFact(label:copy.fundsRaised,cents:p.raisedCents,currency:'USD'),
                    second:InvestorMoneyFact(label:copy.remainingFunding,cents:p.remainingCents,currency:'USD')),
                ]);
              }))
        else Text(copy.exploreFundingNotLoaded),
        if(!widget.showFunding)TextButton(onPressed:()=>setState(()=>expanded=!expanded),
          child:Text(expanded?copy.exploreHideFunding:copy.exploreLoadFunding)),
        Text(copy.welcomeRisk,style:Theme.of(c).textTheme.bodySmall),
        const SizedBox(height:8),
        ShehnatButton(label:copy.viewOpportunity,onPressed:()=>c.push(
          Uri(pathSegments:['','shipments',listing.id]).toString()),variant:ShehnatButtonVariant.secondary),
      ])));
  }
}

class HomePage extends StatelessWidget {
  const HomePage({super.key});
  @override
  Widget build(BuildContext c) {
    final auth=c.watch<AuthBloc>();
    final session=auth.state;
    if(session is! AuthAuthenticated || !auth.isCurrentSession(session.account)) {
      return const SizedBox.shrink();
    }
    final scope=c.watch<FinancialScope>();
    if(scope.isClosed)return const SizedBox.shrink();
    final copy=InvestorStrings.of(c);
    return JourneyPage(
      id:'DASH-01',title:copy.overview,
      refresh:(){
        scope.refreshDashboardReads();
        final portfolio=scope.portfolio.state;
        if(portfolio is ReadReady<PortfolioData>){
          for(final holding in portfolio.value.items.where((h)=>h.status=='live').take(3)){
            scope.progress(holding.id,versionId:holding.versionId).add(const ReadRequested());
          }
        }
      },
      child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        const InvestorCompanionHeader(showAction:false),
        _gap,
        const HomeNextAction(),
        _gap,
        HomeWalletOverview(key:ObjectKey(scope)),
        _gap,
        const _DashboardActions(),
        _gap,
        InvestorReadView<PortfolioData>(bloc:scope.portfolio,builder:(p)=>_HomeHoldings(portfolio:p)),
        _gap,
        const HomePostedOverview(),
        _gap,
        const _HomeLatestNotice(),
        const AccountActivityPanel(),
        _gap,
        RecentWalletActivityView(bloc:scope.recentWalletActivity,onViewStatement:()=>c.go('/wallet')),
        _gap,
        if(c.read<DemoEntry?>() case final entry? when entry.showInvitation)...[
          DemoInvitationCard(onPressed:entry.enter),_gap,
        ],
        ShehnatHeading(copy.exploreOpportunities),
        const SizedBox(height:16),
        InvestorReadView(bloc:scope.listings,builder:(items)=>items.isEmpty
          ? ShehnatEmptyState(illustration:ShehnatArt.shipment,title:copy.noOpportunitiesAvailable,
              body:copy.newApprovedOpportunitiesWillAppear)
          : Column(children:[for(final item in items.take(3))
              DetailReadLease(key:ValueKey(item.id),listingId:item.id,child:_ListingTile(item,key:ValueKey(item.id),showFunding:true))])),
        ShehnatButton(label:copy.viewAllOpportunities,illustration:ShehnatArt.shipment,
          variant:ShehnatButtonVariant.secondary,onPressed:()=>c.go('/shipments')),
      ]),
    );
  }
}

class _HomeHoldings extends StatelessWidget{
  const _HomeHoldings({required this.portfolio});
  final PortfolioData portfolio;
  @override
  Widget build(BuildContext c){
    final copy=InvestorStrings.of(c);
    final p=portfolio;
    final summary=p.summary;
    final counts=summary?.statusCounts;
    final gross=summary?.contributedCents??p.loadedContributedCents;
    final refunds=summary?.refundedCents??p.loadedRefundedCents;
    final net=(BigInt.parse(gross)-BigInt.parse(refunds)).toString();
    final active=p.items.where((h)=>h.status=='live').toList();
    final knownEmpty=summary?.holdingCount=='0'||(summary==null&&!p.hasMore&&p.items.isEmpty);
    return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      ShehnatPanel(title:summary==null?copy.loadedPortfolioTitle:copy.accountPortfolioTitle,
        illustration:ShehnatArt.portfolio,
        child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          InvestorLedgerKpi(label:copy.homeContributionLabel,cents:net,currency:'USD',
            source:summary==null?copy.loadedPortfolioTitle:copy.accountPortfolioTitle),
          InvestorPairedGroup(first:InvestorMoneyFact(label:copy.homeGrossLabel,cents:gross,currency:'USD'),
            second:InvestorMoneyFact(label:copy.homeRefundLabel,cents:refunds,currency:'USD')),
          Text(copy.contributionsLessRefundsNotOutstanding),
          if(summary==null)Text(copy.portfolioLoadedScope),
          if(summary==null&&p.hasMore)Text(copy.partialSummaryMoreHoldingsAre),
          if(summary!=null)Text(copy.accountHoldingCount(summary.holdingCount)),
          if(counts!=null)...[
            Text(copy.activeHoldingCount(counts.live)),
            Text(copy.completedHoldingCount(counts.completed)),
            Text(copy.holdingsWithOtherListingStatuses(counts.other)),
          ],
          Text(copy.holdingsShown('${p.items.length}')),
          if(knownEmpty)Text(copy.homeNoHoldings),
          Wrap(spacing:8,runSpacing:4,children:[
            TextButton(onPressed:()=>c.go('/portfolio?group=active'),child:Text(copy.viewActiveHoldings)),
            TextButton(onPressed:()=>c.go('/portfolio?group=completed'),child:Text(copy.viewCompletedHoldings)),
            TextButton(onPressed:()=>c.go('/portfolio?group=cancelled'),child:Text(copy.viewCancelledHoldings)),
            TextButton(onPressed:()=>c.go('/portfolio'),child:Text(copy.viewAllHoldings)),
          ]),
        ])),
      const SizedBox(height:ShehnatSpace.space2),
      ShehnatPanel(title:copy.homeActiveTitle,illustration:ShehnatArt.shipment,
        child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Text(copy.homeActiveLoaded),
          if(active.isEmpty)Text(copy.homeNoActiveLoaded),
          for(final holding in active.take(3))
            DetailReadLease(listingId:holding.id,child:_HomeHoldingRow(holding:holding)),
          Text(copy.homeOperationalScope),
          Text(copy.homeNoSettlementSchedule),
        ])),
    ]);
  }
}

class _HomeHoldingRow extends StatelessWidget{
  const _HomeHoldingRow({required this.holding});
  final Holding holding;
  @override
  Widget build(BuildContext c){
    final copy=InvestorStrings.of(c);
    return Padding(padding:const EdgeInsets.symmetric(vertical:8),
      child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        Text(holding.name,style:Theme.of(c).textTheme.titleMedium),
        InvestorReadView(bloc:c.watch<FinancialScope>().progress(holding.id,versionId:holding.versionId),
          builder:(progress){
            // Historical revision reads must match the holding. The repository
            // already validates identity; don't infer an operational date.
            final when=progress.schedule?.revisedExpectedAt;
            return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
              Text(copy.homeStage(progress.stage)),
              Text(when==null?copy.homeOperationalDateUnavailable:copy.homeOperationalDate(when)),
              for(final shipment in progress.shipments)
                for(final milestone in shipment.milestones.where((m)=>m.stage==shipment.stage))
                  Text(copy.stageRecorded(milestone.stage.toString(),milestone.recordedAt)),
            ]);
          }),
        TextButton(onPressed:()=>c.go(_holdingLocation(holding.id,versionId:holding.versionId)),
          child:Text(copy.homeOpenHolding)),
      ]));
  }
}

class _HomeLatestNotice extends StatelessWidget{
  const _HomeLatestNotice();
  @override
  Widget build(BuildContext c){
    final copy=InvestorStrings.of(c);
    return BlocBuilder<ReadBloc<List<AccountEvent>>,ReadState<List<AccountEvent>>>(
      bloc:c.watch<FinancialScope>().activity,builder:(context,state){
        if(state is! ReadReady<List<AccountEvent>>)return const SizedBox.shrink();
        final notices=state.value.where((e)=>e.kind==AccountEventKind.inbox);
        if(notices.isEmpty)return const SizedBox.shrink();
        return Padding(padding:const EdgeInsets.only(bottom:ShehnatSpace.space2),
          child:ShehnatPanel(title:copy.homeLatestNotice,illustration:ShehnatArt.notification,
            child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
              Text(formatUtcInstant(context,notices.first.occurredAt)),
              TextButton(onPressed:()=>c.go('/profile/notifications'),child:Text(copy.homeOpenLatestNotice)),
            ])));
      });
  }
}

/// Navigation only: retains the same wallet-command access condition as WalletPage.
class _DashboardActions extends StatelessWidget {
  const _DashboardActions();

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    final access = context.watch<AccessBloc>().state;
    final auth = context.watch<AuthBloc>();
    final session = auth.state;
    final allowed = access is AccessReady && session is AuthAuthenticated &&
        auth.isCurrentSession(session.account) && access.account.id == session.account.accountId &&
        access.canOpenWalletCommands;
    final wallet = context.watch<FinancialScope>().wallet;
    return BlocBuilder<ReadBloc<WalletSnapshot>,ReadState<WalletSnapshot>>(
      bloc:wallet,builder:(context,state){
    final canWithdraw = allowed && state is ReadReady<WalletSnapshot> &&
        !state.value.withdrawalRestricted; // Request options are checked by the withdrawal screen.
    final actions = [
      if (allowed)
      ShehnatQuickAction(label: copy.addFunds,
        icon: Icons.add_circle_outline,
        illustration: ShehnatArt.addFunds,
        onPressed: () => context.push('/wallet/add')),
      if (canWithdraw)
      ShehnatQuickAction(label: copy.withdraw,
        icon: Icons.arrow_upward,
        illustration: ShehnatArt.withdraw,
        onPressed: () => context.push('/wallet/withdraw')),
      ShehnatQuickAction(label: copy.browseShipmentsShortcut,
        icon: Icons.inventory_2_outlined,
        illustration: ShehnatArt.container,
        onPressed: () => context.go('/shipments')),
      ShehnatQuickAction(label: copy.openPortfolioShortcut,
        icon: Icons.pie_chart_outline,
        illustration: ShehnatArt.portfolio,
        onPressed: () => context.go('/portfolio')),
    ];
    return LayoutBuilder(builder: (context, box) {
      final columns = box.maxWidth >= 640 &&
          MediaQuery.textScalerOf(context).scale(16) <= 22 ? 4 : 2;
      final width = (box.maxWidth - (columns - 1) * ShehnatSpace.space1) / columns;
      return Wrap(
        spacing: ShehnatSpace.space1,
        runSpacing: ShehnatSpace.space1,
        children: [
          for (final action in actions) SizedBox(width: width, child: action),
        ],
      );
    });
    });
  }
}

class ShipmentsPage extends StatelessWidget {
  const ShipmentsPage({super.key});
  @override
  Widget build(BuildContext c) {
    final auth = c.watch<AuthBloc>().state;
    if (auth is! AuthAuthenticated || !c.read<AuthBloc>().isCurrentSession(auth.account)) return const SizedBox.shrink();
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
  @override
  void initState() {
    super.initState();
    _search.text = context.read<DiscoveryBloc>().state.filters.query;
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
          DropdownMenuItem(value: '', child: Text(InvestorStrings.of(context).all)),
          for (final entry in options.entries)
            DropdownMenuItem(value: entry.key, child: Text(entry.value)),
        ],
        onChanged: onChange,
      );
      return JourneyPage(
        id: 'SHP-01',
        title: InvestorStrings.of(context).opportunities,
        refresh: () => bloc.add(const DiscoveryRefreshRequested()),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              key:const Key('discovery-search'),controller:_search,maxLength:100,
              decoration:InputDecoration(labelText:InvestorStrings.of(context).searchOpportunities,
                prefixIcon:const Icon(Icons.search),counterText:''),
              textInputAction:TextInputAction.search,onChanged:(v)=>change(query:v)),
            if(options!=null)LayoutBuilder(builder:(context,box){
              final copy=InvestorStrings.of(context);
              final count=[filters.category,filters.origin,filters.destination].where((v)=>v!=null).length;
              if(box.maxWidth<640||MediaQuery.textScalerOf(context).scale(16)>22){
                return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
                  OutlinedButton.icon(icon:const Icon(Icons.tune),label:Text(copy.searchAndFilters),
                    onPressed:()async{
                      FocusScope.of(context).unfocus();
                      final selected=await showModalBottomSheet<DiscoveryFilters>(
                        context:context,isScrollControlled:true,
                        builder:(_)=>DiscoveryFilterSheet(options:options,initial:bloc.state.filters));
                      if(!mounted||bloc.isClosed||!bloc.isCurrent()||selected==null)return;
                      _search.text=selected.query;
                      bloc.add(DiscoveryFiltersChanged(selected));
                    }),
                  Text(copy.exploreActiveFilters(count)),
                  if(filters!=allOpportunities)TextButton(onPressed:(){_search.clear();change(clear:true);},
                    child:Text(copy.clearFilters)),
                ]);
              }
              return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
                Text(copy.searchAndFilters,style:Theme.of(context).textTheme.titleSmall),
                const SizedBox(height:8),
                Row(children:[
                  Expanded(child:filter(copy.category,options.categories,filters.category,(v)=>change(category:v))),
                  const SizedBox(width:8),
                  Expanded(child:filter(copy.originCountry,options.countries,filters.origin,(v)=>change(origin:v))),
                  const SizedBox(width:8),
                  Expanded(child:filter(copy.destinationCountry,options.countries,filters.destination,(v)=>change(destination:v))),
                ]),
                TextButton(onPressed:(){_search.clear();change(clear:true);},child:Text(copy.clearFilters)),
              ]);
            }),
            if (state.loading) const InvestorLoading(),
            if (state.failed) ...[
              ShehnatCallout(
                lead: InvestorStrings.of(context).unableToLoad,
                message: InvestorStrings.of(context).refreshToRetryShipmentDiscovery,
              ),
              ShehnatButton(
                label: InvestorStrings.of(context).retry,
                onPressed: () => bloc.add(const DiscoveryRefreshRequested()),
              ),
            ],
            if (data != null) ...[
              Text(InvestorStrings.of(context).opportunitiesShown('${data.listings.length}')),
              if (data.hasMore)
                Text(InvestorStrings.of(context).moreMatchingOpportunitiesAreAvailable),
              if (data.listings.isEmpty)
                ShehnatEmptyState(
                  illustration: ShehnatArt.shipment,
                  title: filters == allOpportunities
                      ? InvestorStrings.of(context).noOpportunitiesAvailable
                      : InvestorStrings.of(context).noMatchingOpportunities,
                  body: InvestorStrings.of(context).refreshOrChangeYourFilters,
                ),
              for (final item in data.listings)
                _ListingTile(
                  item,key:ValueKey(item.id),
                  categoryName:data.options.categories[item.categoryId],
                  origin:data.options.countries[item.originCountryId],
                  destination:data.options.countries[item.destinationCountryId],
                ),
              if (state.pageFailed)
                InvestorNotice(
                  message:
                      InvestorStrings.of(context).unableToLoadMoreOpportunities,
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

class ShipmentDetailPage extends StatelessWidget {
  const ShipmentDetailPage({super.key, required this.listingId});
  final String listingId;
  @override
  Widget build(BuildContext c) {
    final auth=c.watch<AuthBloc>();
    final session=auth.state;
    if(session is! AuthAuthenticated||!auth.isCurrentSession(session.account)||c.watch<FinancialScope>().isClosed)return const SizedBox.shrink();
    return JourneyPage(
    id: 'SHP-03',
    title: InvestorStrings.of(c).opportunityDetails,
        refresh: () {
      final scope = c.read<FinancialScope>();
      scope.listing(listingId).add(const ReadRequested());
      scope.fundingAllocation(listingId).add(const ReadRequested());
      scope.progress(listingId).add(const ReadRequested());
    },
    child: InvestorReadView(
      bloc: c.watch<FinancialScope>().listing(listingId),
      builder: (d) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(alignment:AlignmentDirectional.centerStart,
            child:CommodityArt(name:d.listing.name,size:112)),
          Text(d.listing.name, style: Theme.of(c).textTheme.headlineSmall),
          const SizedBox(height: 8),
          Text(InvestorStrings.of(c).exploreIllustrationScope),
          OpportunityRoute(origin:d.origin,destination:d.destination),
          OpportunityMinimumCycle(cents:d.listing.minimumInvestmentCents,days:d.listing.cycleDays),
          Text(InvestorStrings.of(c).exploreCycleCaution),
          InvestorNotice(message:InvestorStrings.of(c).welcomeRisk,tone:ShehnatCalloutTone.attention),
          SelectableText(InvestorStrings.of(c).approvedTermsReference(d.approvedVersionId)),
          Text(InvestorStrings.of(c).exploreTermsScope),
          _gap,
          ShehnatPanel(
            title: InvestorStrings().routeAndLogistics,
            illustration: ShehnatArt.shipment,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ShehnatDataGrid(maxColumns: 2, children: [
                  ShehnatFact(InvestorStrings().approvedOriginCountry(d.origin), separator: ': '),
                  ShehnatFact(InvestorStrings().approvedDestinationCountry(d.destination), separator: ': '),
                ]),
                const SizedBox(height: 12),
                Text(InvestorStrings().theseAreTheCountriesRecorded),
                ShehnatCallout(message: InvestorStrings().detailedRouteFreightTransportAnd),
              ],
            ),
          ),
          if (d.listingNumber case final reference?)
            SelectableText(InvestorStrings().listingReference(reference)),
          _gap,
          ShehnatPanel(
            title: InvestorStrings.of(c).fundingOverview, illustration: ShehnatArt.wallet,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  d.status == 'live' &&
                          BigInt.parse(d.remainingCents) > BigInt.zero
                      ? InvestorStrings.of(c).fundingOpen
                      : InvestorStrings.of(c).fundingUnavailable,
                ),
                ShehnatFundingProgress(
                  basisPoints: fundingBasisPoints(d.raisedCents, d.listing.fundingTargetCents),
                  label: InvestorStrings.of(c).fundingProgressRoundedDown,
                  unavailableLabel: InvestorStrings.of(c).fundingProgressUnavailable,
                ),
                const SizedBox(height: 8),
                ShehnatDataGrid(children: [
                  _line(c, InvestorStrings.of(c).fundingTarget, d.listing.fundingTargetCents),
                  _line(c, InvestorStrings.of(c).fundsRaised, d.raisedCents),
                  _line(c, InvestorStrings.of(c).remainingFunding, d.remainingCents),
                ]),
              ],
            ),
          ),
          _gap,
          ShehnatPanel(
            title: InvestorStrings.of(c).participationTerms, illustration: ShehnatArt.portfolio,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ShehnatDataGrid(maxColumns: 2, children: [
                  ShehnatFact(InvestorStrings.of(c).investorShareOfNetProfit(d.listing.investorProfitPct)),
                ]),
                const SizedBox(height: 8),
                const SizedBox(height: 12),
                if (!d.listing.shareholder.depositWaived)
                  Text(
                    InvestorStrings.of(c).dealBrokerDepositOfThe(d.listing.managerCapitalPct),
                  ),
                if (d.listing.shareholder.isShareholderListing)
                  _ShareholderTerms(d.listing.shareholder),
              ],
            ),
          ),
          _gap,
          ShehnatPanel(title:InvestorStrings.of(c).exploreProjectionTitle,
            child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
              InvestorPairedGroup(first:InvestorMoneyFact(label:InvestorStrings.of(c).fundingTarget,cents:d.listing.fundingTargetCents,currency:'USD'),
                second:InvestorMoneyFact(label:InvestorStrings.of(c).exploreExpectedSaleLabel,cents:d.listing.expectedSaleCents,currency:'USD')),
              InvestorMoneyFact(label:InvestorStrings.of(c).exploreExpectedMarginLabel,
                cents:(BigInt.parse(d.listing.expectedSaleCents)-BigInt.parse(d.listing.fundingTargetCents)).toString(),currency:'USD'),
              Text(InvestorStrings.of(c).expectedSaleMinusExpectedCost),
              Text(InvestorStrings.of(c).projectedSaleProceedsAreFor),
            ])),
          _gap,
          ShehnatCallout(
            lead: InvestorStrings.of(c).understandTheRisk,
            tone: ShehnatCalloutTone.attention,
            message: InvestorStrings.of(c).expectedFiguresAreProjectionsNot,
          ),
          const SizedBox(height: 16),
          ShehnatPanel(
            title: InvestorStrings().riskAndComplianceInformation, illustration: ShehnatArt.documents,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(InvestorStrings().theGeneralCapitalRiskWarning),
                Text(InvestorStrings().projectedSaleProceedsAreFor),
                Text(InvestorStrings().investmentSpecificRiskDisclosuresDetailed),
                Text(InvestorStrings.of(c).exploreRuleCaution),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(
            InvestorStrings.of(c).financialRulesRevision(d.ruleCode, '${d.ruleRevision}'),
            style: Theme.of(c).textTheme.bodySmall,
          ),
          _gap,
          Text(InvestorStrings.of(c).exploreReviewGate),
          if(!c.watch<AccessBloc>().state.canInvest)Text(InvestorStrings.of(c).explorePermissionRequired),
          ShehnatButton(
            label: InvestorStrings.of(c).reviewParticipation, illustration: ShehnatArt.portfolio,
            onPressed:
                d.status == 'live' &&
                    BigInt.parse(d.remainingCents) > BigInt.zero
                ? () => c.push(Uri(pathSegments:['','shipments',listingId,'invest']).toString())
                : null,
          ),
          _gap,
          ShehnatPanel(
            title: InvestorStrings().currentFundingAllocation, illustration: ShehnatArt.wallet,
            child: InvestorReadView(
              bloc: c.watch<FinancialScope>().fundingAllocation(listingId),
              builder: (allocation) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  OpportunityFunding(raised:allocation.progress.raisedCents,target:allocation.progress.targetCents),
                  _line(c, 'Current target', allocation.progress.targetCents),
                  _line(c, 'Current net raised', allocation.progress.raisedCents),
                  _line(c, 'Current remaining', allocation.progress.remainingCents),
                  if (allocation.depositWaived) ...[
                    Text(InvestorStrings().brokerDepositRequirementWaived),
                    _line(c, 'Required Treasury stand-in', allocation.treasuryStandInCents!),
                  ] else
                    _line(c, 'Required broker deposit', allocation.progress.managerDepositCents),
                  Text(InvestorStrings().currentFundingProjectionReadSeparately),
                ],
              ),
            ),
          ),
          _gap,
          ShehnatPanel(
            title: InvestorStrings().commodityDetails, illustration: ShehnatArt.container,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(InvestorStrings().productCategoryReference(d.listing.categoryId)),
                Text(InvestorStrings().approvedItemDescriptionsQuantitiesAnd),
              ],
            ),
          ),
          _gap,
          OpportunityUnavailableDisclosure(title:InvestorStrings.of(c).exploreCounterpartyTitle,
            message:InvestorStrings.of(c).exploreCounterpartyUnavailable),
          OpportunityUnavailableDisclosure(title:InvestorStrings.of(c).exploreDocumentsTitle,
            message:InvestorStrings.of(c).exploreDocumentsUnavailable),
          _CurrentOpportunityPlan(listingId: listingId),
        ],
      ),
    ),
  );
  }
  Widget _line(BuildContext context, String label, String cents) =>
    ShehnatFact(InvestorStrings.of(context).labelUsdAmount(label, _amount(cents)));
}

/// Independent current operational projection, not a pinned investment review.
class _CurrentOpportunityPlan extends StatelessWidget {
  const _CurrentOpportunityPlan({required this.listingId});
  final String listingId;

  @override
  Widget build(BuildContext context) => ShehnatPanel(
    title: InvestorStrings().currentOperationalShipmentPlan, illustration: ShehnatArt.shipment,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(InvestorStrings().currentOperationalInformationIsRead),
        Text(InvestorStrings.of(context).exploreNoLiveTracking),
        const SizedBox(height: 12),
        InvestorReadView(
          bloc: context.watch<FinancialScope>().progress(listingId),
          builder: (progress) {
            final schedule = progress.schedule;
            final original = progress.originalCycleDays ?? schedule?.originalCycleDays;
            final effective = progress.effectiveCycleDays ?? schedule?.effectiveCycleDays;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(InvestorStrings().currentOperationalStage('${progress.stage}')),
                Text(InvestorStrings().expectedCostUsd(_amount(progress.expectedCostCents))),
                Text(InvestorStrings().expectedSaleUsd(_amount(progress.expectedSaleCents))),
                Text(InvestorStrings().expectedListingMarginUsd(_amount(progress.expectedMarginCents))),
                Text(InvestorStrings().expectedSaleMinusExpectedCost),
                Text(InvestorStrings().recordedPaidExpensesUsd2(_amount(progress.paidExpenseCents))),
                Text(InvestorStrings().recordedReceivedSalesUsd2(_amount(progress.receivedSaleCents))),
                Text(InvestorStrings().shipmentWideOperationalAmountsAre2),
                Text(InvestorStrings().operationalCompletionIsNotA),
                if (original != null)
                  Text(InvestorStrings().originalPlannedCycleDays2(original.toString())),
                if (effective != null)
                  Text(InvestorStrings().effectivePlannedCycleDays2(effective.toString())),
                if (schedule == null || schedule.fundedAt == null)
                  Text(InvestorStrings().fundingBasedShipmentForecastUnavailable)
                else ...[
                  Text(InvestorStrings().recordedFundingTime2('${schedule.fundedAt}')),
                  Text(InvestorStrings().expectedOperationalCompletion('${schedule.revisedExpectedAt}')),
                  if (schedule.late)
                    ShehnatCallout(message: InvestorStrings().theServerReportsTheOperational),
                ],
                if (progress.shipments.isEmpty)
                  Text(InvestorStrings().noShipmentMilestonesReturned),
                for (final shipment in progress.shipments)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(shipment.name),
                        Text(InvestorStrings().shipmentStage2('${shipment.number}', '${shipment.stage}')),
                        Text(InvestorStrings().plannedStartDay2('${shipment.plannedStartDays}')),
                        if (shipment.milestones.isEmpty)
                          Text(InvestorStrings().noRecordedMilestonesForThis),
                        for (final milestone in shipment.milestones)
                          Text(InvestorStrings().stageRecorded(milestone.stage.toString(), milestone.recordedAt)),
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
  const InvestPage({super.key, required this.listingId});
  final String listingId;

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthBloc>().state;
    if (auth is! AuthAuthenticated || !context.read<AuthBloc>().isCurrentSession(auth.account)) return const SizedBox.shrink();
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
  });
  final String listingId;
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
    final auth = context.read<AuthBloc>();
    final access = context.read<AccessBloc>();
    _bloc = ParticipationBloc(
      api: widget.api,
      store: widget.store,
      listingId: widget.listingId,
      canDispatch: () {
        final current = access.state;
        return !access.isClosed && current is AccessReady &&
            current.account.id == widget.account.accountId && current.canInvest;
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
    if (widget.scope.isClosed || !auth.isCurrentSession(widget.account)) {
      return const SizedBox.shrink();
    }
    final reader = widget.scope.participation(widget.listingId);
    return BlocListener<ReadBloc<ParticipationContext>, ReadState<ParticipationContext>>(
      bloc: reader,
      listener: (context, state) {
        // A stale fresh review loses its acknowledgement, even if a later
        // read happens to restore the earlier revision. Recovery keeps its
        // original intent and separate explicit acknowledgement.
        final current = _bloc.state;
        if (_bloc.isClosed || current.busy || current.pending != null ||
            !current.accepted || current.review == null ||
            current is ParticipationSucceeded) return;
        if (state is ReadReady<ParticipationContext> &&
            state.value.pending == null && current.review != state.value.detail.review) {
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
    if(widget.scope.isClosed||!c.read<AuthBloc>().isCurrentSession(widget.account))return const SizedBox.shrink();
    final copy = InvestorStrings.of(c);
    final busy = state.busy;
    final accepted = state.accepted;
    final error = state.error;
    if (state case ParticipationSucceeded(:final receipt)) {
      return JourneyPage(
        id: 'SHP-11', illustration: ShehnatArt.portfolio,
        title: InvestorStrings.of(context).contributionConfirmed,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ContributionStep(label:copy.contributionStepReceipt,art:InvestorDimension.success),
            Text(copy.contributionReceiptHint),
            _gap,
            InvestorLedgerKpi(
              label: InvestorStrings.of(context).fundsCommitted,
              cents: state.pending!.amountCents,
              currency: 'USD',
              source: InvestorStrings.of(context).confirmedContribution,
              signature: true,
              illustration: ShehnatArt.documents,
            ),
            _gap,
            ShehnatHeading(copy.contributionReceiptScope),
            SelectableText(InvestorStrings.of(c).contributionReference(receipt.contributionId)),
            const SizedBox(height: 12),
            SelectableText(InvestorStrings.of(c).ledgerReference(receipt.journalId)),
            const SizedBox(height: 12),
            SelectableText(InvestorStrings().listingReference(widget.listingId)),
            if (state.pending?.review case final reviewed?) ...[
              SelectableText(InvestorStrings().submittedReviewRevision(reviewed.listingVersionId)),
              SelectableText(InvestorStrings().submittedRuleRevision(reviewed.ruleCode, '${reviewed.ruleRevision}')),
              Text(InvestorStrings().theseAreTheReferencesSent),
            ] else
              Text(InvestorStrings().originalReviewReferenceUnavailableFor),
            if (receipt.replayed) ...[
              const SizedBox(height: 12),
              Text(
                InvestorStrings.of(context).theExistingContributionWasRecovered,
              ),
            ],
            _gap,
            ShehnatCallout(
              message: InvestorStrings.of(context).thisConfirmationRecordsAnInternal,
            ),
            _gap,
            ShehnatButton(
              label: InvestorStrings.of(context).viewInPortfolio, illustration: ShehnatArt.portfolio,
              onPressed: () {
                final review = state.pending?.review;
                // Legacy recoveries do not identify an exact historical
                // version. Do not guess a holding or substitute live terms.
                c.go(review == null ? '/portfolio' :
                    _holdingLocation(widget.listingId, versionId: review.listingVersionId));
              },
            ),
            const SizedBox(height: 16),
            ShehnatButton(
              label: InvestorStrings.of(context).viewWallet, illustration: ShehnatArt.wallet,
              onPressed: () => c.go('/wallet'),
              variant: ShehnatButtonVariant.secondary,
            ),
          ],
        ),
      );
    }
    if (busy) {
      // An in-memory intent exists before persistence is proved. Do not label
      // it as a saved request or show a success/retry action during processing.
      return PopScope(canPop:false, child:JourneyPage(
        id:'SHP-11', title:copy.participate,
        child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          ContributionStep(label:copy.contributionStepProcessing,art:InvestorDimension.pending),
          if(state.reviewAmount case final amount?)
            InvestorMoneyFact(label:copy.contributionReviewAmountLabel,cents:amount,currency:'USD'),
          const InvestorLoading(showLabel:false),
          InvestorNotice(message:copy.contributionProcessingHint),
        ]),
      ));
    }
    return PopScope(
      canPop: !busy,
      child: JourneyPage(
        id: 'SHP-11', illustration: ShehnatArt.portfolio,
        title: InvestorStrings.of(context).participate,
        refresh: busy
            ? null
            : () => widget.scope
                  .participation(widget.listingId)
                  .add(const ReadRequested()),
        child: Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          BlocBuilder<ReadBloc<ParticipationContext>,ReadState<ParticipationContext>>(
            bloc:widget.scope.participation(widget.listingId),builder:(context,read){
              if(read is! ReadFailed<ParticipationContext>)return const SizedBox.shrink();
              return InvestorNotice(message:copy.contributionPendingRefreshHint);
            }),
          InvestorReadView(
          bloc: widget.scope.participation(widget.listingId),
          builder: (data) {
            if (widget.scope.isClosed || !c.read<AuthBloc>().isCurrentSession(widget.account)) {
              return const SizedBox.shrink();
            }
            if (data.account.id != widget.account.accountId ||
                data.detail.listing.id != widget.listingId) {
              return InvestorNotice(message:copy.contributionIdentityUnavailable,
                tone:ShehnatCalloutTone.attention);
            }
            final pending = state.pending ?? data.pending,
                reviewAmount = pending?.amountCents ?? state.reviewAmount;
            final access = c.watch<AccessBloc>().state;
            final pinned = pending == null ? state.review : pending.review;
            final termsChanged =
                pending == null &&
                pinned != null &&
                pinned != data.detail.review;
            final ownedAccess = access is AccessReady &&
                access.account.id == data.account.id && access.party.id == data.party.id && access.canInvest;
            final canReview =
                ownedAccess && data.eligible &&
                data.validWallet &&
                data.detail.status == 'live' &&
                BigInt.parse(data.detail.remainingCents) > BigInt.zero;
            final currentLimitError = pending == null && reviewAmount != null
                ? validateContribution(reviewAmount, data.wallet.walletBalanceCents,
                    data.detail.remainingCents, data.detail.listing.minimumInvestmentCents)
                : null;
            final showReviewedTerms = pinned != null && pinned == data.detail.review;
            final newReviewValid = canReview && currentLimitError == null;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ShehnatHeading(data.detail.listing.name),
                ContributionStep(label:pending!=null?copy.contributionStepRecovery:
                  reviewAmount==null?copy.contributionStepAmount:copy.contributionStepReview,
                  art:pending!=null?InvestorDimension.recovery:InvestorDimension.contribution),
                const SizedBox(height: 16),
                ContributionLimits(data:data),
                if(pending==null)Text(copy.contributionReviewHint),
                _gap,
                if (!ownedAccess || !data.eligible)
                  ShehnatCallout(
                    lead: InvestorStrings.of(context).verificationRequired,
                    message: InvestorStrings.of(context).anActiveApprovedInvestorAccount,
                  ),
                if (!data.validWallet)
                  ShehnatCallout(lead: InvestorStrings().walletUnavailableForParticipation,
                    message: InvestorStrings().refreshToObtainAValid),
                if (!data.wallet.financialExecutionEnabled) ...[
                  ShehnatCallout(
                    lead: InvestorStrings.of(context).participationIsNotAvailableYet,
                    message: InvestorStrings.of(context).youCanReviewTheOpportunity,
                  ),
                  const SizedBox(height: 16),
                ],
                if (pending != null) ...[
                  ShehnatCallout(
                    lead: InvestorStrings.of(context).unconfirmedSubmission,
                    message: InvestorStrings.of(context).aPreviousRequestMayHave,
                  ),
                  Text(copy.contributionRecoveryHelp),
                  if(!ownedAccess||!data.eligible||!data.validWallet||!data.wallet.financialExecutionEnabled)
                    InvestorNotice(message:copy.contributionRecoveryBlocked,tone:ShehnatCalloutTone.attention),
                  const SizedBox(height: 16),
                ],
                if (reviewAmount == null && error != null)
                  ShehnatCallout(lead: InvestorStrings.of(context).notConfirmed, message: error),
                if (reviewAmount == null)
                  Form(
                    key: _form,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(copy.contributionExactEntry),
                        ShehnatTextField(
                          key: const Key('participation-amount'),
                          label: InvestorStrings.of(context).participationAmountUsd,
                          controller: _amountController,
                          enabled: canReview && !busy,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          helperText:
                              InvestorStrings.of(context).minimumUsdYouMayFund(_amount(data.detail.listing.minimumInvestmentCents)),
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
                          label: InvestorStrings.of(context).reviewContribution, illustration: ShehnatArt.portfolio,
                          onPressed: canReview
                              ? () {
                                  if (_form.currentState!.validate()) {
                                    FocusScope.of(c).unfocus();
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
                      message: InvestorStrings.of(context).editTheAmountAndReview,
                    ),
                  if (pending != null)
                    ShehnatCallout(
                      lead: InvestorStrings.of(context).savedRequest,
                      message: pinned == null
                          ? InvestorStrings.of(context).legacyRequestRecoveryOnlyNo
                          : InvestorStrings.of(context).originalReviewedRevisionRevisionCurrent(pinned.listingVersionId, pinned.ruleCode, '${pinned.ruleRevision}'),
                    ),
                  if (pending == null && !newReviewValid)
                    ShehnatCallout(lead: InvestorStrings().currentFundingOrEligibilityChanged,
                      message: currentLimitError ?? copy.contributionReviewAgain),
                  ShehnatPanel(
                    title: InvestorStrings.of(context).reviewYourContribution, illustration: ShehnatArt.documents,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        InvestorMoneyFact(key:const Key('reviewed-contribution-amount'),
                          label:pending==null?copy.contributionReviewAmountLabel:copy.contributionSavedAmountLabel,
                          cents:reviewAmount,currency:'USD'),
                        InvestorMoneyFact(label:pending==null?copy.contributionDebitLabel:copy.contributionSavedDebitLabel,
                          cents:reviewAmount,currency:'USD'),
                        const SizedBox(height: 12),
                        if (showReviewedTerms) ...[
                          SelectableText(copy.approvedTermsReference(pinned!.listingVersionId)),
                          Text(copy.investorShareOfNetProfit(data.detail.listing.investorProfitPct)),
                          const SizedBox(height: 12),
                          if (data.detail.listing.shareholder.isShareholderListing)
                            _ShareholderTerms(data.detail.listing.shareholder),
                          SelectableText(copy.financialRulesRevisionLine(data.detail.ruleCode,'${data.detail.ruleRevision}')),
                        ] else
                          Text(InvestorStrings().originalTermsAreNotAvailable),
                        const SizedBox(height: 12),
                        Text(
                          InvestorStrings.of(context).noProjectedPayoutIsPromised,
                        ),
                        Text(copy.contributionFeesUnavailable),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(pending == null
                        ? copy.contributionRiskAcknowledgment
                        : copy.contributionRecoveryAcknowledgment),
                    value: accepted && !termsChanged && (pending!=null||newReviewValid),
                    onChanged: busy || termsChanged || (pending==null&&!newReviewValid)
                        ? null
                        : (v) => _bloc.add(RiskAcknowledged(v ?? false)),
                  ),
                  if (error != null) ...[
                    ShehnatCallout(lead: InvestorStrings.of(context).notConfirmed, message: error),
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
                            accepted && !termsChanged &&
                            (pending != null || newReviewValid) &&
                            ownedAccess && data.eligible &&
                            data.wallet.financialExecutionEnabled &&
                            data.validWallet
                        ? () {
                            if(widget.scope.isClosed||!c.read<AuthBloc>().isCurrentSession(widget.account))return;
                            final latest = widget.scope.participation(widget.listingId).state;
                            final current = c.read<AccessBloc>().state;
                            if (!widget.scope.isClosed &&
                                c.read<AuthBloc>().isCurrentSession(widget.account) &&
                                current is AccessReady && current.account.id==data.account.id &&
                                current.party.id==data.party.id && current.canInvest &&
                                latest is ReadReady<ParticipationContext> &&
                                identical(latest.value,data)) {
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
                  TextButton(onPressed:()=>widget.scope.participation(widget.listingId).add(const ReadRequested()),
                    child:Text(copy.contributionRefreshReview)),
                ],
              ],
            );
          },
        ),
        ]),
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
    id: 'INV-01', illustration: ShehnatArt.portfolio,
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
                    body: InvestorStrings.of(c).yourConfirmedContributionsWillAppear,
                    action: ShehnatButton(
                      label: InvestorStrings.of(c).exploreOpportunities, illustration: ShehnatArt.shipment,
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
                            PortfolioRecordedFact(InvestorStrings.of(c).contributedUsd(_amount(h.contributedCents)),),
                            PortfolioRecordedFact(InvestorStrings.of(c)
                                  .portfolioRefunded(_amount(h.refundedCents)),),
                            PortfolioRecordedFact(InvestorStrings.of(c)
                                  .portfolioNet(_amount(h.netContributedCents)),),
                            const SizedBox(height: 8),
                            Text(InvestorStrings.of(c).listingStatus(h.status)),
                            Text(InvestorStrings.of(c).shipmentStage('${h.stage}')),
                            if (h.versionId != null)
                              SelectableText(
                                InvestorStrings.of(c).holdingRevisionLine('${h.versionId}'),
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
          _PostedStatementSection(showHistory: true),
        ],
      ],
    ),
  );
}

class _PostedStatementSection extends StatelessWidget {
  const _PostedStatementSection({required this.showHistory});
  final bool showHistory;
  @override
  Widget build(BuildContext c) => InvestorReadView(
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
    if (value == null) return Text(InvestorStrings.of(context).collectionInformationUnavailable);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 12),
        Text(InvestorStrings.of(context).collectionStatus(value.label)),
        Text(InvestorStrings.of(context).collectionClosed(value.closed ? InvestorStrings.of(context).yes : InvestorStrings.of(context).no)),
        if (value.expectedSaleCents != null)
          Text(
            InvestorStrings.of(context).expectedShipmentSaleUsd(_amount(value.expectedSaleCents!)),
          ),
        if (value.invoiceAmountCents != null)
          Text(
            InvestorStrings.of(context).confirmedShipmentInvoiceUsd(_amount(value.invoiceAmountCents!)),
          ),
        if (value.receivedCents != null)
          Text(
            InvestorStrings.of(context).recordedShipmentReceiptsUsd(_amount(value.receivedCents!)),
          ),
        if (value.approvedShortfallCents != null)
          Text(
            InvestorStrings.of(context).approvedShipmentShortfallUsd(_amount(value.approvedShortfallCents!)),
          ),
        if (value.outstandingCents != null)
          Text(
            InvestorStrings.of(context).outstandingShipmentCollectionUsd(_amount(value.outstandingCents!)),
          ),
        ShehnatCallout(
          message: InvestorStrings.of(context).shipmentWideCollectionOnlyThis,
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
    id: 'INV-03', illustration: ShehnatArt.portfolio,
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
                if (h.versionId != null)
                  SelectableText(InvestorStrings.of(c).holdingRevision('${h.versionId}')),
                _gap,
                InvestorLedgerKpi(
                  label: InvestorStrings.of(c).totalContributed,
                  cents: h.contributedCents,
                  currency: 'USD',
                  asOf: h.lastContributionAt,
                  timestampLabel: InvestorStrings.of(c).lastContribution,
                  source: InvestorStrings.of(c).yourRecordedContributions,
                  signature: true,
                  illustration: ShehnatArt.portfolio,
                ),
                _gap,
                InvestorLedgerRow(
                  label: InvestorStrings.of(c).recordedRefunds,
                  cents: h.refundedCents,
                  currency: 'USD',
                  source: InvestorStrings.of(c).yourContributionRecords,
                ),
                PortfolioRecordedFact(
                  InvestorStrings.of(c).portfolioNet(_amount(h.netContributedCents)),
                  emphasis: true,
                ),
                Text(InvestorStrings.of(c).listingStatus(h.status)),
                Text(InvestorStrings.of(c).shipmentStage('${h.stage}')),
                _gap,
                if (json.hasMore)
                  ShehnatCallout(
                    message: InvestorStrings.of(c).moreContributionReferencesAreAvailable,
                  ),
                for (final row in contributions)
                  ShehnatPanel(
                    title: InvestorStrings.of(c).usdAmount(_amount(row.amountCents)),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(row.createdAt),
                        SelectableText(InvestorStrings.of(c).contribution(row.id)),
                        SelectableText(InvestorStrings.of(c).ledgerReference(row.journalId)),
                      ],
                    ),
                  ),
                _gap,
                ShehnatCallout(
                  message: InvestorStrings.of(c).contributionsAndRefundsAreRecorded,
                ),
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
        ShehnatHeading(InvestorStrings.of(c).shipmentProgress),
        InvestorReadView(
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
                  versionId == null
                      ? InvestorStrings.of(c).currentApprovedListingStage('${progress.stage}')
                      : InvestorStrings.of(c).holdingRevisionStage('${progress.stage}'),
                ),
                ShehnatPanel(
                  title: InvestorStrings.of(c).shipmentSchedule, illustration: ShehnatArt.shipment,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (original != null)
                        Text(InvestorStrings.of(c).originalPlannedCycleDays('$original')),
                      if (effective != null)
                        Text(InvestorStrings.of(c).effectivePlannedCycleDays('$effective')),
                      if (original != null &&
                          effective != null &&
                          original != effective)
                        Text(InvestorStrings.of(c).approvedScheduleChange),
                      if (schedule == null)
                        Text(
                          InvestorStrings.of(c).fundingBasedScheduleUnavailableFor,
                        )
                      else if (schedule.fundedAt == null)
                        Text(InvestorStrings.of(c).fundingBasedForecastUnavailable)
                      else ...[
                        Text(InvestorStrings.of(c).recordedFundingTime('${schedule.fundedAt}')),
                        Text(
                          InvestorStrings.of(c).revisedExpectedShipmentCompletion('${schedule.revisedExpectedAt}'),
                        ),
                        if (schedule.late)
                          ShehnatCallout(
                            message: InvestorStrings.of(c).theServerReportsThatThe,
                          ),
                      ],
                      ShehnatCallout(
                        message: InvestorStrings.of(c).thisIsAnOperationalShipment,
                      ),
                    ],
                  ),
                ),
                PortfolioRecordedFact(InvestorStrings.of(c).recordedPaidExpensesUsd(_amount(progress.paidExpenseCents)),),
                PortfolioRecordedFact(InvestorStrings.of(c).recordedReceivedSalesUsd(_amount(progress.receivedSaleCents)),),
                ShehnatCallout(
                  message: InvestorStrings.of(c).shipmentWideOperationalAmountsAre,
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
                            InvestorStrings.of(c).shipmentStageLine('${shipment.number}', '${shipment.stage}'),
                          ),
                          Text(
                            InvestorStrings.of(c).plannedStartDay('${shipment.plannedStartDays}'),
                          ),
                          RecordedInvestmentJourney(
                            milestones: shipment.milestones,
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
    id: 'WAL-01', illustration: ShehnatArt.wallet,
    title: InvestorStrings.of(c).wallet,
    refresh: () => c.read<FinancialScope>().refreshWalletReads(),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _WalletBalanceSection(
          key: ObjectKey(c.watch<FinancialScope>()),
          bloc: c.watch<FinancialScope>().wallet,
        ),
        _gap,
        ShehnatCallout(
          message: InvestorStrings.of(c).walletAndEscrowBalancesAre,
        ),
        _gap,
        ShehnatHeading(InvestorStrings.of(c).walletTransactionHistory),
        const SizedBox(height: 16),
        WalletStatementView(
          key: ObjectKey(c.watch<FinancialScope>().walletStatement),
          bloc: c.watch<FinancialScope>().walletStatement,
          onExport: (from, through, format) => c.read<InvestorApi>().walletStatement(
            from: from,
            through: through,
            format: format,
          ),
        ),
        _gap,
        ShehnatButton(
          label: InvestorStrings.of(c).addFunds, illustration: ShehnatArt.addFunds,
          onPressed: c.watch<AccessBloc>().state.canOpenWalletCommands
              ? () => c.push('/wallet/add')
              : null,
          variant: ShehnatButtonVariant.secondary,
        ),
        const SizedBox(height: 12),
        ShehnatButton(
          label: InvestorStrings.of(c).withdraw, illustration: ShehnatArt.withdraw,
          onPressed: c.watch<AccessBloc>().state.canOpenWalletCommands
              ? () => c.push('/wallet/withdraw')
              : null,
          variant: ShehnatButtonVariant.secondary,
        ),
      ],
    ),
  );
}

/// Presentation privacy is local to this wallet view and current financial
/// scope. It never changes the ledger, permissions, statement or read state.
class _WalletBalanceSection extends StatefulWidget {
  const _WalletBalanceSection({super.key, required this.bloc});
  final ReadBloc<WalletSnapshot> bloc;

  @override
  State<_WalletBalanceSection> createState() => _WalletBalanceSectionState();
}

class _WalletBalanceSectionState extends State<_WalletBalanceSection> {
  bool _hidden = false;

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    return InvestorReadView<WalletSnapshot>(
      bloc: widget.bloc,
      builder: (w) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextButton(
            key: const Key('wallet-balance-privacy'),
            onPressed: () => setState(() => _hidden = !_hidden),
            child: Text(_hidden ? copy.homePrivacyShow : copy.homePrivacyHide),
          ),
          if (_hidden)
            ShehnatPanel(
              title: copy.availableWalletBalance,
              illustration: ShehnatArt.wallet,
              child: const ExcludeSemantics(child: Text('••••')),
            )
          else ...[
            InvestorLedgerKpi(
              label: copy.availableWalletBalance,
              cents: w.walletBalanceCents,
              currency: w.currency,
              source: copy.internalLedger,
              signature: true,
              illustration: ShehnatArt.wallet,
            ),
            const SizedBox(height: ShehnatSpace.space2),
            InvestorLedgerRow(
              label: copy.withdrawalHold,
              cents: w.withdrawalHoldCents,
              currency: w.currency,
              source: copy.internalLedger,
            ),
            InvestorLedgerRow(
              label: copy.complianceHold,
              cents: w.complianceHoldCents,
              currency: w.currency,
              source: copy.internalLedger,
            ),
          ],
          if (w.withdrawalRestricted)
            ShehnatCallout(
              lead: copy.withdrawalsRestricted,
              tone: ShehnatCalloutTone.attention,
              message: copy.yourAccountCurrentlyHasA,
            ),
        ],
      ),
    );
  }
}
