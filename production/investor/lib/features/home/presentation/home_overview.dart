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
          return ShehnatPanel(child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
            Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
              Expanded(child: ShehnatSectionHeader(title: copy.homeNextAction,
                description: description)),
              const SizedBox(width: 8),
              ShehnatIllustration(switch (action) {
                HomeAction.startVerification || HomeAction.resumeVerification ||
                HomeAction.corrections || HomeAction.reviewStatus ||
                HomeAction.restricted || HomeAction.refresh => ShehnatArt.verification,
                HomeAction.explore || HomeAction.active => ShehnatArt.shipment,
                _ => ShehnatArt.portfolio,
              }, size: 64),
            ]),
            const SizedBox(height:ShehnatSpace.space2),
            ShehnatButton(label:title,onPressed:open),
            if(action==HomeAction.explore&&!access.canInvest)Text(copy.homeReviewOnly),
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
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      BlocBuilder<ReadBloc<WalletSnapshot>, ReadState<WalletSnapshot>>(
        bloc: scope.wallet,
        builder: (context, state) => state is ReadFailed<WalletSnapshot>
            ? Text(copy.homeBalanceUnknown) : const SizedBox.shrink(),
      ),
      InvestorReadView<WalletSnapshot>(bloc: scope.wallet, builder: (w) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          TextButton(key: const Key('home-wallet-privacy'),
            onPressed: () => setState(() => hidden = !hidden),
            child: Text(hidden ? copy.homePrivacyShow : copy.homePrivacyHide)),
          if (hidden)
            ShehnatPanel(title: copy.availableWalletBalance,
              child: Text(copy.homeWalletHidden, key: const Key('home-wallet-hidden')))
          else
            LayoutBuilder(builder: (context, box) {
              final wide = box.maxWidth >= 760 && MediaQuery.textScalerOf(context).scale(16) <= 22;
              final width = wide ? (box.maxWidth - ShehnatSpace.space2) / 2 : box.maxWidth;
              return Wrap(spacing: ShehnatSpace.space2, runSpacing: ShehnatSpace.space2, children: [
                SizedBox(width: width, child: InvestorLedgerKpi(
                  label: copy.availableWalletBalance, cents: w.walletBalanceCents,
                  currency: w.currency, source: copy.internalWalletLedger,
                  signature: true, illustration: ShehnatArt.wallet)),
                SizedBox(width: width, child: ShehnatPanel(title: copy.separateHolds,
                  child: ShehnatMetricGroup(maxColumns: 2, items: [
                    ShehnatDisplayValue(copy.withdrawalBalance, usdFromCents(w.withdrawalHoldCents), numeric: true),
                    ShehnatDisplayValue(copy.complianceBalance, usdFromCents(w.complianceHoldCents), numeric: true),
                  ]))),
              ]);
            }),
          Text(copy.homeLedgerScope),
          if (w.withdrawalRestricted) InvestorNotice(message: copy.withdrawalsRestricted, tone: ShehnatCalloutTone.attention),
          if (!w.financialExecutionEnabled) InvestorNotice(message: copy.homeFundsUnavailable),
        ],
      )),
      TextButton(onPressed: () => context.go('/wallet'), child: Text(copy.homeWalletOpen)),
    ]);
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
                ShehnatMetricGroup(maxColumns: 1, items: [
                  ShehnatDisplayValue(copy.infoRecordedPayout, usdFromCents(summary.payoutCents), numeric: true, total: true),
                ]),
                ShehnatMetricGroup(items: [
                  ShehnatDisplayValue(copy.infoPostedCapital, usdFromCents(summary.capitalCents), numeric: true),
                  ShehnatDisplayValue(copy.infoPostedProfitLoss, usdFromCents(summary.profitLossCents), numeric: true),
                  ShehnatDisplayValue(copy.infoPostedAllocations, summary.allocationCount, numeric: true),
                ]),
              ],
              Text(copy.homePostedScope),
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
