import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'bloc/operations_bloc.dart';
import 'bloc/operations_event.dart';
import 'bloc/operations_state.dart';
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
    if(s.hasError||!s.hasData||!widget.repository.isCurrent){return Center(child:ShehnatEmptyState(title:'Shipments unavailable',
      action:ShehnatButton(label:'Refresh',onPressed:()=>setState(()=>data=widget.repository.shipments(widget.listingId)))));}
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
class ShipmentExecutionPage extends StatelessWidget{
 const ShipmentExecutionPage({super.key,required this.repository,required this.listingId,required this.shipmentId,this.pickEvidence,this.onExpenses,this.onSales});
 final ShipmentRepository repository;final String listingId,shipmentId;final StepEvidencePicker? pickEvidence;
 final VoidCallback? onExpenses,onSales;
 @override Widget build(BuildContext context)=>BlocProvider(key:ValueKey((repository,listingId,shipmentId)),
   create:(_)=>OperationsBloc(repository,listingId,shipmentId)..add(const OperationsLoad()),child:_ExecutionBody(pickEvidence:pickEvidence,onExpenses:onExpenses,onSales:onSales));
}
class _ExecutionBody extends StatefulWidget{
 const _ExecutionBody({this.pickEvidence,this.onExpenses,this.onSales});final StepEvidencePicker? pickEvidence;
 final VoidCallback? onExpenses,onSales;
 @override State<_ExecutionBody> createState()=>_ExecutionBodyState();
}
class _ExecutionBodyState extends State<_ExecutionBody>{
 bool confirming=false;String? localError;Timer? clock;
 String tr(String en,String ar)=>Localizations.localeOf(context).languageCode=='ar'?ar:en;
 @override void initState(){super.initState();clock=Timer.periodic(const Duration(minutes:1),(_){if(mounted)setState((){});});}
 @override void dispose(){clock?.cancel();super.dispose();}
 Future<void> action(ShipmentWorkspace w,ExecutionStep st,bool complete)async{
   if(confirming)return;
   final bloc=context.read<OperationsBloc>();setState((){confirming=true;localError=null;});
   try{
     List<ExecutionEvidence> evidence=[];
     if(complete){
       final required=w.requiredTypes[st.id],allowed=w.allowedTypes[st.id];
       if(required==null||allowed==null)throw StateError('Requirements unavailable');
       if(allowed.isNotEmpty&&widget.pickEvidence!=null){
         final picked=await widget.pickEvidence!(st,required,allowed);if(picked==null)return;evidence=List.of(picked);
       }
       w.validateEvidence(st,evidence);
     }
     if(!mounted||bloc.isClosed||!bloc.repo.isCurrent)return;
     final ok=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(
       title:Text(complete?tr('Complete step?','إكمال الخطوة؟'):tr('Start step?','بدء الخطوة؟')),
       content:Text([st.name,...evidence.map((e)=>'${e.type}: ${e.versionId}')].join('\n')),
       actions:[ShehnatButton(label:tr('Cancel','إلغاء'),variant:ShehnatButtonVariant.secondary,onPressed:()=>Navigator.pop(c,false)),
         ShehnatButton(label:tr('Confirm','تأكيد'),onPressed:()=>Navigator.pop(c,true))]));
     if(ok==true&&mounted&&!bloc.isClosed&&bloc.repo.isCurrent&&identical(bloc.state.workspace,w))bloc.add(OperationsCommand(w,st,complete,evidence));
   }catch(_){if(mounted)setState(()=>localError=tr('Evidence selection incomplete or invalid.','اختيار المستندات غير مكتمل أو غير صالح.'));}
   finally{if(mounted)setState(()=>confirming=false);}
 }
 Widget _historicalStep(String label,HistoricalStep? step){
   if(step==null)return Text('$label: ${tr('Not present','غير موجود')}');
   return Padding(padding:const EdgeInsets.all(ShehnatSpace.space1),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
     Text('$label: ${step.name}'),
     Text('${tr('Sequence','التسلسل')}: ${step.sequence} · ${step.duration} ${tr('days','أيام')} · ${step.owner}'),
     Text('USD ${historicalMoney(step.cost)}'),
     Text('${tr('Assigned user','المستخدم المسند')}: ${step.assignee??tr('None','لا يوجد')}'),
     Text('${tr('Stage ID','معرف المرحلة')}: ${step.stageId??tr('None','لا يوجد')}'),
     Text(step.verification?tr('Verification required','التحقق مطلوب'):tr('No verification required','لا يلزم التحقق')),
     Text('${tr('Required evidence','المستند المطلوب')}: ${step.requiredDocuments.join(', ')}'),
   ]));
 }
 @override Widget build(BuildContext context)=>BlocBuilder<OperationsBloc,OperationsState>(builder:(c,s){
   final bloc=c.read<OperationsBloc>(),w=s.workspace;
   if(!bloc.repo.isCurrent)return Center(child:ShehnatEmptyState(title:tr('Execution unavailable','التنفيذ غير متاح')));
   if(w==null){return Center(child:s.busy?const CircularProgressIndicator():ShehnatEmptyState(title:tr('Execution unavailable','التنفيذ غير متاح'),
     action:ShehnatButton(label:tr('Refresh','تحديث'),onPressed:()=>bloc.add(const OperationsLoad()))));}
   final e=w.execution,steps=[...w.execution.steps]..sort((a,b)=>a.sequence.compareTo(b.sequence));
   final enabled=w.mayExecute&&s.canWrite&&!s.busy&&!s.requiresRefresh&&!confirming&&bloc.repo.isCurrent;
   final activation=actualEvent(e,'activate'),effective=w.effective;
   return ListView(padding:const EdgeInsets.all(ShehnatSpace.space2),children:[
     ShehnatDocHeader(title:w.summary.name,subtitle:'${tr('Server stage','مرحلة الخادم')} ${e.stage} · v${e.version}'),
     if(widget.onExpenses!=null)ShehnatButton(label:tr('Shipment expenses','مصروفات الشحنة'),onPressed:s.busy?null:widget.onExpenses),
     if(widget.onSales!=null)ShehnatButton(label:tr('Sales and collections','المبيعات والتحصيل'),onPressed:s.busy?null:widget.onSales),
     if(!bloc.repo.allowWrites)ShehnatCallout(message:tr('Read-only execution. Commands are disabled.','التنفيذ للقراءة فقط. الأوامر معطلة.')),
     if(s.busy)const LinearProgressIndicator(),
     if(s.requiresRefresh)ShehnatCallout(message:tr('Action outcome uncertain or state changed. Refresh and inspect history; never automatically replay.','نتيجة الإجراء غير مؤكدة أو تغيرت الحالة. حدّث وافحص السجل.')),
     if(localError!=null)ShehnatCallout(message:localError!),
     if(!w.mayExecute)ShehnatCallout(message:tr('Live listing, funding target and Operations activation required.','تتطلب صفقة نشطة وهدف التمويل وتفعيل العمليات.')),
     ShehnatCallout(message:tr('Final execution eligibility, initial funded capital and restrictions are checked by the server.','يتحقق الخادم من أهلية التنفيذ ورأس المال الأولي والقيود.')),
     ShehnatButton(label:tr('Refresh','تحديث'),variant:ShehnatButtonVariant.secondary,onPressed:s.busy||confirming?null:()=>bloc.add(const OperationsLoad())),
     ShehnatPanel(title:tr('Shipment schedule','جدول الشحنة'),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
       Text('${tr('Planned start offset (days)','بداية مخططة بالأيام')}: ${w.summary.plannedStartDays}'),
       Text('${tr('Planned step duration (days)','مدة الخطوات المخططة بالأيام')}: ${steps.fold<int>(0,(n,st)=>n+st.duration)}'),
       if(activation!=null)Text('${tr('Actual activation UTC','التفعيل الفعلي UTC')}: ${activation.toIso8601String()}'),
       if(effective!=null)...[
         Text('${tr('Effective plan revision','نسخة الخطة الفعلية')}: ${effective.revision}'),
         Text('${tr('Effective cycle days','مدة الدورة الفعلية')}: ${effective.cycleDays}'),
         if(effective.fundedAt!=null)Text('${tr('Funded UTC','تم التمويل UTC')}: ${effective.fundedAt!.toIso8601String()}'),
         if(effective.revisedExpectedAt!=null)Text('${tr('Revised expected UTC','الموعد المتوقع المعدل UTC')}: ${effective.revisedExpectedAt!.toIso8601String()}'),
         if(effective.late==true)ShehnatCallout(message:tr('Server reports a delay.','الخادم يبلغ عن تأخير.')),
         if(effective.takeover)ShehnatCallout(message:tr('Operations takeover is active.','تولي العمليات نشط.')),
       ]else Text(tr('Revised schedule unavailable.','الجدول المعدل غير متاح.')),
     ])),
     ShehnatPanel(title:tr('Stage progression','تقدم المراحل'),child:Wrap(spacing:ShehnatSpace.space1,children:[
       for(var i=0;i<=5;i++)Chip(label:Text('${tr('Stage','المرحلة')} $i'),avatar:Icon(e.stage!=null&&i<e.stage!?Icons.check:i==e.stage?Icons.radio_button_checked:Icons.radio_button_unchecked)),
     ])),
     ShehnatPanel(title:tr('Planned sequence','التسلسل المخطط'),child:ShehnatTimeline(steps:[
       for(final st in steps)ShehnatMilestone(title:st.name,state:st.finished?ShehnatStepState.done:st.status=='pending'?ShehnatStepState.upcoming:ShehnatStepState.current,
         date:st.completedAt?.toIso8601String(),detail:'${st.owner} · ${st.duration} days · ${st.status}'),
     ])),
     for(final st in steps)ShehnatPanel(title:'${st.sequence}. ${st.name}',child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
       Text('${tr('Owner','المسؤول')}: ${st.owner} · ${st.status}'),
       if(st.ownedBy(bloc.repo.actorId))Text(tr('Assigned to your manager role','مسند إلى دور المدير الخاص بك')),
       if(actualEvent(e,'start',stepId:st.id)!=null)Text('${tr('Started UTC','بدأت UTC')}: ${actualEvent(e,'start',stepId:st.id)!.toIso8601String()}'),
       if(st.completedAt!=null)Text('${tr('Completed UTC','اكتملت UTC')}: ${st.completedAt!.toIso8601String()}'),
       if(!st.finished&&indicativeStepDue(e,st)!=null&&DateTime.now().toUtc().isAfter(indicativeStepDue(e,st)!))
         ShehnatCallout(message:tr('Indicative planned duration exceeded since actual start; not an approved revised deadline.','تم تجاوز المدة التقديرية منذ البدء الفعلي؛ ليس موعداً معدلاً معتمداً.')),
       if(effective?.stepDates[st.id]?.expectedEndAt case final due?)Text('${tr('Server expected end UTC','النهاية المتوقعة UTC')}: ${due.toIso8601String()}'),
       if(effective?.stepDates[st.id]?.late==true)ShehnatCallout(message:tr('Server reports step delay.','الخادم يبلغ عن تأخير الخطوة.')),
       if(st.awaitingVerification)ShehnatCallout(message:tr('Awaiting independent Operations verification.','بانتظار تحقق العمليات المستقل.')),
       if(st.verifiedAt!=null)Text('${tr('Verified UTC','تم التحقق UTC')}: ${st.verifiedAt!.toIso8601String()}'),
       for(final type in w.requiredTypes[st.id]??<String>{})Text('${tr('Required evidence','المستند المطلوب')}: $type'),
       if(e.canStart(st,bloc.repo.actorId))ShehnatButton(label:tr('Start step','بدء الخطوة'),onPressed:enabled?()=>action(w,st,false):null),
       if(e.canComplete(st,bloc.repo.actorId))ShehnatButton(label:tr('Complete step','إكمال الخطوة'),onPressed:enabled&&w.requiredTypes.containsKey(st.id)&&
         (w.requiredTypes[st.id]!.isEmpty||widget.pickEvidence!=null)?()=>action(w,st,true):null),
       if(e.canComplete(st,bloc.repo.actorId)&&(w.requiredTypes[st.id]?.isNotEmpty??false)&&widget.pickEvidence==null)
         ShehnatCallout(message:tr('Authorized typed evidence picker required.','يلزم منتقي مستندات مصرح به.')),
     ])),
     ShehnatPanel(title:tr('Execution history','سجل التنفيذ'),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
       for(final h in e.history)Text('v${h.version} · ${h.action} · ${h.at.toIso8601String()}'),
       ShehnatCallout(message:tr('Submitted evidence version history is not available in this API.','سجل نسخ المستندات المرسلة غير متاح.')),
     ])),
     if(effective!=null)...[
       ShehnatPanel(title:tr('Amendment history','سجل التعديلات'),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
         for(final change in effective.comparisons)
           Material(type:MaterialType.transparency,child:ExpansionTile(key:ValueKey(change.id),title:Text('${change.kind} · ${change.status} · v${change.version}'),
             subtitle:Text(change.reason),children:[
               Text('${tr('Created UTC','تاريخ الإنشاء UTC')}: ${change.createdAt.toIso8601String()}'),
               Text('${tr('Base revision','النسخة الأساسية')}: ${change.baseRevision}'),
               if(change.appliedRevision!=null)Text('${tr('Applied revision','النسخة المطبقة')}: ${change.appliedRevision}'),
               Text('${tr('Before planned cost','التكلفة المخططة السابقة')}: USD ${historicalMoney(change.beforeCost)}'),
               Text('${tr('Proposed planned cost','التكلفة المخططة المقترحة')}: USD ${historicalMoney(change.afterCost)}'),
               Text('${tr('Planned cost difference','فرق التكلفة المخططة')}: USD ${historicalMoney(change.costDelta)}'),
               if(change.changesCost)ShehnatCallout(message:tr('Cost-changing amendment. Not an approved payment.','تعديل تكلفة. ليس دفعة معتمدة.')),
               if(change.decisionReason!=null)Text(change.decisionReason!),
               for(final diff in change.differences)...[
                 Text((diff.before??diff.after!).name),
                 _historicalStep(tr('Before','قبل'),diff.before),
                 _historicalStep(tr('Proposed after','بعد مقترح'),diff.after),
               ],
             ])),
         if(effective.changes.isEmpty)Text(tr('No loaded amendments','لا توجد تعديلات محملة')),
         if(effective.hasMore)ShehnatCallout(message:tr('More amendments available.','توجد تعديلات أخرى.')),
       ])),
       ShehnatPanel(title:tr('Incident history','سجل الحوادث'),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
         for(final incident in effective.resolutions)...[
           Text('${incident.kind} · ${incident.status} · v${incident.version}'),
           Text('${tr('Reported UTC','تاريخ البلاغ UTC')}: ${incident.createdAt.toIso8601String()}'),
           Text(incident.reason),
           if(incident.outcome!=null)Text('${tr('Proposed outcome','النتيجة المقترحة')}: ${incident.outcome}'),
           if(incident.decisionReason!=null)Text(incident.decisionReason!),
           if(incident.outcome!=null)ShehnatCallout(message:tr('Incident status is not a financial settlement or refund receipt.','حالة الحادث ليست إيصال تسوية مالية أو استرداد.')),
         ],
         if(effective.incidents.isEmpty)Text(tr('No loaded incidents','لا توجد حوادث محملة')),
         if(effective.incidentsHasMore)ShehnatCallout(message:tr('More incidents available.','توجد حوادث أخرى.')),
       ])),
     ],
     if(effective!=null&&(effective.hasMore||effective.incidentsHasMore))ShehnatButton(label:tr('Load more history','تحميل المزيد من السجل'),onPressed:s.busy||s.requiresRefresh||effective.pagesLoaded>=1001?null:()=>bloc.add(const OperationsMore())),
     ShehnatCallout(message:tr('Amendment and incident proposals are disabled. Write-off decisions remain staff-controlled.','طلبات التعديل والحوادث معطلة. قرارات الشطب للموظفين فقط.')),
   ]);
 });
}
