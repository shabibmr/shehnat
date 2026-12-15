import 'package:shehnat_investor/features/portfolio/presentation/holding_filter.dart';
import 'package:shehnat_investor/features/portfolio/presentation/portfolio_overview.dart';
import 'package:shehnat_investor/features/portfolio/domain/listing_group.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_bloc.dart';
import 'dart:async';
import 'package:shehnat_investor/features/activity/presentation/account_activity_panel.dart';
import 'package:shehnat_investor/features/discovery/data/discovery_repository.dart';
import 'package:shehnat_investor/features/discovery/presentation/bloc/discovery_bloc.dart';
import 'package:shehnat_investor/features/discovery/presentation/bloc/discovery_event.dart';
import 'package:shehnat_investor/features/discovery/presentation/bloc/discovery_state.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart' show BlocBuilder, BlocConsumer, BlocProvider, ReadContext, WatchContext;
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_event.dart';
import 'package:go_router/go_router.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/models/records.dart';
import 'package:shehnat_investor/money.dart';
import 'package:shehnat_investor/widgets/investor_feedback.dart';
import 'package:shehnat_investor/widgets/investor_financial.dart';
import 'package:shehnat_investor/widgets/investor_layout.dart';

import 'package:shehnat_investor/features/participation/presentation/bloc/participation_bloc.dart';
import 'package:shehnat_investor/features/participation/presentation/bloc/participation_event.dart';
import 'package:shehnat_investor/features/participation/presentation/bloc/participation_state.dart';
import 'package:shehnat_investor/features/authentication/domain/repositories/session_repository.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_state.dart';
import 'package:shehnat_investor/features/investor_data/presentation/financial_scope.dart';

import 'package:shehnat_investor/features/wallet_statement/presentation/wallet_statement_view.dart';

import 'submission.dart';
import 'data.dart' show PostedReturns, ShipmentCollection;

String _amount(String cents) => usdAmountFromCents(cents);
const _gap = SizedBox(height: 24);

String _holdingLocation(String id,{String? versionId})=>Uri(
  pathSegments:['','portfolio',id],
  queryParameters:versionId==null?null:{'versionId':versionId},
).toString();

/// A route owns its detail reads until it leaves the navigation stack.
class DetailReadLease extends StatelessWidget {
  const DetailReadLease({super.key,required this.listingId,required this.child});
  final String listingId;
  final Widget child;
  @override
  Widget build(BuildContext context){
    final scope=context.watch<FinancialScope>();
    return _DetailReadLease(key:ValueKey((scope,listingId)),scope:scope,id:listingId,child:child);
  }
}
class _DetailReadLease extends StatefulWidget {
  const _DetailReadLease({super.key,required this.scope,required this.id,required this.child});
  final FinancialScope scope;
  final String id;
  final Widget child;
  @override
  State<_DetailReadLease> createState()=>_DetailReadLeaseState();
}
class _DetailReadLeaseState extends State<_DetailReadLease>{
  @override
  void initState(){super.initState();widget.scope.retainListing(widget.id);}
  @override
  void dispose(){widget.scope.releaseListing(widget.id);super.dispose();}
  @override
  Widget build(BuildContext context)=>widget.child;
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
      const Text('Shareholder Listing'),
      if (terms.depositWaived) ...[
        const Text('Deal Broker deposit waived'),
        if (terms.standInCents != null)
          Text('Treasury stand-in · USD ${_amount(terms.standInCents!)}'),
        if (terms.standInBps != null)
          Text('Stand-in share of funding target · ${_bpsPercent(terms.standInBps!)}'),
      ],
      if (terms.shareholderShareBps != null && terms.reserveShareBps != null)
        Text('Shareholder / Reserve split of treasury profit · '
            '${_bpsPercent(terms.shareholderShareBps!)} / '
            '${_bpsPercent(terms.reserveShareBps!)}'),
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
  });
  final String id, title;
  final Widget child;
  final VoidCallback? refresh;
  @override
  Widget build(BuildContext c) => Scaffold(
    key: Key('screen-$id'),
    appBar: AppBar(
      title: Text(title),
      actions: [
        if (refresh != null)
          IconButton(
            tooltip: 'Refresh',
            onPressed: refresh,
            icon: const Icon(Icons.refresh),
          ),
      ],
    ),
    body: InvestorContent(storageKey: ValueKey('$id:$title'), child: child),
  );
}

class _ListingTile extends StatelessWidget {
  const _ListingTile(this.listing, {this.categoryName});
  final ListingSummary listing;
  final String? categoryName;
  @override
  Widget build(BuildContext c) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: ShehnatPanel(
      title: listing.name,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (categoryName case final name? when name.trim().isNotEmpty)
            Text('Product category · $name'),
          if (listing.shareholder.isShareholderListing) const Text('Shareholder Listing'),
          if (listing.shareholder.depositWaived) const Text('Deposit waived'),
          Text('Funding target · USD ${_amount(listing.fundingTargetCents)}'),
          Text('Expected listing margin · USD ${_amount((BigInt.parse(listing.expectedSaleCents) - BigInt.parse(listing.fundingTargetCents)).toString())}'),
          const Text('Expected sale minus expected cost. Not an investor entitlement.'),
          const SizedBox(height: 8),
          Text(
            'Minimum participation · USD ${_amount(listing.minimumInvestmentCents)}',
          ),
          const SizedBox(height: 16),
          ShehnatButton(
            label: 'View opportunity',
            onPressed: () => c.push('/shipments/${listing.id}'),
            variant: ShehnatButtonVariant.secondary,
          ),
        ],
      ),
    ),
  );
}

