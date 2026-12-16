import 'package:shehnat_investor/widgets/investor_art_panel.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/demo/demo_controls.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_bloc.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_event.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_state.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_state.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_state.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_bloc.dart';
import 'package:shehnat_investor/features/investor_data/presentation/financial_scope.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/l10n/information_strings.dart';
import 'package:shehnat_investor/money.dart';
import 'package:shehnat_investor/features/portfolio/presentation/posted_statement.dart';
import 'package:shehnat_investor/models/records.dart';
import 'package:shehnat_investor/participation/data.dart';
import 'package:shehnat_investor/widgets/investor_companion.dart';
import 'package:shehnat_investor/widgets/investor_feedback.dart';
import 'package:shehnat_investor/widgets/investor_financial.dart';
import 'package:shehnat_investor/widgets/investor_layout.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_event.dart';

enum HomeAction { refresh, startVerification, resumeVerification, reviewStatus,
  corrections, restricted, explore, active, posted, investments, demo }

/// Deterministic presentation, not a permission or investment recommendation.
/// Never infer an empty account from a failed or partial read.
HomeAction chooseHomeAction({required AccessState access, required String? accountId,
  required PortfolioData? portfolio, required PostedReturnsSummary? returns,
  required bool demo}) {
  final status=CompanionPresentation.fromAccess(access,accountId).status;
  final statusAction=switch(status){
    CompanionStatus.checking||CompanionStatus.unavailable=>HomeAction.refresh,
    CompanionStatus.review=>HomeAction.reviewStatus,
    CompanionStatus.correction=>HomeAction.corrections,
    CompanionStatus.restricted=>HomeAction.restricted,
    CompanionStatus.verification=>access is AccessReady&&access.party.kycStatus=='not_submitted'
      ?HomeAction.startVerification:HomeAction.resumeVerification,
    CompanionStatus.ready=>null,
  };
  if(statusAction!=null)return statusAction;
  if(demo)return HomeAction.demo;
  if(portfolio==null)return HomeAction.investments;
  final summary=portfolio.summary;
  if(summary?.holdingCount=='0'||(summary==null&&!portfolio.hasMore&&portfolio.items.isEmpty))return HomeAction.explore;
  if(portfolio.items.any((item)=>item.status=='live')||(summary?.statusCounts?.live??'0')!='0')return HomeAction.active;
  return (returns?.allocationCount??'0')!='0'?HomeAction.posted:HomeAction.investments;
}

class HomeNextAction extends StatelessWidget {
  const HomeNextAction({super.key});

  @override
  Widget build(BuildContext context) {
    final scope=context.watch<FinancialScope>();
    final auth=context.watch<AuthBloc>();
    final session=auth.state;
    if(scope.isClosed||session is! AuthAuthenticated||!auth.isCurrentSession(session.account)){
      return const SizedBox.shrink();
    }
    final account=session.account;
    return BlocBuilder<ReadBloc<PortfolioData>,ReadState<PortfolioData>>(
      bloc:scope.portfolio,
      builder:(context,portfolio)=>BlocBuilder<ReadBloc<PostedReturnsSummary>,ReadState<PostedReturnsSummary>>(
        bloc:scope.postedReturnsSummary,
        builder:(context,returns){
          final access=context.watch<AccessBloc>().state;
          final copy=InvestorStrings.of(context);
          final demo=context.read<DemoControls?>();
          final action=chooseHomeAction(
            access:access,accountId:account.accountId,
            portfolio:portfolio is ReadReady<PortfolioData>?portfolio.value:null,
            returns:returns is ReadReady<PostedReturnsSummary>?returns.value:null,
            demo:demo!=null);
          final (String title,String description,String? destination)=switch(action){
            HomeAction.refresh=>(copy.homeRefreshAccess,copy.companionUnavailable,null),
            HomeAction.startVerification=>(copy.homeStartVerification,copy.companionVerification,'/kyc'),
            HomeAction.resumeVerification=>(copy.homeResumeVerification,copy.companionVerification,'/kyc'),
            HomeAction.corrections=>(copy.homeReviewCorrections,copy.companionCorrection,'/kyc'),
            HomeAction.reviewStatus=>(copy.companionStatusAction,copy.companionReview,'/kyc/status'),
            HomeAction.restricted=>(copy.companionStatusAction,copy.companionRestricted,'/kyc/status'),
            HomeAction.explore=>(copy.homeExploreFirst,copy.homeFirstInvestmentHint,'/shipments'),
            HomeAction.active=>(copy.homeFollowActive,copy.homeOperationalScope,'/portfolio?group=active'),
            HomeAction.posted=>(copy.homeReviewPosted,copy.homePostedScope,'/portfolio?statement=posted'),
            HomeAction.investments=>(copy.homeReadInvestments,copy.portfolioScope,'/portfolio'),
            HomeAction.demo=>(copy.homeReadInvestments,copy.portfolioScope,'/portfolio'),
          };
          void open(){
            if(scope.isClosed||!auth.isCurrentSession(account))return;
            if(destination!=null){context.go(destination);return;}
            context.read<AccessBloc>().add(const AccessRefreshRequested());
            scope.refreshDashboardReads();
          }
          return InvestorArtPanel(
            title: copy.homeNextAction,
            illustration: switch (action) {
              HomeAction.startVerification || HomeAction.resumeVerification ||
              HomeAction.corrections || HomeAction.reviewStatus ||
              HomeAction.restricted || HomeAction.refresh => ShehnatArt.verification,
              HomeAction.explore || HomeAction.active => ShehnatArt.shipment,
              _ => ShehnatArt.portfolio,
            },
            child: Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
            Text(description, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height:ShehnatSpace.space1),
            ShehnatButton(label:title,onPressed:open),
            if(demo!=null)TextButton(onPressed:demo.exit,child:Text(copy.homeExitDemo)),
            if(demo==null&&access is AccessReady&&access.account.id==account.accountId&&access.canAccessEquity)
              TextButton(onPressed:()=>context.go('/profile/equity'),child:Text(copy.homeOwnership)),
          ]));
        },
      ),
    );
  }
}

