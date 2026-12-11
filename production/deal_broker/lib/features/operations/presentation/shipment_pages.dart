import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import '../domain/shipment_execution.dart';
import '../data/shipment_repository.dart';

class ActiveShipmentsPage extends StatelessWidget{
  const ActiveShipmentsPage({super.key,required this.repository,required this.listingId,required this.onOpen});
  final ShipmentRepository repository;
  final String listingId;
  final ValueChanged<ShipmentSummary> onOpen;
  @override
  Widget build(BuildContext context)=>_ShipmentList(key:ValueKey((repository,listingId)),
    repository:repository,listingId:listingId,onOpen:onOpen);
}
class _ShipmentList extends StatefulWidget{
  const _ShipmentList({super.key,required this.repository,required this.listingId,required this.onOpen});
  final ShipmentRepository repository;final String listingId;final ValueChanged<ShipmentSummary> onOpen;
  @override State<_ShipmentList> createState()=>_ShipmentListState();
}
class _ShipmentListState extends State<_ShipmentList>{
  late Future<List<ShipmentSummary>> data;
  @override void initState(){super.initState();data=widget.repository.shipments(widget.listingId);}
  @override Widget build(BuildContext context)=>FutureBuilder<List<ShipmentSummary>>(future:data,builder:(c,s){
    if(s.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator());
    if(s.hasError||!s.hasData)return Center(child:ShehnatEmptyState(title:'Shipments unavailable',
      action:ShehnatButton(label:'Refresh',onPressed:()=>setState(()=>data=widget.repository.shipments(widget.listingId)))));
    return ListView(padding:const EdgeInsets.all(ShehnatSpace.space2),children:[
      const ShehnatDocHeader(title:'Approved shipments',subtitle:'Execution requires full funding and operations activation.'),
      const SizedBox(height:ShehnatSpace.space2),
      if(s.data!.isEmpty)const ShehnatEmptyState(title:'No approved shipments'),
      for(final sh in s.data!)Padding(padding:const EdgeInsets.only(bottom:ShehnatSpace.space2),
        child:ShehnatPanel(title:sh.name,child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text('Shipment ${sh.number} · Planned start offset: ${sh.plannedStartDays} days'),
          const SizedBox(height:ShehnatSpace.space1),
          ShehnatButton(label:'View execution',variant:ShehnatButtonVariant.secondary,onPressed:()=>widget.onOpen(sh)),
        ]))),
    ]);
  });
}