class HomePage extends StatelessWidget {
  const HomePage({super.key});
  @override
  Widget build(BuildContext c) => JourneyPage(
    id: 'DASH-01',
    title: 'Overview',
    refresh: ()=>c.read<FinancialScope>().refreshDashboardReads(),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InvestorReadView(
          bloc: c.watch<FinancialScope>().wallet,
          builder: (w) => Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[InvestorLedgerKpi(
            label: 'Available wallet balance',
            cents: w.walletBalanceCents,
            currency: w.currency,
            source: 'Internal wallet ledger',
            signature: true,
          ),
          Text('Withdrawal holds · USD ${_amount(w.withdrawalHoldCents)}'),
          Text('Compliance holds · USD ${_amount(w.complianceHoldCents)}'),
          ]),
        ),
        _gap,
        InvestorReadView(bloc:c.watch<FinancialScope>().portfolio,builder:(p){
          final summary=p.summary;
          final statusCounts=summary?.statusCounts;
          final gross=summary?.contributedCents??p.items.fold(BigInt.zero,(sum,h)=>sum+BigInt.parse(h.contributedCents)).toString();
          final refunds=summary?.refundedCents??p.items.fold(BigInt.zero,(sum,h)=>sum+BigInt.parse(h.refundedCents)).toString();
          return ShehnatPanel(title:summary==null?(p.hasMore?'Portfolio · loaded page':'Portfolio · loaded records'):'Portfolio summary',child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text('Recorded contributions · USD ${_amount(gross)}'),
            Text('Recorded refunds · USD ${_amount(refunds)}'),
            Text('Net contributed capital · USD ${_amount((BigInt.parse(gross)-BigInt.parse(refunds)).toString())}'),
            const Text('Contributions less refunds; not outstanding exposure after settlement.'),
            if(summary!=null)Text('Account holdings: ${summary.holdingCount}'),
            if(statusCounts!=null)...[
              Text('Active holdings: ${statusCounts.live}'),
              Text('Completed holdings: ${statusCounts.completed}'),
              Text('Holdings with other listing statuses: ${statusCounts.other}'),
              Wrap(spacing:8,runSpacing:4,children:[
                TextButton(onPressed:()=>c.go('/portfolio?group=active'),child:Text(InvestorStrings.of(c).viewActiveHoldings)),
                TextButton(onPressed:()=>c.go('/portfolio?group=completed'),child:Text(InvestorStrings.of(c).viewCompletedHoldings)),
              ]),
            ],
            Text('Holdings shown: ${p.items.length}'),
            TextButton(onPressed:()=>c.go('/portfolio'),child:Text(InvestorStrings.of(c).viewAllHoldings)),
            if(summary==null&&p.hasMore)const Text('Partial summary — more holdings are available.'),
            if(summary==null&&!p.hasMore)const Text('Loaded records only; account-wide totals are unavailable.'),
            const Text('Operational completion below is not a settlement or payment date.'),
            for (final holding in p.items)
              InvestorReadView(
                bloc: c.watch<FinancialScope>().progress(holding.id),
                builder: (progress) {
                  final when = progress.schedule?.revisedExpectedAt;
                  return Text(when == null
                      ? '${holding.name}: operational completion date unavailable.'
                      : '${holding.name}: operational completion · $when');
                },
              ),
          ]));
        }),
        _gap,
        InvestorReadView(
          bloc: c.watch<FinancialScope>().postedReturnsSummary,
          builder: (summary) => ShehnatPanel(
            title: 'Realized performance',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Realized posted capital · USD ${_amount(summary.capitalCents)}'),
                Text('Realized profit / loss · USD ${_amount(summary.profitLossCents)}'),
                Text('Realized payout · USD ${_amount(summary.payoutCents)}'),
                Text('Posted allocations in this snapshot: ${summary.allocationCount}'),
                const Text('These totals are the verified account-wide posted settlement snapshot. They are realized amounts, not expected returns.'),
                const Text('Expected listing margin is expected sale minus expected cost on each opportunity. It is not an investor entitlement.'),
                const Text('Recorded payout is not proof of an external payment.'),
              ],
            ),
          ),
        ),
        _gap,
        InvestorReadView(
          bloc: c.watch<FinancialScope>().postedReturns,
          hasMore: (returns) => returns.hasMore,
          builder: (returns) => ShehnatPanel(
            title: 'Posted settlement summary',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (returns.items.isNotEmpty || returns.isCompleteSnapshot) ...[
                  Text('Posted capital · USD ${_amount(returns.loadedCapitalCents)}'),
                  Text('Posted profit / loss · USD ${_amount(returns.loadedProfitLossCents)}'),
                  Text('Recorded payout · USD ${_amount(returns.loadedPayoutCents)}'),
                ],
                if (returns.hasMore)
                  const Text('Partial posted summary — load more allocations to extend these totals.'),
                if (returns.isCompleteSnapshot)
                  const Text('All posted allocations in the verified account snapshot are included.'),
                if (returns.items.isEmpty && !returns.hasMore)
                  Text(returns.isCompleteSnapshot
                      ? 'No posted settlements in the verified account snapshot'
                      : 'No posted allocations returned; account-wide totals are unavailable.'),
                const Text('Based on loaded posted allocations only. Expected returns are not included; recorded payout is not proof of external payment.'),
                _PostedProfitChart(returns),
                ShehnatButton(
                  label: 'View posted settlements',
                  onPressed: () => c.go('/portfolio'),
                  variant: ShehnatButtonVariant.secondary,
                ),
              ],
            ),
          ),
        ),
        _gap,
        RecentWalletActivityView(
          bloc: c.watch<FinancialScope>().recentWalletActivity,
          onViewStatement: () => c.go('/wallet'),
        ),
        _gap,
        const AccountActivityPanel(),
        _gap,
        Text('Explore opportunities', style: Theme.of(c).textTheme.titleLarge),
        const SizedBox(height: 16),
        InvestorReadView(
          bloc: c.watch<FinancialScope>().listings,
          builder: (items) => items.isEmpty
              ? const ShehnatEmptyState(
                  title: 'No opportunities available',
                  body: 'New approved opportunities will appear here.',
                )
              : Column(
                  children: [
                    for (final item in items.take(3)) _ListingTile(item),
                  ],
                ),
        ),
        ShehnatButton(
          label: 'View all opportunities',
          onPressed: () => c.go('/shipments'),
          variant: ShehnatButtonVariant.secondary,
        ),
      ],
    ),
  );
}