/// Scope-keyed presentation-only privacy; no persisted financial state.
class HomeWalletOverview extends StatefulWidget {
  const HomeWalletOverview({super.key});
  @override
  State<HomeWalletOverview> createState() => _HomeWalletOverviewState();
}
class _HomeWalletOverviewState extends State<HomeWalletOverview> {
  bool hidden = false;
  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    final scope = context.watch<FinancialScope>();
    final access = context.watch<AccessBloc>().state;
    final auth = context.watch<AuthBloc>();
    final session = auth.state;
    final allowed = access is AccessReady && session is AuthAuthenticated &&
        auth.isCurrentSession(session.account) && access.account.id == session.account.accountId &&
        access.canOpenWalletCommands;
    return InvestorCompactPanel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Semantics(header: true,
            child: Text(copy.wallet, style: Theme.of(context).textTheme.titleMedium))),
          IconButton(
            key: const Key('home-wallet-privacy'),
            tooltip: hidden ? copy.homePrivacyShow : copy.homePrivacyHide,
            icon: Icon(hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined),
            onPressed: () => setState(() => hidden = !hidden),
          ),
        ]),
        BlocBuilder<ReadBloc<WalletSnapshot>, ReadState<WalletSnapshot>>(
          bloc: scope.wallet,
          builder: (context, state) => state is ReadFailed<WalletSnapshot>
              ? Text(copy.homeBalanceUnknown) : const SizedBox.shrink(),
        ),
        InvestorReadView<WalletSnapshot>(bloc: scope.wallet, builder: (w) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (hidden)
              Text(copy.homeWalletHidden, key: const Key('home-wallet-hidden'))
            else
              BlocBuilder<ReadBloc<PortfolioData>, ReadState<PortfolioData>>(
                bloc: scope.portfolio,
                builder: (context, state) {
                  final portfolio = state is ReadReady<PortfolioData> ? state.value : null;
                  // Capital in shipments that have not settled.
                  final held = portfolio?.items.where((h) => h.status == 'live').fold(
                      BigInt.zero, (sum, h) => sum + BigInt.parse(h.netContributedCents));
                  return ShehnatMetricGroup(minimumCellWidth: 136, maxColumns: 2, items: [
                    ShehnatDisplayValue(copy.homeAvailable,
                        usdFromCents(w.walletBalanceCents), numeric: true),
                    ShehnatDisplayValue(
                        portfolio?.hasMore == true ? copy.homeHoldingsPartial : copy.homeHoldings,
                        held == null ? '—' : usdFromCents('$held'), numeric: true),
                    if (w.withdrawalHoldCents != '0')
                      ShehnatDisplayValue(copy.withdrawalBalance,
                          usdFromCents(w.withdrawalHoldCents), numeric: true),
                    if (w.complianceHoldCents != '0')
                      ShehnatDisplayValue(copy.complianceBalance,
                          usdFromCents(w.complianceHoldCents), numeric: true),
                  ]);
                },
              ),
            if (w.withdrawalRestricted) InvestorNotice(message: copy.withdrawalsRestricted, tone: ShehnatCalloutTone.attention),
            if (!w.financialExecutionEnabled) InvestorNotice(message: copy.homeFundsUnavailable),
            const SizedBox(height: ShehnatSpace.space1),
            Wrap(spacing: ShehnatSpace.space1, runSpacing: ShehnatSpace.space1, children: [
              if (allowed) FilledButton.icon(
                onPressed: () => context.push('/wallet/add'),
                icon: const Icon(Icons.add), label: Text(copy.addFunds)),
              if (allowed && !w.withdrawalRestricted) OutlinedButton.icon(
                onPressed: () => context.push('/wallet/withdraw'),
                icon: const Icon(Icons.arrow_upward), label: Text(copy.withdraw)),
            ]),
          ],
        )),
        Align(alignment: AlignmentDirectional.centerStart,
          child: TextButton(onPressed: () => context.go('/wallet'), child: Text(copy.homeWalletOpen))),
      ]),
    );
  }
}

