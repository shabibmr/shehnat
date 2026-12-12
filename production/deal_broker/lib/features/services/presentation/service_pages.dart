import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import '../domain/services.dart';
import '../data/services_repository.dart';
import 'bloc/services_bloc.dart';
import 'bloc/services_event.dart';
import 'bloc/services_state.dart';
String tr(BuildContext c,String en,String ar)=>Localizations.localeOf(c).languageCode=='ar'?ar:en;
class _ReadPage<T> extends StatelessWidget{
 const _ReadPage({required this.repo,required this.scope,required this.load,required this.builder});
 final BrokerServicesRepository repo;final String scope;final Future<T> Function() load;final Widget Function(BuildContext,T) builder;
 @override Widget build(BuildContext context)=>BlocProvider<ServicesBloc<T>>(key:ValueKey((repo,scope)),create:(_)=>ServicesBloc<T>(repo,load)..add(const ServicesRefresh()),child:BlocBuilder<ServicesBloc<T>,ServicesState<T>>(builder:(c,s){
   final data=s.data;if(!repo.isCurrent)return const SizedBox.shrink();
   if(data==null)return Center(child:s.loading?const CircularProgressIndicator():ShehnatEmptyState(title:tr(c,'Data unavailable','البيانات غير متاحة'),action:ShehnatButton(label:tr(c,'Refresh','تحديث'),onPressed:()=>c.read<ServicesBloc<T>>().add(const ServicesRefresh()))));
   return builder(c,data);
 }));
}
Widget refresh<T>(BuildContext c)=>ShehnatButton(label:tr(c,'Refresh','تحديث'),variant:ShehnatButtonVariant.secondary,onPressed:()=>c.read<ServicesBloc<T>>().add(const ServicesRefresh()));
class BrokerDocumentsPage extends StatelessWidget{
 const BrokerDocumentsPage({super.key,required this.repository});final BrokerServicesRepository repository;
 @override Widget build(BuildContext context)=>_ReadPage<DocumentIndex>(repo:repository,scope:'documents',load:repository.documents,builder:(c,d)=>_DocumentsBody(index:d));
}
class _DocumentsBody extends StatefulWidget{
 const _DocumentsBody({required this.index});final DocumentIndex index;
 @override State<_DocumentsBody> createState()=>_DocumentsBodyState();
}
class _DocumentsBodyState extends State<_DocumentsBody>{
 String type='',status='',query='';
 @override Widget build(BuildContext c){
   final rows=widget.index.filter(type,status:status,query:query);
   return ListView(padding:const EdgeInsets.all(ShehnatSpace.space2),children:[
     ShehnatDocHeader(title:tr(c,'Private document centre','مركز المستندات الخاصة')),
     ShehnatCallout(message:tr(c,'Metadata only. Document status is not scan status or approval. General preview and version history unavailable.','بيانات وصفية فقط. حالة المستند ليست حالة الفحص أو الموافقة. المعاينة العامة وسجل النسخ غير متاحين.')),
     ShehnatTextField(label:tr(c,'Search type, status or reference','بحث بالنوع أو الحالة أو المرجع'),onChanged:(v)=>setState(()=>query=v)),
     Wrap(spacing:ShehnatSpace.space1,children:[for(final t in ['',...widget.index.documents.map((d)=>d.type).toSet()])ChoiceChip(label:Text(t.isEmpty?tr(c,'All types','كل الأنواع'):t),selected:type==t,onSelected:(_)=>setState(()=>type=t))]),
     Wrap(spacing:ShehnatSpace.space1,children:[for(final s in ['',...widget.index.documents.map((d)=>d.status).toSet()])ChoiceChip(label:Text(s.isEmpty?tr(c,'All statuses','كل الحالات'):s),selected:status==s,onSelected:(_)=>setState(()=>status=s))]),
     for(final d in rows)ShehnatPanel(title:d.type,child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(d.status),Text(d.createdAt.toIso8601String()),SelectableText(d.id)])),
     if(rows.isEmpty)ShehnatEmptyState(title:tr(c,'No matching documents','لا توجد مستندات مطابقة')),
     if(widget.index.mayBeTruncated)ShehnatCallout(message:tr(c,'Latest 100 documents only.','آخر ١٠٠ مستند فقط.')),
     refresh<DocumentIndex>(c),
   ]);
 }
}
class BrokerActivitiesPage extends StatelessWidget{
 const BrokerActivitiesPage({super.key,required this.repository,required this.listingId,required this.onOpen});
 final BrokerServicesRepository repository;final String listingId;final ValueChanged<BrokerActivity> onOpen;
 @override Widget build(BuildContext context)=>_ReadPage<ActivitySnapshot>(repo:repository,scope:listingId,load:()async=>ActivitySnapshot(await repository.activities(listingId),listingsMayBeTruncated:false,failedListings:0),builder:(c,s)=>_ActivitiesBody(snapshot:s,onOpen:onOpen));
}
class BrokerActionDashboard extends StatelessWidget{
 const BrokerActionDashboard({super.key,required this.repository,required this.onOpen});
 final BrokerServicesRepository repository;final ValueChanged<BrokerActivity> onOpen;
 @override Widget build(BuildContext context)=>_ReadPage<ActivitySnapshot>(repo:repository,scope:'all-activities',load:repository.allActivities,builder:(c,s)=>_ActivitiesBody(snapshot:s,onOpen:onOpen));
}
class _ActivitiesBody extends StatefulWidget{
 const _ActivitiesBody({required this.snapshot,required this.onOpen});final ActivitySnapshot snapshot;final ValueChanged<BrokerActivity> onOpen;
 @override State<_ActivitiesBody> createState()=>_ActivitiesBodyState();
}
class _ActivitiesBodyState extends State<_ActivitiesBody>{
 String filter='all';
 @override Widget build(BuildContext c){
   final now=DateTime.now().toUtc(),rows=sortedActivities(widget.snapshot.items,now:now,filter:filter);
   return ListView(padding:const EdgeInsets.all(ShehnatSpace.space2),children:[
     ShehnatDocHeader(title:tr(c,'Current activities','الأنشطة الحالية')),
     ShehnatCallout(message:tr(c,'Derived review tasks, not delivered notifications or authorization. Deposit deadlines do not prove payment is due. Shipment deadlines are unavailable.','مهام مراجعة مشتقة وليست إشعارات مرسلة أو تفويضاً. موعد الإيداع لا يثبت استحقاق الدفع. مواعيد الشحن غير متاحة.')),
     if(widget.snapshot.listingsMayBeTruncated)ShehnatCallout(message:tr(c,'Latest 100 listings only.','آخر ١٠٠ صفقة فقط.')),
     if(widget.snapshot.failedListings>0)Text('${tr(c,'Listings unavailable','صفقات غير متاحة')}: ${widget.snapshot.failedListings}'),
     Wrap(spacing:ShehnatSpace.space1,children:[for(final entry in {'all':tr(c,'All','الكل'),'upcoming':tr(c,'Upcoming','القادمة'),'overdue':tr(c,'Past deadline','تجاوز الموعد'),'undated':tr(c,'Undated','بلا موعد')}.entries)ChoiceChip(label:Text(entry.value),selected:filter==entry.key,onSelected:(_)=>setState(()=>filter=entry.key))]),
     for(final a in rows)ShehnatPanel(title:a.label,child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
       Text(a.listingId),if(a.due!=null)Text('${tr(c,'Deadline UTC','الموعد UTC')}: ${a.due!.toIso8601String()}'),
       if(a.due!=null&&a.due!.isBefore(now))ShehnatCallout(message:tr(c,'Past deadline; verify current status.','تجاوز الموعد؛ تحقق من الحالة الحالية.')),
       ShehnatButton(label:tr(c,'Open activity','فتح النشاط'),onPressed:c.read<ServicesBloc<ActivitySnapshot>>().repo.isCurrent?()=>widget.onOpen(a):null),
     ])),
     if(rows.isEmpty)ShehnatEmptyState(title:tr(c,'No visible matching activities','لا توجد أنشطة ظاهرة مطابقة')),
     refresh<ActivitySnapshot>(c),
   ]);
 }
}
class BrokerReportPage extends StatelessWidget{
 const BrokerReportPage({super.key,required this.repository,required this.listingId});
 final BrokerServicesRepository repository;final String listingId;
 @override Widget build(BuildContext context)=>_ReadPage<ListingReport>(repo:repository,scope:listingId,load:()=>repository.report(listingId),builder:(c,r){
   final at=r.observedAt?.toIso8601String()??'Unknown';
   Widget money(String label,BigInt amount)=>ShehnatMoneyRow(label:label,amount:serviceMoney(amount),currency:'USD',asOf:at,source:'Server records / approved plan');
   return ListView(padding:const EdgeInsets.all(ShehnatSpace.space2),children:[
     ShehnatDocHeader(title:tr(c,'Listing report','تقرير الصفقة'),subtitle:'${r.reference} · ${r.status} · ${r.shipmentCount}'),
     ShehnatPanel(title:tr(c,'Cash performance','الأداء النقدي'),child:Column(children:[
       money(tr(c,'Funding target (cost proxy)','هدف التمويل (مؤشر التكلفة)'),r.plannedCost),money(tr(c,'Expected revenue','الإيرادات المتوقعة'),r.plannedRevenue),
       money(tr(c,'Confirmed receipts','المقبوضات المؤكدة'),r.receipts),money(tr(c,'Paid expenses','المصروفات المدفوعة'),r.paidCosts),
       money(tr(c,'Revenue variance','انحراف الإيرادات'),r.revenueVariance),money(tr(c,'Paid cost vs funding target','التكلفة المدفوعة مقابل هدف التمويل'),r.cashCostVariance),
       money(tr(c,'Observed gross cash','إجمالي النتيجة النقدية'),r.observedGross),money(tr(c,'Gross proxy variance','انحراف المؤشر الإجمالي'),r.grossVariance),
     ])),
     for(final sh in r.shipments)ShehnatPanel(title:sh.name,child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
       Text(sh.collectionStatus),money(tr(c,'Expected revenue','الإيرادات المتوقعة'),sh.plannedRevenue),money(tr(c,'Confirmed receipts','المقبوضات المؤكدة'),sh.receipts),
       money(tr(c,'Paid costs','التكاليف المدفوعة'),sh.paidCosts),money(tr(c,'Observed gross cash','إجمالي النتيجة النقدية'),sh.observedGross),
     ])),
     ShehnatCallout(message:tr(c,'Non-atomic cash diagnostics, not settled profit. Funding target is a planning proxy. Certified export unavailable.','مؤشرات نقدية غير ذرية وليست ربحاً مسوى. هدف التمويل مؤشر تخطيطي. التصدير المعتمد غير متاح.')),
     refresh<ListingReport>(c),
   ]);
 });
}
class BrokerExposurePage extends StatelessWidget{
 const BrokerExposurePage({super.key,required this.repository});final BrokerServicesRepository repository;
 @override Widget build(BuildContext context)=>_ReadPage<ExposureView>(repo:repository,scope:'exposure',load:repository.exposure,builder:(c,e)=>ListView(padding:const EdgeInsets.all(ShehnatSpace.space2),children:[
   ShehnatDocHeader(title:tr(c,'Approved exposure','التعرض المعتمد')),
   if(e.approvedLimit!=null)ShehnatMoneyRow(label:tr(c,'Approved exposure limit','حد التعرض المعتمد'),amount:serviceMoney(e.approvedLimit!),currency:'USD',asOf:'Latest refresh',source:'Manager profile')else Text(tr(c,'Limit unavailable','الحد غير متاح')),
   ShehnatCallout(message:tr(c,'Current utilization and remaining capacity require authoritative server data.','الاستخدام الحالي والسعة المتبقية يتطلبان بيانات معتمدة من الخادم.')),
   refresh<ExposureView>(c),
 ]));
}
class BrokerHelpPage extends StatelessWidget{
 const BrokerHelpPage({super.key});
 @override Widget build(BuildContext c)=>ListView(padding:const EdgeInsets.all(ShehnatSpace.space2),children:[
   ShehnatDocHeader(title:tr(c,'Help and support','المساعدة والدعم')),
   ShehnatPanel(title:tr(c,'Unconfirmed financial actions','الإجراءات المالية غير المؤكدة'),child:Text(tr(c,'Refresh and reconcile the original request. Do not create a second payment while the first is uncertain.','حدّث وسوّ الطلب الأصلي. لا تنشئ دفعة ثانية ما دامت الأولى غير مؤكدة.'))),
   ShehnatPanel(title:tr(c,'Approval and payout','الموافقة والدفع'),child:Text(tr(c,'An approval is not evidence of payment. Check the server-confirmed journal or payout status.','الموافقة ليست دليلاً على الدفع. تحقق من القيد أو حالة الدفع المؤكدة من الخادم.'))),
   ShehnatPanel(title:tr(c,'Privacy','الخصوصية'),child:Text(tr(c,'Never send passwords, access tokens, full bank details or identity documents in support messages. Use only verified official channels.','لا ترسل كلمات المرور أو رموز الوصول أو بيانات البنك الكاملة أو وثائق الهوية في رسائل الدعم. استخدم القنوات الرسمية الموثقة فقط.'))),
   ShehnatCallout(message:tr(c,'Support tickets, verified contact channels, notification inbox and delivery preferences are not connected.','تذاكر الدعم وقنوات الاتصال الموثقة وصندوق الإشعارات وتفضيلات التسليم غير متصلة.')),
 ]);
}
