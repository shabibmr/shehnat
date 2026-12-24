part of '../investor_companion.dart';

/// Quiet, transparent, wrap-safe presentation; no decorative status claim.
class ShehnatPersonalHeader extends StatelessWidget {
  const ShehnatPersonalHeader({
    super.key,
    required this.presentation,
    required this.onViewVerification,
    this.showAction = true,
  });
  final CompanionPresentation presentation;
  final VoidCallback onViewVerification;
  final bool showAction;

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    final name=presentation.name;
    return InvestorArtPanel(key:const Key('investor-companion-header'),
      title: name==null?copy.companionWelcome:copy.companionGreeting(name),
      illustration: presentation.showVerification ? ShehnatArt.verification : ShehnatArt.home,
      child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        Semantics(liveRegion:true,child:Text(presentation.message(copy),
          style: Theme.of(context).textTheme.bodySmall)),
        if(showAction&&presentation.showVerification)
          ShehnatButton(label:copy.companionStatusAction,variant:ShehnatButtonVariant.secondary,onPressed:onViewVerification),
      ]));
  }
}
