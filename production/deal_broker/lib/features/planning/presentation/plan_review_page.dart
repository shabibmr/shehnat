import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import '../domain/listing_plan.dart';
import '../data/planning_repository.dart';

/// Review an immutable server-saved revision, not an unsaved estimate.
class PlanReviewPage extends StatefulWidget {
  const PlanReviewPage({super.key,required this.repository,required this.saved,required this.onSubmitted});
  final PlanningRepository repository;
  final SavedPlan saved;
  final VoidCallback onSubmitted;
  @override
  State<PlanReviewPage> createState()=>_PlanReviewPageState();
}
class _PlanReviewPageState extends State<PlanReviewPage> {
  bool reviewed=false,busy=false,attempted=false;
  String? error;
  @override
  void didUpdateWidget(covariant PlanReviewPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if(!identical(oldWidget.repository,widget.repository)||!identical(oldWidget.saved,widget.saved)){
      reviewed=false; attempted=false; busy=false; error=null;
    }
  }
  Future<void> submit() async {
    if(busy||attempted||!reviewed)return;
    final repo=widget.repository,saved=widget.saved;
    setState((){busy=true;attempted=true;error=null;});
    try{
      await repo.submit(saved);
      if(mounted&&identical(repo,widget.repository)&&identical(saved,widget.saved))widget.onSubmitted();
    }catch(_){
      if(mounted&&identical(repo,widget.repository)&&identical(saved,widget.saved)){
        setState(()=>error='Submission not confirmed. Return to the listing and reload its status before retrying.');
      }
    }finally{
      if(mounted&&identical(repo,widget.repository)&&identical(saved,widget.saved))setState(()=>busy=false);
    }
  }
  @override
  Widget build(BuildContext context){
    final saved=widget.saved,t=saved.totals;
    return ListView(padding:const EdgeInsets.all(ShehnatSpace.space2),children:[
      ShehnatDocHeader(title:'Review listing plan',subtitle:'Saved revision ${saved.revision}'),
      const SizedBox(height:ShehnatSpace.space2),
      ShehnatPanel(title:'Server-calculated projections',child:Column(
        crossAxisAlignment:CrossAxisAlignment.start,children:[
          for(final entry in {'Funding target':t.target,'Expected sales':t.sale,'Projected gross profit':t.gross}.entries)
            ShehnatMoneyRow(label:entry.key,amount:usdMinorUnits(entry.value),currency:'USD',
              asOf:'Revision ${saved.revision}',source:'Saved listing plan'),
          Text('Planned cycle: ${t.cycle} days'),
        ],
      )),
      const SizedBox(height:ShehnatSpace.space2),
      const ShehnatCallout(message:'Projected gross profit is not an investor return or guarantee. Eligibility, exposure and final terms are determined by the server and approval workflow.'),
      CheckboxListTile(value:reviewed,onChanged:busy||attempted?null:(v)=>setState(()=>reviewed=v??false),
        title:const Text('I have reviewed this saved revision.')),
      if(error!=null)ShehnatCallout(message:error!),
      ShehnatButton(label:'Submit for review',loading:busy,
        onPressed:reviewed&&!busy&&!attempted?submit:null),
    ]);
  }
}