/// Evidence selection is supplied by the secure document workstream. It must
/// return actual authorized version IDs; no arbitrary upload or fake scan.
typedef StepEvidencePicker=Future<List<ExecutionEvidence>?> Function(ExecutionStep step,Set<String> requiredTypes,Set<String> allowedTypes);
class ShipmentExecutionPage extends StatefulWidget{
  const ShipmentExecutionPage({super.key,required this.repository,required this.listingId,required this.shipmentId,this.pickEvidence});
  final ShipmentRepository repository;
  final String listingId,shipmentId;
  final StepEvidencePicker? pickEvidence;
  @override State<ShipmentExecutionPage> createState()=>_ShipmentExecutionPageState();
}
class _ShipmentExecutionPageState extends State<ShipmentExecutionPage>{
  late Future<ShipmentWorkspace> data;
  int generation=0;bool busy=false,uncertain=false;
  Future<ShipmentWorkspace> load()=>widget.repository.load(widget.listingId,widget.shipmentId);
  @override void initState(){super.initState();data=load();}
  @override void didUpdateWidget(covariant ShipmentExecutionPage old){
    super.didUpdateWidget(old);
    if(!identical(old.repository,widget.repository)||old.listingId!=widget.listingId||old.shipmentId!=widget.shipmentId){
      generation++;busy=false;uncertain=false;data=load();
    }
  }
  Future<void> action(ShipmentWorkspace w,ExecutionStep step,bool complete)async{
    if(busy||uncertain)return;
    final g=generation,repo=widget.repository,listing=widget.listingId;
    setState(()=>busy=true);
    try{
      List<ExecutionEvidence> evidence=[];
      if(complete){
        final required=w.requiredTypes[step.id],allowed=w.allowedTypes[step.id];
        if(required==null||allowed==null)throw StateError('Requirements unavailable');
        if(allowed.isNotEmpty&&widget.pickEvidence!=null){
          final selected=await widget.pickEvidence!(step,required,allowed);
          if(selected==null)return;
          evidence=selected;
        }
        w.validateEvidence(step,evidence);
      }
      if(!mounted||g!=generation)return;
      final ok=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(
        title:Text(complete?'Complete step?':'Start step?'),content:Text(step.name),actions:[
          ShehnatButton(label:'Cancel',variant:ShehnatButtonVariant.secondary,onPressed:()=>Navigator.pop(c,false)),
          ShehnatButton(label:'Confirm',onPressed:()=>Navigator.pop(c,true)),
        ]));
      if(ok!=true||!mounted||g!=generation)return;
      final fresh=await repo.command(listing,w,step,complete:complete,evidence:evidence);
      if(mounted&&g==generation)setState(()=>data=Future.value(fresh));
    }catch(_){
      if(mounted&&g==generation)setState(()=>uncertain=true);
    }finally{
      if(mounted&&g==generation)setState(()=>busy=false);
    }
  }
  @override Widget build(BuildContext context)=>FutureBuilder<ShipmentWorkspace>(
    key:ValueKey((widget.repository,widget.listingId,widget.shipmentId)),future:data,builder:(c,s){
      if(s.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator());
      if(s.hasError||!s.hasData)return Center(child:ShehnatEmptyState(title:'Execution unavailable',
        action:ShehnatButton(label:'Refresh',onPressed:()=>setState(()=>data=load()))));
      final w=s.data!,e=w.execution;
      final steps=[...e.steps]..sort((a,b)=>a.sequence.compareTo(b.sequence));
      final enabled=w.mayExecute&&!busy&&!uncertain;
      return ListView(padding:const EdgeInsets.all(ShehnatSpace.space2),children:[
        ShehnatDocHeader(title:w.summary.name,subtitle:'Server-derived stage ${e.stage} · Execution version ${e.version}'),
        const SizedBox(height:ShehnatSpace.space2),
        if(!w.mayExecute)const ShehnatCallout(message:'Execution requires a live, fully funded listing and activation by Operations.'),
        if(uncertain)const ShehnatCallout(message:'Action not confirmed. Refresh the server state before retrying.'),
        ShehnatButton(label:'Refresh',variant:ShehnatButtonVariant.secondary,onPressed:busy?null:()=>setState((){uncertain=false;data=load();})),
        const SizedBox(height:ShehnatSpace.space2),
        ShehnatPanel(title:'Planned sequence',child:ShehnatTimeline(steps:[
          for(final step in steps)ShehnatMilestone(title:step.name,
            state:step.finished?ShehnatStepState.done:step.status=='pending'?ShehnatStepState.upcoming:ShehnatStepState.current,
            date:step.completedAt?.toIso8601String(),detail:'${step.owner} · ${step.duration} planned days · ${step.status}'),
        ])),
        for(final step in steps)Padding(padding:const EdgeInsets.only(top:ShehnatSpace.space2),child:ShehnatPanel(
          title:'${step.sequence}. ${step.name}',child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text('Owner: ${step.owner} · Status: ${step.status}'),
            if(step.awaitingVerification)const ShehnatCallout(message:'Awaiting independent Operations verification.'),
            if(step.verifiedAt!=null)Text('Verified: ${step.verifiedAt!.toIso8601String()}'),
            for(final type in w.requiredTypes[step.id]??<String>{})Text('Required evidence: $type'),
            if(e.canStart(step,widget.repository.actorId))ShehnatButton(label:'Start step',onPressed:enabled?()=>action(w,step,false):null),
            if(e.canComplete(step,widget.repository.actorId))ShehnatButton(label:'Complete step',
              onPressed:enabled&&w.requiredTypes.containsKey(step.id)&&
                (w.requiredTypes[step.id]!.isEmpty||widget.pickEvidence!=null)?()=>action(w,step,true):null),
          ]))),
        const SizedBox(height:ShehnatSpace.space2),
        ShehnatPanel(title:'Execution history',child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          for(final h in e.history)Text('v${h.version} · ${h.action} · ${h.at.toIso8601String()}'),
        ])),
        const SizedBox(height:ShehnatSpace.space2),
        const ShehnatCallout(message:'Live plan changes, incident reports and write-off tracking require additional approved server workflows.'),
      ]);
    });
}
