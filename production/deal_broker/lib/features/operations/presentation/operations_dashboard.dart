import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import '../../../core/ui/broker_ledger.dart';
import '../data/shipment_repository.dart';
import '../domain/shipment_execution.dart';

class OperationsDashboard extends StatefulWidget{
 const OperationsDashboard({super.key,required this.repository,required this.onOpen});
 final ShipmentRepository repository;
 final void Function(String listingId,String shipmentId) onOpen;
 @override State<OperationsDashboard> createState()=>_OperationsDashboardState();
}
class _OperationsDashboardState extends State<OperationsDashboard>{
 late Future<ActiveShipmentSnapshot> data=widget.repository.active();
 bool assignedOnly=false;
 String tr(String en,String ar)=>Localizations.localeOf(context).languageCode=='ar'?ar:en;
 @override void didUpdateWidget(covariant OperationsDashboard old){
   super.didUpdateWidget(old);if(!identical(old.repository,widget.repository)){data=widget.repository.active();assignedOnly=false;}
 }
 @override Widget build(BuildContext context)=>FutureBuilder<ActiveShipmentSnapshot>(key:ObjectKey(widget.repository),future:data,builder:(c,s){
   if(s.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator());
   if(s.hasError||!s.hasData||!widget.repository.isCurrent){return Center(child:ShehnatEmptyState(title:tr('Shipments unavailable','الشحنات غير متاحة'),
     action:ShehnatButton(label:tr('Refresh','تحديث'),onPressed:()=>setState(()=>data=widget.repository.active()))));}
   final d=s.data!;
   int assigned(ActiveShipmentRow r)=>r.workspace.execution.steps.where((st)=>r.workspace.mayExecute&&
     (r.workspace.execution.canStart(st,widget.repository.actorId)||r.workspace.execution.canComplete(st,widget.repository.actorId))).length;
   final rows=d.rows.where((r)=>!assignedOnly||assigned(r)>0);
   return ListView(padding:const EdgeInsets.all(ShehnatSpace.space2),children:[
     ShehnatDocHeader(title:tr('Active shipments','الشحنات النشطة'),subtitle:tr('Owned live listings only','الصفقات النشطة المملوكة فقط')),
     ShehnatButton(label:tr('Refresh','تحديث'),variant:ShehnatButtonVariant.secondary,onPressed:()=>setState(()=>data=widget.repository.active())),
     if(d.listingsMayBeTruncated)ShehnatCallout(message:tr('Latest 100 listings only; pagination unavailable.','آخر ١٠٠ صفقة فقط؛ الترقيم غير متاح.')),
     if(d.failedListings>0)ShehnatCallout(message:'${tr('Some listings could not be fully loaded','تعذر تحميل بعض الصفقات بالكامل')}: ${d.failedListings}'),
     Material(type:MaterialType.transparency,child:CheckboxListTile(value:assignedOnly,title:Text(tr('Assigned actions only','الإجراءات المسندة فقط')),onChanged:(v)=>setState(()=>assignedOnly=v==true))),
     if(rows.isEmpty)ShehnatEmptyState(title:tr('No matching loaded shipments','لا توجد شحنات مطابقة محملة')),
     for(final entry in rows.toList().asMap().entries)...[
       BrokerContainerDoorCard(
         eyebrow:entry.value.reference,
         title:entry.value.workspace.summary.name,
         doorIndex:entry.key,
         body:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
           Wrap(spacing:8,runSpacing:6,children:[
             BrokerStatusPill(
               status:entry.value.workspace.execution.activated?'live':'pending_review',
               label:'${tr('Stage','المرحلة')} ${entry.value.workspace.execution.stage} · ${tr('Assigned actions','الإجراءات المسندة')} ${assigned(entry.value)}',
             ),
             BrokerStatusPill(
               status:entry.value.workspace.execution.activated?'approved':'returned',
               label:entry.value.workspace.execution.activated?tr('Activated','مفعلة'):tr('Awaiting Operations activation','بانتظار تفعيل العمليات'),
             ),
           ]),
           for(final st in entry.value.workspace.execution.steps.where((st)=>st.ownedBy(widget.repository.actorId)&&!st.finished))...[
             const SizedBox(height:6),
             Text('${st.name} · ${st.status}'),
           ],
           const SizedBox(height:ShehnatSpace.space2),
           ShehnatButton(label:tr('View execution','عرض التنفيذ'),onPressed:widget.repository.isCurrent?()=>widget.onOpen(entry.value.listingId,entry.value.workspace.summary.id):null),
         ]),
       ),
       const SizedBox(height:ShehnatSpace.space2),
     ],
   ]);
 });
}
