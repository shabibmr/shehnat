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
  final status = CompanionPresentation.fromAccess(access,accountId).status;
  if (status == CompanionStatus.unavailable || status == CompanionStatus.checking) {
    return HomeAction.refresh;
  }
  if (demo && status == CompanionStatus.ready) return HomeAction.demo;
  switch(status) {
    case CompanionStatus.verification:
      return access is AccessReady && access.party.kycStatus == 'not_submitted'
        ? HomeAction.startVerification : HomeAction.resumeVerification;
    case CompanionStatus.review: return HomeAction.reviewStatus;
    case CompanionStatus.correction: return HomeAction.corrections;
    case CompanionStatus.restricted: return HomeAction.restricted;
    case CompanionStatus.ready: break;
    default: return HomeAction.refresh;
  }
  if (portfolio == null) return HomeAction.investments;
  final summary = portfolio.summary;
  if (summary?.holdingCount == '0' ||
      (summary == null && !portfolio.hasMore && portfolio.items.isEmpty)) {
    return HomeAction.explore;
  }
  if ((summary?.statusCounts?.live != null &&
          summary!.statusCounts!.live != '0') ||
      portfolio.items.any((h)=>h.status=='live')) {
    return HomeAction.active;
  }
  if (returns != null && returns.allocationCount != '0') return HomeAction.posted;
  return HomeAction.investments;
}

class HomeNextAction extends StatelessWidget {
  const HomeNextAction({super.key});
  @override
  Widget build(BuildContext context) {
    final scope=context.watch<FinancialScope>();
    final auth=context.watch<AuthBloc>();
    final session=auth.state;
    final id=session is AuthAuthenticated && auth.isCurrentSession(session.account)
      ? session.account.accountId : null;
    final access=context.watch<AccessBloc>().state;
    final demo=context.read<DemoControls?>();
    final copy=InvestorStrings.of(context);
    return BlocBuilder<ReadBloc<PortfolioData>,ReadState<PortfolioData>>(
      bloc:scope.portfolio,
      builder:(context,ReadState<PortfolioData> portfolioState)=>BlocBuilder<ReadBloc<PostedReturnsSummary>,ReadState<PostedReturnsSummary>>(
        bloc:scope.postedReturnsSummary,
        builder:(context,ReadState<PostedReturnsSummary> returnsState){
          final action=chooseHomeAction(access:access,accountId:id,
            portfolio:portfolioState is ReadReady<PortfolioData>?portfolioState.value:null,
            returns:returnsState is ReadReady<PostedReturnsSummary>?returnsState.value:null,
            demo:demo!=null);
          final (label,path,hint)=switch(action){
            HomeAction.refresh=>(copy.homeRefreshAccess,null,copy.companionUnavailable),
            HomeAction.startVerification=>(copy.homeStartVerification,'/kyc',copy.companionVerification),
            HomeAction.resumeVerification=>(copy.homeResumeVerification,'/kyc',copy.companionVerification),
            HomeAction.reviewStatus=>(copy.companionStatusAction,'/kyc/status',copy.companionReview),
            HomeAction.corrections=>(copy.homeReviewCorrections,'/kyc',copy.companionCorrection),
            HomeAction.restricted=>(copy.companionStatusAction,'/kyc/status',copy.companionRestricted),
            HomeAction.explore=>(copy.homeExploreFirst,'/shipments',copy.homeFirstInvestmentHint),
            HomeAction.active=>(copy.homeFollowActive,'/portfolio?group=active',copy.homeOperationalScope),
            HomeAction.posted=>(copy.homeReviewPosted,'/portfolio?statement=posted',copy.homePostedScope),
            HomeAction.investments=>(copy.homeReadInvestments,'/portfolio',copy.portfolioScope),
            HomeAction.demo=>(copy.homeReadInvestments,'/portfolio',copy.homeDemoHint),
          };
          return ShehnatPanel(title:copy.homeNextAction,illustration:ShehnatArt.home,
            child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
              if(demo!=null)Text(copy.homeDemoHint),
              Text(hint),
              const SizedBox(height:ShehnatSpace.space1),
              ShehnatButton(label:label,
                onPressed:id==null?null:(){
                  if(path==null) {
                    context.read<AccessBloc>().add(const AccessRefreshRequested());
                    scope.refreshDashboardReads();
                  }else{context.go(path);}
                }),
              if(action==HomeAction.explore && !access.canInvest)Text(copy.homeReviewOnly),
              if(demo!=null)TextButton(onPressed:()=>demo.exit(),child:Text(copy.homeExitDemo)),
              if(demo==null && access is AccessReady && access.account.id==id &&
                  access.canAccessEquity)
                TextButton(onPressed:()=>context.go('/profile/equity'),child:Text(copy.homeOwnership)),
            ]));
        }),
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
