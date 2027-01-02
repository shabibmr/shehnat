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
  late Future<PlanJson> revision=widget.repository.review(widget.saved);
  bool reviewed=false,busy=false,attempted=false;
  String? error;
  @override
  void didUpdateWidget(covariant PlanReviewPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if(!identical(oldWidget.repository,widget.repository)||!identical(oldWidget.saved,widget.saved)){
      reviewed=false; attempted=false; busy=false; error=null; revision=widget.repository.review(widget.saved);
    }
  }
  Future<void> submit() async {
    if(!(widget.repository.allowWrites&&widget.repository.allowSubmit)||!widget.repository.isCurrent||busy||attempted||!reviewed)return;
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
    return FutureBuilder<PlanJson>(future:revision,builder:(c,s){
      if(s.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator());
      if(s.hasError||!s.hasData||!widget.repository.isCurrent)return const ShehnatEmptyState(title:'Saved revision unavailable');
      final d=s.data!,p=d['plan'] as Map;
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
      ShehnatPanel(title:'Saved terms and counterparties',child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(p['name'] as String),
        Text('Manager capital: ${p['manager_capital_pct']}% · Investor share: ${p['investor_profit_pct']}%'),
        Text('Minimum investment: USD ${usdMinorUnits(planCents(p['minimum_investment_cents']))}'),
        if(p['loading_port_name']!=null||p['discharge_port_name']!=null)Text('Ports: ${p['loading_port_name']??'Not set'} → ${p['discharge_port_name']??'Not set'}'),
        for(final party in (d['parties'] as List).whereType<Map>())if(party['counterparty_name']!=null)Text('${party['role_code']}: ${party['counterparty_name']}'),
      ])),
      for(final sh in (d['shipments'] as List).whereType<Map>())ShehnatPanel(title:sh['name'] as String,child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text('Start: ${sh['planned_start_days']} days · Goods USD ${usdMinorUnits(planCents(sh['expected_goods_cost_cents']))} · Sales USD ${usdMinorUnits(planCents(sh['expected_sale_cents']))}'),
        for(final item in (sh['items'] as List).whereType<Map>())Text('${item['description']} · ${item['quantity']} ${item['unit']}'),
        for(final step in (sh['steps'] as List).whereType<Map>())Text('${step['sequence_no']}. ${step['name']} · ${step['owner_kind']} · ${step['planned_duration_days']} days · USD ${usdMinorUnits(planCents(step['planned_cost_cents']))} · stage ${step['stage_no']??'-'}'),
      ])),
      ShehnatPanel(title:'Evidence versions',child:Column(children:[for(final e in (d['evidence'] as List).whereType<Map>())Text(e['document_version_id'] as String)])),
      if(!(widget.repository.allowWrites&&widget.repository.allowSubmit))const ShehnatCallout(message:'Read-only saved revision. Submission is not enabled.'),
      CheckboxListTile(value:reviewed,onChanged:!(widget.repository.allowWrites&&widget.repository.allowSubmit)||busy||attempted?null:(v)=>setState(()=>reviewed=v??false),
        title:const Text('I have reviewed this saved revision.')),
      if(error!=null)ShehnatCallout(message:error!),
      ShehnatButton(label:'Submit for review',loading:busy,
        onPressed:(widget.repository.allowWrites&&widget.repository.allowSubmit)&&widget.repository.isCurrent&&reviewed&&!busy&&!attempted?submit:null),
    ]);});
  }
}