class ShipmentsPage extends StatelessWidget {
  const ShipmentsPage({super.key});
  @override
  Widget build(BuildContext c){
    final auth=c.watch<AuthBloc>().state;
    if(auth is! AuthAuthenticated)return const SizedBox.shrink();
    final api=c.watch<InvestorApi>();
    final account=auth.account;
    final bloc=c.read<AuthBloc>();
    final session=c.read<SessionRepository?>();
    final scope=c.watch<FinancialScope>();
    return BlocProvider<DiscoveryBloc>.value(
      key:ObjectKey(scope),
      value:scope.discovery(()=>DiscoveryBloc(DiscoveryRepository(api),isCurrent:(){
        final now=bloc.state;
        return now is AuthAuthenticated&&identical(now.account,account)&&
          (session is! ObservableGoogleSessionRepository||session.currentIdentity==account.providerUid);
      })..add(const DiscoveryRefreshRequested())),
      child:const _DiscoveryView(),
    );
  }
}
class _DiscoveryView extends StatefulWidget {
  const _DiscoveryView();
  @override
  State<_DiscoveryView> createState()=>_DiscoveryViewState();
}
class _DiscoveryViewState extends State<_DiscoveryView> {
  final _search=TextEditingController();
  @override
  void initState(){
    super.initState();
    _search.text=context.read<DiscoveryBloc>().state.filters.query;
  }
  @override
  void dispose(){_search.dispose();super.dispose();}
  @override
  Widget build(BuildContext c)=>BlocBuilder<DiscoveryBloc,DiscoveryState>(builder:(c,state){
    final bloc=c.read<DiscoveryBloc>();
    final data=state.data;
    final options=state.options;
    final filters=state.filters;
    void change({String? query,String? category,String? origin,String? destination,bool clear=false}){
      final current=bloc.state.filters;
      bloc.add(DiscoveryFiltersChanged(clear ? allOpportunities : (
        query: query ?? current.query,
        category: category == '' ? null : category ?? current.category,
        origin: origin == '' ? null : origin ?? current.origin,
        destination: destination == '' ? null : destination ?? current.destination,
      )));
    }
    Widget filter(String label,Map<String,String> options,String? value,ValueChanged<String?> onChange)=>DropdownButtonFormField<String>(
      key:ValueKey('$label:$value'),initialValue:options.containsKey(value)?value:'',
      isExpanded:true,decoration:InputDecoration(labelText:label),
      items:[const DropdownMenuItem(value:'',child:Text('All')),
        for(final entry in options.entries)DropdownMenuItem(value:entry.key,child:Text(entry.value))],onChanged:onChange);
    return JourneyPage(id:'SHP-01',title:'Opportunities',
      refresh:()=>bloc.add(const DiscoveryRefreshRequested()),
      child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        if(options!=null)
          // Keep the first opportunity visible on compact screens. Filters are expandable.
          ExpansionTile(key:const Key('discovery-filters'),title:const Text('Search and filters'),children:[
            TextFormField(key:const Key('discovery-search'),controller:_search,
              maxLength:100,
              decoration:const InputDecoration(labelText:'Search opportunities',counterText:''),onChanged:(v)=>change(query:v)),
            filter('Category',options.categories,filters.category,(v)=>change(category:v)),
            filter('Origin country',options.countries,filters.origin,(v)=>change(origin:v)),
            filter('Destination country',options.countries,filters.destination,(v)=>change(destination:v)),
            TextButton(onPressed:(){_search.clear();change(clear:true);},child:const Text('Clear filters')),
          ]),
        if(state.loading)const LinearProgressIndicator(),
        if(state.failed)...[
          const ShehnatCallout(lead:'Unable to load',message:'Refresh to retry shipment discovery.'),
          ShehnatButton(label:'Try again',onPressed:()=>bloc.add(const DiscoveryRefreshRequested())),
        ],
        if(data!=null)...[
          Text('${data.listings.length} opportunities shown'),
          if(data.hasMore)const Text('More matching opportunities are available.'),
          if(data.listings.isEmpty)ShehnatEmptyState(
            title:filters==allOpportunities?'No opportunities available':'No matching opportunities',
            body:'Refresh or change your filters.'),
          for(final item in data.listings)
            _ListingTile(item, categoryName: data.options.categories[item.categoryId]),
          if(state.pageFailed)const InvestorNotice(message:'Unable to load more opportunities. Retry or refresh.'),
          if(state.loadingMore)const InvestorLoading(more:true,showLabel:false),
          if(data.hasMore)ShehnatButton(label:state.pageFailed?'Retry more opportunities':'Load more opportunities',
            onPressed:state.loadingMore?null:()=>bloc.add(const DiscoveryMoreRequested()),variant:ShehnatButtonVariant.secondary),
        ],
      ]));
  });
}