/// Unread count comes from the server; the badge is omitted if it cannot be read.
class HomeNotificationBell extends StatelessWidget {
  const HomeNotificationBell({super.key});

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    final scope = context.watch<FinancialScope>();
    if (scope.isClosed) return const SizedBox.shrink();
    return BlocBuilder<ReadBloc<String>, ReadState<String>>(
      bloc: scope.unreadNotifications,
      builder: (context, state) {
        final count = state is ReadReady<String> ? BigInt.parse(state.value) : BigInt.zero;
        return IconButton(
          key: const Key('home-notifications'),
          tooltip: copy.notifications,
          onPressed: () async {
            await context.push('/profile/notifications');
            if (!scope.isClosed) {
              scope.unreadNotifications.add(const ReadRequested(silent: true));
            }
          },
          icon: Badge(
            isLabelVisible: count > BigInt.zero,
            label: Text(count > BigInt.from(99) ? '99+' : '$count'),
            child: const Icon(Icons.notifications_outlined),
          ),
        );
      },
    );
  }
}

/// Keep independently validated summary amounts when history is unavailable.
/// Once history is ready, reuse the existing authoritative agreement widget.
class HomePostedOverview extends StatelessWidget {
  const HomePostedOverview({super.key});
  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    final scope = context.watch<FinancialScope>();
    return InvestorReadView<PostedReturnsSummary>(bloc: scope.postedReturnsSummary,
      builder: (summary) => BlocBuilder<ReadBloc<PostedReturns>, ReadState<PostedReturns>>(
        bloc: scope.postedReturns,
        builder: (context, state) {
          if (state is ReadReady<PostedReturns>) {
            return InvestorReadView<PostedReturns>(bloc: scope.postedReturns,
              hasMore: (returns) => returns.hasMore,
              builder: (returns) => PostedSettlementView(summary: summary,
                returns: returns, onOpen: () => context.go('/portfolio?statement=posted')));
          }
          return ShehnatPanel(title: copy.postedStatementTitle,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (summary.allocationCount == '0') Text(copy.noPostedSettlements)
              else ...[
                ShehnatMetricGroup(minimumCellWidth: 136, maxColumns: 1, items: [
                  ShehnatDisplayValue(copy.infoRecordedPayout, usdFromCents(summary.payoutCents), numeric: true, total: true),
                ]),
                ShehnatMetricGroup(minimumCellWidth: 136, items: [
                  ShehnatDisplayValue(copy.infoPostedCapital, usdFromCents(summary.capitalCents), numeric: true),
                  ShehnatDisplayValue(copy.infoPostedProfitLoss, usdFromCents(summary.profitLossCents), numeric: true),
                  ShehnatDisplayValue(copy.infoPostedAllocations, summary.allocationCount, numeric: true),
                ]),
              ],
              InvestorReadView<PostedReturns>(bloc: scope.postedReturns,
                builder: (_) => const SizedBox.shrink()),
              ShehnatButton(label: copy.viewPostedSettlements,
                variant: ShehnatButtonVariant.secondary,
                onPressed: () => context.go('/portfolio?statement=posted')),
            ]));
        },
      ));
  }
}
