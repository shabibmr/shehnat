import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/widgets/investor_financial.dart';
import 'package:shehnat_investor/widgets/investor_funding_progress.dart';
import '../data/discovery_repository.dart';

/// Logical order is origin then destination in both LTR and RTL.
class OpportunityRoute extends StatelessWidget {
  const OpportunityRoute({super.key,this.origin,this.destination});
  final String? origin,destination;
  @override
  Widget build(BuildContext context){
    final copy=InvestorStrings.of(context);
    Widget fact(String label,String? value)=>Column(
      crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(label,style:Theme.of(context).textTheme.bodySmall),
        Text(value==null||value.trim().isEmpty?copy.exploreCountryUnavailable:value,
          style:Theme.of(context).textTheme.titleSmall),
      ]);
    return InvestorPairedGroup(first:fact(copy.exploreOrigin,origin),
      second:fact(copy.exploreDestination,destination));
  }
}
class OpportunityMinimumCycle extends StatelessWidget{
  const OpportunityMinimumCycle({super.key,required this.cents,required this.days});
  final String cents;
  final int days;
  @override
  Widget build(BuildContext context){
    final copy=InvestorStrings.of(context);
    return InvestorPairedGroup(
      first:InvestorMoneyFact(label:copy.minimumParticipation,cents:cents,currency:'USD'),
      second:Padding(padding:const EdgeInsets.symmetric(vertical:ShehnatSpace.space1),
        child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Text(copy.explorePlannedCycle,style:Theme.of(context).textTheme.bodySmall),
          Text(copy.demoCycleDays(days),textAlign:TextAlign.end,
            style:Theme.of(context).textTheme.bodyLarge),
        ])));
  }
}
class OpportunityFunding extends StatelessWidget{
  const OpportunityFunding({super.key,required this.raised,required this.target});
  final String? raised,target;
  @override
  Widget build(BuildContext context){
    final copy=InvestorStrings.of(context);
    final currentRaised=raised;
    final currentTarget=target;
    final bp=currentRaised==null||currentTarget==null?null:fundingBasisPoints(currentRaised,currentTarget);
    return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      ShehnatFundingProgress(basisPoints:bp,label:copy.fundingProgressRoundedDown,
        unavailableLabel:copy.fundingProgressUnavailable),
      Text(copy.exploreFundingScope,style:Theme.of(context).textTheme.bodySmall),
    ]);
  }
}
class OpportunityUnavailableDisclosure extends StatelessWidget {
  const OpportunityUnavailableDisclosure({super.key,required this.title,required this.message});
  final String title,message;
  @override
  Widget build(BuildContext context)=>ExpansionTile(
    title:Text(title),children:[Padding(padding:const EdgeInsets.all(ShehnatSpace.space2),
      child:Text(message))]);
}

/// Compact sheet edits only existing predicates. Cancel makes no request.
class DiscoveryFilterSheet extends StatefulWidget{
  const DiscoveryFilterSheet({super.key,required this.options,required this.initial});
  final DiscoveryOptions options;
  final DiscoveryFilters initial;
  @override
  State<DiscoveryFilterSheet> createState()=>_DiscoveryFilterSheetState();
}
class _DiscoveryFilterSheetState extends State<DiscoveryFilterSheet>{
  late DiscoveryFilters draft=widget.options.available(widget.initial);
  @override
  Widget build(BuildContext context){
    final copy=InvestorStrings.of(context);
    Widget field(String label,Map<String,String> options,String? selected,ValueChanged<String?> change)=>
      DropdownButtonFormField<String>(key:ValueKey('sheet-$label:$selected'),
        initialValue:options.containsKey(selected)?selected:'',
        isExpanded:true,decoration:InputDecoration(labelText:label),
        items:[DropdownMenuItem(value:'',child:Text(copy.all)),
          for(final entry in options.entries)DropdownMenuItem(value:entry.key,child:Text(entry.value))],
        onChanged:(value)=>change(value==''?null:value));
    return SafeArea(child:SingleChildScrollView(padding:const EdgeInsets.all(ShehnatSpace.space3),
        child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,mainAxisSize:MainAxisSize.min,children:[
          Semantics(header:true,child:Text(copy.searchAndFilters,style:Theme.of(context).textTheme.titleLarge)),
          const SizedBox(height:ShehnatSpace.space2),
          field(copy.category,widget.options.categories,draft.category,(v)=>setState(()=>
            draft=(query:draft.query,category:v,origin:draft.origin,destination:draft.destination))),
          const SizedBox(height:ShehnatSpace.space2),
          field(copy.originCountry,widget.options.countries,draft.origin,(v)=>setState(()=>
            draft=(query:draft.query,category:draft.category,origin:v,destination:draft.destination))),
          const SizedBox(height:ShehnatSpace.space2),
          field(copy.destinationCountry,widget.options.countries,draft.destination,(v)=>setState(()=>
            draft=(query:draft.query,category:draft.category,origin:draft.origin,destination:v))),
          const SizedBox(height:ShehnatSpace.space2),
          ShehnatButton(label:copy.applyFilters,onPressed:()=>Navigator.of(context).pop(draft)),
          TextButton(onPressed:()=>setState(()=>draft=allOpportunities),child:Text(copy.clearFilters)),
          TextButton(onPressed:()=>Navigator.of(context).pop(),child:Text(copy.exploreFilterClose)),
        ])));
  }
}
