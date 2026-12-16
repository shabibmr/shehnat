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
import 'package:shehnat_investor/models/records.dart';
import 'package:shehnat_investor/participation/data.dart';
import 'package:shehnat_investor/widgets/investor_companion.dart';
import 'package:shehnat_investor/widgets/investor_dimensions.dart';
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
      portfolio.items.any((h)=>h.status=='live')) return HomeAction.active;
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

/// In-memory, scope-keyed display preference. This does not change the ledger
/// or claim to hide amounts elsewhere in the app.
class HomeWalletOverview extends StatefulWidget {
  const HomeWalletOverview({super.key});
  @override
  State<HomeWalletOverview> createState()=>_HomeWalletOverviewState();
}
class _HomeWalletOverviewState extends State<HomeWalletOverview>{
  bool hidden=false;
  @override
  Widget build(BuildContext context){
    final copy=InvestorStrings.of(context);
    final scope=context.watch<FinancialScope>();
    return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      BlocBuilder<ReadBloc<WalletSnapshot>,ReadState<WalletSnapshot>>(bloc:scope.wallet,builder:(context,state)=>
        state is ReadFailed<WalletSnapshot>?Text(copy.homeBalanceUnknown):const SizedBox.shrink()),
      InvestorReadView<WalletSnapshot>(bloc:scope.wallet,builder:(w)=>Column(
        crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          TextButton(key:const Key('home-wallet-privacy'),onPressed:()=>setState(()=>hidden=!hidden),
            child:Text(hidden?copy.homePrivacyShow:copy.homePrivacyHide)),
          if(hidden)
            ShehnatPanel(title:copy.availableWalletBalance,illustration:ShehnatArt.wallet,
              child:Text(copy.homeWalletHidden,key:const Key('home-wallet-hidden')))
          else ...[
            InvestorLedgerKpi(label:copy.availableWalletBalance,cents:w.walletBalanceCents,
              currency:w.currency,source:copy.internalWalletLedger,signature:true,illustration:ShehnatArt.wallet),
            const SizedBox(height:ShehnatSpace.space2),
            ShehnatPanel(child:InvestorPairedGroup(
              first:InvestorMoneyFact(label:copy.moneyReservedForWithdrawal,cents:w.withdrawalHoldCents,currency:w.currency),
              second:InvestorMoneyFact(label:copy.moneyReservedForCompliance,cents:w.complianceHoldCents,currency:w.currency))),
          ],
          Text(copy.homeLedgerScope),
          if(w.withdrawalRestricted)InvestorNotice(message:copy.withdrawalsRestricted,tone:ShehnatCalloutTone.attention),
          if(!w.financialExecutionEnabled)InvestorNotice(message:copy.homeFundsUnavailable),
        ])),
      TextButton(onPressed:()=>context.go('/wallet'),child:Text(copy.homeWalletOpen)),
    ]);
  }
}

/// Uses the validated statement totals, not loaded history arithmetic.
class HomePostedOverview extends StatelessWidget{
  const HomePostedOverview({super.key});
  @override
  Widget build(BuildContext context){
    final copy=InvestorStrings.of(context);
    final scope=context.watch<FinancialScope>();
    return ShehnatPanel(title:copy.postedStatementTitle,child:Column(
      crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        const InvestorDimensionArt(InvestorDimension.profitLoss,size:72),
        InvestorReadView<PostedReturnsSummary>(bloc:scope.postedReturnsSummary,builder:(summary)=>Column(
          crossAxisAlignment:CrossAxisAlignment.stretch,children:[
            if(summary.allocationCount=='0')Text(copy.noPostedSettlements)
            else ...[
              InvestorLedgerKpi(label:copy.homePostedProfit,cents:summary.profitLossCents,
                currency:'USD',source:copy.postedStatementTitle),
              InvestorPairedGroup(
                first:InvestorMoneyFact(label:copy.homePostedCapital,cents:summary.capitalCents,currency:'USD'),
                second:InvestorMoneyFact(label:copy.homePostedPayout,cents:summary.payoutCents,currency:'USD')),
              Text(copy.postedAllocationCount(summary.allocationCount)),
            ],
            Text(copy.homePostedScope),
            // Retain the existing statement agreement check without hiding the
            // independent authoritative summary when history cannot be loaded.
            InvestorReadView<PostedReturns>(bloc:scope.postedReturns,builder:(returns){
              final agreement=postedStatementAgreement(summary,returns);
              return InvestorNotice(message:switch(agreement){
                PostedStatementAgreement.matches=>copy.postedStatementMatched,
                PostedStatementAgreement.partial=>copy.postedStatementPartial,
                PostedStatementAgreement.conflict=>copy.postedStatementConflict,
              },tone:agreement==PostedStatementAgreement.conflict
                ?ShehnatCalloutTone.attention:ShehnatCalloutTone.info);
            }),
          ])),
        ShehnatButton(label:copy.viewPostedSettlements,variant:ShehnatButtonVariant.secondary,
          onPressed:()=>context.go('/portfolio?statement=posted')),
      ]));
  }
}
