import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/participation/data.dart';
import 'package:shehnat_investor/widgets/investor_dimensions.dart';
import 'package:shehnat_investor/widgets/investor_financial.dart';

/// Presentation only; progression is derived from the existing Bloc state.
class ContributionStep extends StatelessWidget {
  const ContributionStep({super.key,required this.label,required this.art});
  final String label;
  final InvestorDimension art;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      Center(child:InvestorDimensionArt(art,size:88)),
      Semantics(header:true,liveRegion:true,child:Text(label,
        key:const Key('contribution-step'),
        style:Theme.of(context).textTheme.titleMedium)),
    ]);
}

/// Never combine holds with the available ledger or infer an affordable
/// allocation. The existing validator and command own all limit decisions.
class ContributionLimits extends StatelessWidget {
  const ContributionLimits({super.key,required this.data});
  final ParticipationContext data;
  @override
  Widget build(BuildContext context) {
    final copy=InvestorStrings.of(context);
    return ShehnatPanel(title:copy.contributionLimitsTitle,child:Column(
      crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        InvestorPairedGroup(
          first:data.validWallet?InvestorMoneyFact(label:copy.availableWalletBalance,
            cents:data.wallet.walletBalanceCents,currency:data.wallet.currency)
            :Text(copy.walletUnavailableForParticipation),
          second:InvestorMoneyFact(label:copy.remainingFunding,
            cents:data.detail.remainingCents,currency:'USD')),
        InvestorMoneyFact(label:copy.minimumParticipation,
          cents:data.detail.listing.minimumInvestmentCents,currency:'USD'),
        Text(copy.contributionLimitsScope),
      ]));
  }
}