class ShipmentDetailPage extends StatelessWidget {
  const ShipmentDetailPage({super.key, required this.listingId});
  final String listingId;
  @override
  Widget build(BuildContext c) => JourneyPage(
    id: 'SHP-03',
    title: 'Opportunity details',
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
          Text(d.listing.name, style: Theme.of(c).textTheme.headlineSmall),
          const SizedBox(height: 8),
          Text('${d.origin} → ${d.destination}'),
          _gap,
          ShehnatPanel(
            title: 'Route and logistics',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Approved origin country · ${d.origin}'),
                Text('Approved destination country · ${d.destination}'),
                const Text('These are the countries recorded in the approved listing, not a confirmed transport itinerary.'),
                const Text('Detailed route, freight, transport and container information is unavailable in the current investor disclosure.'),
              ],
            ),
          ),
          if (d.listingNumber case final reference?)
            SelectableText('Listing reference: $reference'),
          _gap,
          ShehnatPanel(
            title: 'Funding overview',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  d.status == 'live' &&
                          BigInt.parse(d.remainingCents) > BigInt.zero
                      ? 'Funding open'
                      : 'Funding unavailable',
                ),
                _line('Funding target', d.listing.fundingTargetCents),
                _line('Funds raised', d.raisedCents),
                _line('Remaining funding', d.remainingCents),
              ],
            ),
          ),
          _gap,
          ShehnatPanel(
            title: 'Participation terms',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _line(
                  'Minimum participation',
                  d.listing.minimumInvestmentCents,
                ),
                Text(
                  'Investor share · ${d.listing.investorProfitPct}% of net profit allocated across contributions',
                ),
                const SizedBox(height: 12),
                Text(
                  'Planned cycle · ${d.listing.cycleDays} days after full funding',
                ),
                const SizedBox(height: 12),
                Text(
                  'Expected sale proceeds · USD ${_amount(d.listing.expectedSaleCents)}',
                ),
                Text('Expected listing margin · USD ${_amount((BigInt.parse(d.listing.expectedSaleCents) - BigInt.parse(d.listing.fundingTargetCents)).toString())}'),
                const Text('Expected sale minus expected cost. Not an investor entitlement.'),
                const SizedBox(height: 12),
                if (!d.listing.shareholder.depositWaived)
                  Text(
                    'Deal Broker deposit · ${d.listing.managerCapitalPct}% of the funding target',
                  ),
                if (d.listing.shareholder.isShareholderListing)
                  _ShareholderTerms(d.listing.shareholder),
              ],
            ),
          ),
          _gap,
          const ShehnatCallout(
            lead: 'Understand the risk',
            message: 'Expected figures are projections, not guaranteed outcomes. Capital is at risk. Fees and profit or loss allocation follow the listing’s approved financial rules.',
          ),
          const SizedBox(height: 16),
          const ShehnatPanel(
            title: 'Risk and compliance information',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('The general capital-risk warning is not an investment-specific legal disclosure.'),
                Text('Projected sale proceeds are for the listing, not an individual investor payout.'),
                Text('Investment-specific risk disclosures, detailed fee terms and compliance approval evidence are not provided by the current listing disclosure.'),
                Text('A financial rule reference alone does not establish Sharia approval or authorization to execute a financial transaction.'),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Approved terms reference: ${d.approvedVersionId}',
            style: Theme.of(c).textTheme.bodySmall,
          ),
          Text(
            'Financial rules: ${d.ruleCode} · revision ${d.ruleRevision}',
            style: Theme.of(c).textTheme.bodySmall,
          ),
          _gap,
          ShehnatButton(
            label: 'Review participation',
            onPressed:
                d.status == 'live' &&
                    BigInt.parse(d.remainingCents) > BigInt.zero
                ? () => c.push('/shipments/$listingId/invest')
                : null,
          ),
          _gap,
          ShehnatPanel(
            title: 'Current funding allocation',
            child: InvestorReadView(
              bloc: c.watch<FinancialScope>().fundingAllocation(listingId),
              builder: (allocation) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _line('Current target', allocation.progress.targetCents),
                  _line('Current net raised', allocation.progress.raisedCents),
                  _line('Current remaining', allocation.progress.remainingCents),
                  if (allocation.depositWaived) ...[
                    const Text('Broker deposit requirement waived'),
                    _line('Required Treasury stand-in', allocation.treasuryStandInCents!),
                  ] else
                    _line('Required broker deposit', allocation.progress.managerDepositCents),
                  const Text('Current funding projection, read separately from the approved review. Required amounts are not evidence of payment or a breakdown of actual contributions.'),
                ],
              ),
            ),
          ),
          _gap,
          ShehnatPanel(
            title: 'Commodity details',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Product category reference · ${d.listing.categoryId}'),
                const Text('Approved item descriptions, quantities and measurement units are not available in the current investor disclosure.'),
              ],
            ),
          ),
          _gap,
          _CurrentOpportunityPlan(listingId: listingId),
        ],
      ),
    ),
  );
  Widget _line(String label, String cents) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Text('$label · USD ${_amount(cents)}'),
  );
}

/// Independent current operational projection, not a pinned investment review.
class _CurrentOpportunityPlan extends StatelessWidget {
  const _CurrentOpportunityPlan({required this.listingId});
  final String listingId;

  @override
  Widget build(BuildContext context) => ShehnatPanel(
    title: 'Current operational shipment plan',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Current operational information is read separately from the investment review. It does not establish the reviewed terms revision or a settlement date.'),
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
                Text('Current operational stage · ${progress.stage}'),
                Text('Expected cost · USD ${_amount(progress.expectedCostCents)}'),
                Text('Expected sale · USD ${_amount(progress.expectedSaleCents)}'),
                Text('Expected listing margin · USD ${_amount(progress.expectedMarginCents)}'),
                const Text('Expected sale minus expected cost. Not an investor entitlement.'),
                Text('Recorded paid expenses · USD ${_amount(progress.paidExpenseCents)}'),
                Text('Recorded received sales · USD ${_amount(progress.receivedSaleCents)}'),
                const Text('Shipment-wide operational amounts are not your personal return.'),
                const Text('Operational completion is not a settlement or payment date.'),
                if (original != null)
                  Text('Original planned cycle · $original days'),
                if (effective != null)
                  Text('Effective planned cycle · $effective days'),
                if (schedule == null || schedule.fundedAt == null)
                  const Text('Funding-based shipment forecast unavailable.')
                else ...[
                  Text('Recorded funding time · ${schedule.fundedAt}'),
                  Text('Expected operational completion · ${schedule.revisedExpectedAt}'),
                  if (schedule.late)
                    const ShehnatCallout(message: 'The server reports the operational schedule is overdue.'),
                ],
                if (progress.shipments.isEmpty)
                  const Text('No shipment milestones returned.'),
                for (final shipment in progress.shipments)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(shipment.name),
                        Text('Shipment ${shipment.number} · stage ${shipment.stage}'),
                        Text('Planned start · day ${shipment.plannedStartDays}'),
                        if (shipment.milestones.isEmpty)
                          const Text('No recorded milestones for this shipment.'),
                        for (final milestone in shipment.milestones)
                          Text('Stage ${milestone.stage} recorded ${milestone.recordedAt}'),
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
    if (auth is! AuthAuthenticated) return const SizedBox.shrink();
    final api = context.watch<InvestorApi>();
    final store = context.read<PendingStore>();
    final scope = context.watch<FinancialScope>();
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
    final access=context.read<AccessBloc>();
    _bloc = ParticipationBloc(
      api: widget.api,
      store: widget.store,
      listingId: widget.listingId,
      canDispatch:()=>!access.isClosed&&access.state.canInvest,
      sessionIsCurrent: () => mounted &&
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
  Widget build(BuildContext context) =>
      BlocConsumer<ParticipationBloc, ParticipationState>(
        bloc: _bloc,
        listenWhen: (previous, current) => current is ParticipationSucceeded,
        listener: (context, state) {
          if (!widget.scope.isClosed) {
            widget.scope.refreshAfterContribution(widget.listingId);
          }
        },
        builder: _buildState,
      );

  Widget _buildState(BuildContext c, ParticipationState state) {
    final busy = state.busy;
    final accepted = state.accepted;
    final error = state.error;
    if (state case ParticipationSucceeded(:final receipt)) {
      return JourneyPage(
        id: 'SHP-11',
        title: 'Contribution confirmed',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const ShehnatStatusChip(status: ShehnatStatus.funded),
            _gap,
            InvestorLedgerKpi(
              label: 'Funds committed',
              cents: state.pending!.amountCents,
              currency: 'USD',
              source: 'Confirmed contribution',
              signature: true,
            ),
            _gap,
            SelectableText('Contribution reference: ${receipt.contributionId}'),
            const SizedBox(height: 12),
            SelectableText('Ledger reference: ${receipt.journalId}'),
            const SizedBox(height: 12),
            SelectableText('Listing reference: ${widget.listingId}'),
            if (state.pending?.review case final reviewed?) ...[
              SelectableText('Submitted review revision: ${reviewed.listingVersionId}'),
              SelectableText('Submitted rule: ${reviewed.ruleCode} · revision ${reviewed.ruleRevision}'),
              const Text('These are the references sent with the saved request, not a separate server-issued legal agreement receipt.'),
            ] else
              const Text('Original review reference unavailable for this recovered request.'),
            if (receipt.replayed) ...[
              const SizedBox(height: 12),
              const Text(
                'The existing contribution was recovered. It was not posted again.',
              ),
            ],
            _gap,
            const ShehnatCallout(
              message: 'This confirmation records an internal wallet-to-listing ledger contribution. It does not confirm an external bank transfer.',
            ),
            _gap,
            ShehnatButton(
              label: 'View in portfolio',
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
              label: 'View wallet',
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
        title: 'Participate',
        refresh: busy
            ? null
            : () => widget.scope.participation(widget.listingId).add(const ReadRequested()),
        child: InvestorReadView(
          bloc: widget.scope.participation(widget.listingId),
          builder: (data) {
            final pending = state.pending ?? data.pending,
                reviewAmount = pending?.amountCents ?? state.reviewAmount;
            final access = c.watch<AccessBloc>().state;
            final pinned=pending?.review ?? state.review;
            final termsChanged=pending==null && pinned!=null && pinned!=data.detail.review;
            final canReview =
                access.canInvest && data.eligible &&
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
                Text(
                  data.detail.listing.name,
                  style: Theme.of(c).textTheme.titleLarge,
                ),
                const SizedBox(height: 16),
                Text(
                  'Available wallet balance · USD ${_amount(data.wallet.walletBalanceCents)}',
                ),
                const SizedBox(height: 8),
                Text(
                  'Remaining funding · USD ${_amount(data.detail.remainingCents)}',
                ),
                _gap,
                if (!access.canInvest || !data.eligible)
                  const ShehnatCallout(
                    lead: 'Verification required',
                    message: 'An active, approved investor account is required to participate.',
                  ),
                if (!data.validWallet)
                  const ShehnatCallout(lead: 'Wallet unavailable for participation',
                    message: 'Refresh to obtain a valid USD wallet balance before confirming.'),
                if (!data.wallet.financialExecutionEnabled) ...[
                  const ShehnatCallout(
                    lead: 'Participation is not available yet',
                    message: 'You can review the opportunity. Confirmation is unavailable until participation is enabled.',
                  ),
                  const SizedBox(height: 16),
                ],
                if (pending != null) ...[
                  const ShehnatCallout(
                    lead: 'Unconfirmed submission',
                    message: 'A previous request may have reached the server. Retry the same contribution to retrieve its result. Do not submit a different amount until it is resolved.',
                  ),
                  const SizedBox(height: 16),
                ],
                if (reviewAmount == null && error != null)
                  ShehnatCallout(lead:'Not confirmed',message:error),
                if (reviewAmount == null)
                  Form(
                    key: _form,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ShehnatTextField(
                          key: const Key('participation-amount'),
                          label: 'Participation amount (USD)',
                          controller: _amountController,
                          enabled: canReview && !busy,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          helperText:
                              'Minimum USD ${_amount(data.detail.listing.minimumInvestmentCents)}. You may fund the exact remainder if it is below the minimum.',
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
                          label: 'Review contribution',
                          onPressed: canReview
                              ? () {
                                  if (_form.currentState!.validate()) {
                                    _bloc.add(AmountReviewed(centsFromUsd(_amountController.text),data.detail.review));
                                  }
                                }
                              : null,
                        ),
                      ],
                    ),
                  )
                else ...[
                  if(termsChanged) const ShehnatCallout(lead:'Approved terms changed',message:'Edit the amount and review the current approved terms again.'),
                  if(pending!=null) ShehnatCallout(lead:'Saved request',message:pinned==null?'Legacy request: recovery only; no new contribution can be posted.':'Original reviewed revision: ${pinned.listingVersionId}, ${pinned.ruleCode} revision ${pinned.ruleRevision}. Retry uses only the saved request.'),
                  if (pending == null && !newReviewValid)
                    ShehnatCallout(lead: 'Current funding or eligibility changed',
                      message: currentLimitError ?? 'Refresh and review an eligible opportunity before confirming.'),
                  ShehnatPanel(
                    title: 'Review your contribution',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Participation amount · USD ${_amount(reviewAmount)}',
                          style: Theme.of(c).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 12),
                        Text('${pending == null ? 'Wallet debit' : 'Requested wallet debit'} · USD ${_amount(reviewAmount)}'),
                        const SizedBox(height: 12),
                        if (showReviewedTerms) ...[
                          Text(
                            'Investor share · ${data.detail.listing.investorProfitPct}% of net profit allocated across contributions',
                          ),
                          const SizedBox(height: 12),
                          if (data.detail.listing.shareholder.isShareholderListing)
                            _ShareholderTerms(data.detail.listing.shareholder),
                          Text(
                            'Financial rules · ${data.detail.ruleCode}, revision ${data.detail.ruleRevision}',
                          ),
                        ] else
                          const Text('Original terms are not available in the current response. Current listing terms are not substituted.'),
                        const SizedBox(height: 12),
                        const Text(
                          'No projected payout is promised. Settlement fees and profit or loss follow the approved terms.',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(pending == null
                        ? 'I have reviewed the terms and understand that capital is at risk.'
                        : 'I want to resolve the saved request using its original amount and terms.'),
                    value: accepted && !termsChanged,
                    onChanged: busy || termsChanged
                        ? null
                        : (v) => _bloc.add(RiskAcknowledged(v ?? false)),
                  ),
                  if (error != null) ...[
                    ShehnatCallout(lead: 'Not confirmed', message: error),
                    const SizedBox(height: 16),
                  ],
                  ShehnatButton(
                    label: pending == null
                        ? 'Confirm contribution'
                        : 'Retry same contribution',
                    loading: busy,
                    onPressed:
                        !busy &&
                            accepted && !termsChanged &&
                            (pending != null || newReviewValid) &&
                            access.canInvest && data.eligible &&
                            data.wallet.financialExecutionEnabled &&
                            data.validWallet
                        ? () {
                            if(c.read<AccessBloc>().state.canInvest) _bloc.add(ContributionConfirmed(data));
                          }
                        : null,
                  ),
                  if (pending == null && !busy)
                    TextButton(
                      onPressed: () => _bloc.add(const AmountEditRequested()),
                      child: const Text('Edit amount'),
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
  const PortfolioPage({super.key,this.initialGroup=ListingGroup.all});
  final ListingGroup initialGroup;
  @override
  Widget build(BuildContext c) => JourneyPage(
    id: 'INV-01',
    title: 'Portfolio',
    refresh: ()=>c.read<FinancialScope>().refreshPortfolioReads(),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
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
                title: 'No contributions yet',
                body: 'Your confirmed contributions will appear here.',
                action: ShehnatButton(
                  label: 'Explore opportunities',
                  onPressed: () => c.go('/shipments'),
                ),
              )
            else HoldingFilter(
                key: ValueKey((c.read<FinancialScope>(),initialGroup)),
                portfolio: json,
                initialGroup: initialGroup,
                onSelected: (group)=>c.go(group==ListingGroup.all?'/portfolio':'/portfolio?group=${group.name}'),
                tile: (h) => Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: ShehnatPanel(
                        title: h.name,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Contributed · USD ${_amount(h.contributedCents)}',
                            ),
                            Text(InvestorStrings.of(c).portfolioRefunded(_amount(h.refundedCents))),
                            Text(InvestorStrings.of(c).portfolioNet(_amount(h.netContributedCents))),
                            const SizedBox(height: 8),
                            Text(InvestorStrings.of(c).listingStatus(h.status)),
                            Text('Shipment stage ${h.stage}'),
                            if(h.versionId!=null)SelectableText('Holding revision: ${h.versionId}'),
                            const SizedBox(height: 16),
                            ShehnatButton(
                              label: 'View contribution',
                              onPressed: () => c.push(_holdingLocation(h.id,versionId:h.versionId)),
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
    _gap,
    Text('Posted settlement returns', style: Theme.of(c).textTheme.titleLarge),
    InvestorReadView(
      bloc: c.watch<FinancialScope>().postedReturns,
      hasMore: (value) => value.hasMore,
      builder: (returns) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const ShehnatCallout(message: 'Only posted settlement allocations are shown. These are recorded internal ledger amounts, not confirmation of external payment.'),
          if (returns.items.isEmpty) const ShehnatEmptyState(title: 'No posted settlements'),
          for (final row in returns.items) Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: ShehnatPanel(
              title: 'Posted settlement',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Capital · USD ${_amount(row.capitalCents)}'),
                  Text('Profit / loss · USD ${_amount(row.profitLossCents)}'),
                  Text('Recorded payout · USD ${_amount(row.payoutCents)}'),
                  Text(row.postedAt),
                  SelectableText('Allocation: ${row.id}'),
                  SelectableText('Contribution: ${row.contributionId}'),
                  if(row.versionId!=null)SelectableText('Holding revision: ${row.versionId}'),
                  ShehnatButton(label: 'View contribution', onPressed: () => c.push(_holdingLocation(row.listingId,versionId:row.versionId)), variant: ShehnatButtonVariant.secondary),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
      ],
    ),
  );
}

class ShipmentCollectionView extends StatelessWidget {
  const ShipmentCollectionView({super.key, required this.collection});
  final ShipmentCollection? collection;

  @override
  Widget build(BuildContext context) {
    final value = collection;
    if (value == null) return const Text('Collection information unavailable.');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 12),
        Text('Collection status · ${value.label}'),
        Text('Collection closed · ${value.closed ? 'Yes' : 'No'}'),
        if (value.expectedSaleCents != null)
          Text('Expected shipment sale · USD ${_amount(value.expectedSaleCents!)}'),
        if (value.invoiceAmountCents != null)
          Text('Confirmed shipment invoice · USD ${_amount(value.invoiceAmountCents!)}'),
        if (value.receivedCents != null)
          Text('Recorded shipment receipts · USD ${_amount(value.receivedCents!)}'),
        if (value.approvedShortfallCents != null)
          Text('Approved shipment shortfall · USD ${_amount(value.approvedShortfallCents!)}'),
        if (value.outstandingCents != null)
          Text('Outstanding shipment collection · USD ${_amount(value.outstandingCents!)}'),
        const ShehnatCallout(
          message: 'Shipment-wide collection only; this is not your settlement or personal return.',
        ),
      ],
    );
  }
}

class InvestmentDetailPage extends StatelessWidget {
  const InvestmentDetailPage({super.key,required this.listingId,this.versionId});
  final String listingId;
  final String? versionId;
  @override
  Widget build(BuildContext c) => JourneyPage(
    id: 'INV-03',
    title: 'Your contribution',
    refresh: () {
      final scope = c.read<FinancialScope>();
      scope.holding(listingId,versionId:versionId).add(const ReadRequested());
      scope.progress(listingId,versionId:versionId).add(const ReadRequested());
    },
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InvestorReadView(
          bloc: c.watch<FinancialScope>().holding(listingId,versionId:versionId),
          hasMore: (value) => value.hasMore,
      builder: (json) {
        final h = json.holding;
        final contributions = json.contributions;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(h.name, style: Theme.of(c).textTheme.headlineSmall),
            if(h.versionId!=null)SelectableText('Holding revision: ${h.versionId}'),
            _gap,
            InvestorLedgerKpi(
              label: 'Total contributed',
              cents: h.contributedCents,
              currency: 'USD',
              asOf: h.lastContributionAt,
              timestampLabel: 'Last contribution',
              source: 'Your recorded contributions',
              signature: true,
            ),
            _gap,
            InvestorLedgerRow(
              label: 'Recorded refunds',
              cents: h.refundedCents,
              currency: 'USD',
              source: 'Your contribution records',
            ),
            Text('Shipment stage ${h.stage}'),
            _gap,
            if (json.hasMore)
              const ShehnatCallout(
                message: 'More contribution references are available. The recorded total is supplied by the server.',
              ),
            for (final row in contributions)
              ShehnatPanel(
                title: 'USD ${_amount(row.amountCents)}',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(row.createdAt),
                    SelectableText('Contribution: ${row.id}'),
                    SelectableText('Ledger reference: ${row.journalId}'),
                  ],
                ),
              ),
            _gap,
            const ShehnatCallout(
              message: 'Contributions and refunds are recorded capital movements. This view does not calculate or claim a realised profit or a settlement payout.',
            ),
            _gap,
            ShehnatButton(
              label: 'View listing',
              onPressed: () => c.push('/shipments/$listingId'),
              variant: ShehnatButtonVariant.secondary,
            ),
          ],
        );
      },
    ),
    _gap,
    Text('Shipment progress', style: Theme.of(c).textTheme.titleLarge),
    InvestorReadView(
      bloc: c.watch<FinancialScope>().progress(listingId,versionId:versionId),
      builder: (progress) {
        final schedule = progress.schedule;
        final original = progress.originalCycleDays ?? schedule?.originalCycleDays;
        final effective = progress.effectiveCycleDays ?? schedule?.effectiveCycleDays;
        return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(versionId==null?'Current approved listing stage ${progress.stage}':'Holding revision stage ${progress.stage}'),
          ShehnatPanel(
            title: 'Shipment schedule',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (original != null) Text('Original planned cycle · $original days'),
                if (effective != null) Text('Effective planned cycle · $effective days'),
                if (schedule == null)
                  const Text('Funding-based schedule unavailable for this revision.')
                else if (schedule.fundedAt == null)
                  const Text('Funding-based forecast unavailable.')
                else ...[
                  Text('Recorded funding time · ${schedule.fundedAt}'),
                  Text('Revised expected shipment completion · ${schedule.revisedExpectedAt}'),
                  if (schedule.late)
                    const ShehnatCallout(message: 'The server reports that the shipment schedule is overdue.'),
                ],
                const ShehnatCallout(message: 'This is an operational shipment estimate, not a settlement or payment date.'),
              ],
            ),
          ),
          Text('Recorded paid expenses · USD ${_amount(progress.paidExpenseCents)}'),
          Text('Recorded received sales · USD ${_amount(progress.receivedSaleCents)}'),
          const ShehnatCallout(message: 'Shipment-wide operational amounts are not your personal return.'),
          if (progress.shipments.isEmpty) const ShehnatEmptyState(title: 'No shipment progress recorded'),
          for (final shipment in progress.shipments) Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: ShehnatPanel(
              title: shipment.name,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Shipment ${shipment.number} · stage ${shipment.stage}'),
                  Text('Planned start · day ${shipment.plannedStartDays}'),
                  for (final milestone in shipment.milestones)
                    Text('Stage ${milestone.stage} recorded ${milestone.recordedAt}'),
                  ShipmentCollectionView(collection: shipment.collection),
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
    title: 'Wallet',
    refresh: ()=>c.read<FinancialScope>().refreshWalletReads(),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InvestorReadView(
          bloc: c.watch<FinancialScope>().wallet,
          builder: (w) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InvestorLedgerKpi(
                label: 'Available wallet balance',
                cents: w.walletBalanceCents,
                currency: w.currency,
                source: 'Internal ledger',
                signature: true,
              ),
              _gap,
              InvestorLedgerRow(
                label: 'Withdrawal hold',
                cents: w.withdrawalHoldCents,
                currency: w.currency,
                source: 'Internal ledger',
              ),
              InvestorLedgerRow(
                label: 'Compliance hold',
                cents: w.complianceHoldCents,
                currency: w.currency,
                source: 'Internal ledger',
              ),
              if (w.withdrawalRestricted)
                const ShehnatCallout(
                  lead: 'Withdrawals restricted',
                  message: 'Your account currently has a withdrawal restriction. Contact support for details.',
                ),
            ],
          ),
        ),
        _gap,
        const ShehnatCallout(
          message: 'Wallet and escrow balances are internal ledger records. They do not themselves confirm external transfers or custody of actual funds.',
        ),
        _gap,
        Text('Wallet transaction history', style: Theme.of(c).textTheme.titleLarge),
        const SizedBox(height: 16),
        WalletStatementView(
          key: ObjectKey(c.watch<FinancialScope>().walletStatement),
          bloc: c.watch<FinancialScope>().walletStatement,
        ),
        _gap,
        ShehnatButton(
          label: 'Add funds',
          onPressed: c.watch<AccessBloc>().state.canOpenWalletCommands ? () => c.push('/wallet/add') : null,
          variant: ShehnatButtonVariant.secondary,
        ),
        const SizedBox(height: 12),
        ShehnatButton(
          label: 'Withdraw',
          onPressed: c.watch<AccessBloc>().state.canOpenWalletCommands ? () => c.push('/wallet/withdraw') : null,
          variant: ShehnatButtonVariant.secondary,
        ),
      ],
    ),
  );
}

class _PostedProfitChart extends StatelessWidget {
  const _PostedProfitChart(this.returns);
  final PostedReturns returns;

  @override
  Widget build(BuildContext context) {
    final months = returns.loadedProfitByMonth;
    if (months.isEmpty) return const Text('No posted profit or loss to chart.');
    var peak = BigInt.one;
    for (final row in months) {
      final size = BigInt.parse(row.profitLossCents).abs();
      if (size > peak) peak = size;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Realized profit and loss by posted month. No forecast.'),
        if (returns.hasMore)
          const Text('This chart includes loaded posted allocations only.'),
        for (final row in months) ...[
          Text('${row.month} · USD ${_amount(row.profitLossCents)}'),
          LinearProgressIndicator(value: _barShare(BigInt.parse(row.profitLossCents), peak)),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}

double _barShare(BigInt value, BigInt peak) {
  final scaled = (value.abs() * BigInt.from(1000)) ~/ peak;
  return scaled.toDouble() / 1000;
}
