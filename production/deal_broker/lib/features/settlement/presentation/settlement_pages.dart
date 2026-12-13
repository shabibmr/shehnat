import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import '../domain/completion.dart';
import '../data/settlement_repository.dart';
import 'bloc/settlement_bloc.dart';
import 'bloc/settlement_event.dart';
import 'bloc/settlement_state.dart';

String _tr(BuildContext c,String en,String ar)=>Localizations.localeOf(c).languageCode=='ar'?ar:en;
Widget _unavailable(BuildContext c,SettlementState s)=>Center(child:s.loading?const CircularProgressIndicator():ShehnatEmptyState(title:_tr(c,'Financial data unavailable','البيانات المالية غير متاحة'),action:ShehnatButton(label:_tr(c,'Refresh','تحديث'),onPressed:()=>c.read<SettlementBloc>().add(const SettlementRefresh()))));
class ListingCompletionPage extends StatelessWidget{
 const ListingCompletionPage({super.key,required this.repository,required this.listingId});
 final SettlementRepository repository;final String listingId;
 @override Widget build(BuildContext context)=>BlocProvider(key:ValueKey((repository,listingId)),create:(_)=>SettlementBloc(repository,listingId:listingId)..add(const SettlementRefresh()),child:const _CompletionBody());
}
class _CompletionBody extends StatelessWidget{
 const _CompletionBody();
 @override Widget build(BuildContext context)=>BlocBuilder<SettlementBloc,SettlementState>(builder:(c,s){
   final v=s.summary;if(!c.read<SettlementBloc>().repo.isCurrent||v==null)return _unavailable(c,s);
   String tr(String en,String ar)=>_tr(c,en,ar);
   final asOf=v.observedAt.toIso8601String();
   Widget money(String label,BigInt? n)=>n==null?Text('$label: ${tr('Unavailable','غير متاح')}'):ShehnatMoneyRow(label:label,amount:settlementMoney(n),currency:'USD',asOf:asOf,source:'Server summaries / approved plan');
   return ListView(padding:const EdgeInsets.all(ShehnatSpace.space2),children:[
     ShehnatDocHeader(title:tr('Listing completion','إكمال الصفقة'),subtitle:'${v.reference} · ${v.status}',meta:asOf),
     ShehnatPanel(title:tr('Expected versus observed cash result','النتيجة النقدية المتوقعة والفعلية'),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
       money(tr('Expected sales','المبيعات المتوقعة'),v.expectedSales),money(tr('Confirmed sale receipts','مقبوضات المبيعات المؤكدة'),v.confirmedSales),money(tr('Revenue variance','انحراف الإيرادات'),v.revenueVariance),
       money(tr('Approved original goods and step budget','ميزانية البضائع والخطوات الأصلية المعتمدة'),v.plannedCost),money(tr('Posted expense payments','مدفوعات المصروفات المرحلة'),v.paidCosts),money(tr('Paid costs vs original budget','المدفوع مقابل الميزانية الأصلية'),v.paidCostVariance),
       money(tr('Effective amended goods and step budget','ميزانية البضائع والخطوات المعدلة الفعلية'),v.effectivePlannedCost),money(tr('Amended budget change','تغير الميزانية المعدلة'),v.amendedBudgetVariance),money(tr('Paid costs vs effective budget','المدفوع مقابل الميزانية الفعلية'),v.paidVsEffectiveBudget),
       money(tr('Expected gross proxy','مؤشر الإجمالي المتوقع'),v.plannedGross),money(tr('Observed gross cash result','النتيجة النقدية الإجمالية'),v.observedGross),money(tr('Gross proxy variance','انحراف المؤشر الإجمالي'),v.grossVariance),
       ShehnatCallout(message:tr('Cash diagnostic only; not final net profit. Original approved budget excludes live-added steps and is not total accrued cost. Unpaid obligations and fees remain unresolved.','مؤشر نقدي فقط وليس صافي الربح النهائي. الميزانية الأصلية تستثني الخطوات المضافة ولا تمثل جميع التكاليف المستحقة.')),
     ])),
     ShehnatPanel(title:tr('Capital and escrow','رأس المال والضمان'),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
       money(tr('Original funding target','هدف التمويل الأصلي'),v.originalTarget),money(tr('Initial capital','رأس المال الأولي'),v.initialCapital),money(tr('Treasury overrun capital','رأس مال تجاوز الخزينة'),v.overrunCapital),money(tr('Net capital','صافي رأس المال'),v.netCapital),
       money(tr('Reserved proceeds','العائدات المحجوزة'),v.reservedProceeds),money(tr('Expected escrow','الضمان المتوقع'),v.expectedEscrow),money(tr('Actual escrow','الضمان الفعلي'),v.actualEscrow),
       Text('${tr('Server reconciliation','تسوية الخادم')}: ${v.reconciliation}'),
       ShehnatCallout(message:tr('Read across endpoints; double-read checks are not an atomic settlement snapshot.','قراءات من عدة واجهات؛ التحقق المزدوج ليس لقطة تسوية ذرية.')),
     ])),
     ShehnatPanel(title:tr('Completion diagnostics','تشخيص الإكمال'),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
       for(final diagnostic in v.diagnostics)Text(diagnostic),
       Text('${tr('Visible unresolved proceeds','العائدات غير المحسومة الظاهرة')}: ${v.pendingProceeds}'),
       Text('${tr('Visible unresolved overruns','التجاوزات غير المحسومة الظاهرة')}: ${v.pendingOverruns}'),
       for(final sh in v.shipments)ShehnatPanel(title:sh.name,child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
         Text('${tr('Stage','المرحلة')} ${sh.stage??tr('Unavailable','غير متاح')} · ${sh.collectionStatus}'),Text('${tr('Open steps','الخطوات المفتوحة')}: ${sh.openSteps}'),
         Text('${tr('Visible unpaid expenses','المصروفات غير المدفوعة الظاهرة')}: ${sh.pendingExpenses}'),
         Text('${tr('Visible unresolved collection requests','طلبات التحصيل غير المحسومة الظاهرة')}: ${sh.pendingReceipts}'),
         money(tr('Original approved budget','الميزانية الأصلية المعتمدة'),sh.plannedCosts),money(tr('Effective amended budget','الميزانية المعدلة الفعلية'),sh.effectiveCosts),money(tr('Observed cash result','النتيجة النقدية الفعلية'),sh.observedCash),money(tr('Expected sales','المبيعات المتوقعة'),sh.expectedSales),money(tr('Confirmed receipts','المقبوضات المؤكدة'),sh.confirmedSales),money(tr('Paid expenses','المصروفات المدفوعة'),sh.paidCosts),money(tr('Outstanding','المتبقي'),sh.outstanding),
         if(sh.collectionHistoryRestricted)ShehnatCallout(message:tr('Receipt and shortfall history is limited to records visible to this account.','سجل المقبوضات والعجز يقتصر على السجلات المتاحة لهذا الحساب.')),
         if(sh.incompleteHistory)ShehnatCallout(message:tr('History incomplete; not all obligations visible.','السجل غير مكتمل؛ ليست جميع الالتزامات ظاهرة.')),
       ])),
     ])),
     ShehnatPanel(title:tr('Approved settlement statement','بيان التسوية المعتمد'),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
       for(final label in [tr('Settlement proposal','اقتراح التسوية'),tr('Approved financial rule version','نسخة القاعدة المالية المعتمدة'),tr('Platform fee','رسوم المنصة'),tr('Manager performance share','حصة أداء المدير'),tr('Capital return and loss allocation','إعادة رأس المال وتوزيع الخسائر'),tr('Approval and journal posting','الموافقة والترحيل')])Text('$label: ${tr('Unavailable','غير متاح')}'),
       ShehnatCallout(message:tr('No approved broker settlement statement API. No local allocation or PDF settlement statement.','لا توجد واجهة بيان تسوية معتمدة للوسيط. لا توزيع محلي أو بيان تسوية PDF.')),
     ])),
     ShehnatButton(label:tr('Refresh','تحديث'),variant:ShehnatButtonVariant.secondary,onPressed:()=>c.read<SettlementBloc>().add(const SettlementRefresh())),
   ]);
 });
}
class SettlementHistoryPage extends StatelessWidget{
 const SettlementHistoryPage({super.key,required this.repository,required this.onOpen});
 final SettlementRepository repository;final ValueChanged<String> onOpen;
 @override Widget build(BuildContext context)=>BlocProvider(key:ObjectKey(repository),create:(_)=>SettlementBloc(repository)..add(const SettlementRefresh()),child:_HistoryBody(onOpen:onOpen));
}
class _HistoryBody extends StatefulWidget{
 const _HistoryBody({required this.onOpen});final ValueChanged<String> onOpen;
 @override State<_HistoryBody> createState()=>_HistoryBodyState();
}
class _HistoryBodyState extends State<_HistoryBody>{
 String filter='all',query='';
 @override Widget build(BuildContext context)=>BlocBuilder<SettlementBloc,SettlementState>(builder:(c,s){
   final h=s.history;if(!c.read<SettlementBloc>().repo.isCurrent||h==null)return _unavailable(c,s);
   String tr(String en,String ar)=>_tr(c,en,ar);
   final rows=h.items.where((l)=>(filter=='all'||l['status']==filter)&&('${l['name']??''} ${l['listing_number']}').toLowerCase().contains(query.toLowerCase())).toList();
   return ListView(padding:const EdgeInsets.all(ShehnatSpace.space2),children:[
     ShehnatDocHeader(title:tr('Listing financial history','السجل المالي للصفقات')),
     ShehnatCallout(message:tr('Listing status is not settlement status; historical settlement reports unavailable.','حالة الصفقة ليست حالة التسوية؛ تقارير التسوية التاريخية غير متاحة.')),
     if(h.truncated)ShehnatCallout(message:tr('Latest 100 owned listings only.','آخر ١٠٠ صفقة مملوكة فقط.')),
     ShehnatTextField(label:tr('Search listing','بحث عن صفقة'),onChanged:(v)=>setState(()=>query=v)),
     DropdownButtonFormField<String>(initialValue:filter,items:['all','live','completed','approved','cancelled'].map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),onChanged:(v)=>setState(()=>filter=v??'all')),
     if(rows.isEmpty)ShehnatEmptyState(title:tr('No matching listings','لا توجد صفقات مطابقة')),
     for(final l in rows)ShehnatPanel(title:(l['name']??l['listing_number']) as String,child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
       Text(l['status'] as String),ShehnatButton(label:tr('View completion summary','عرض ملخص الإكمال'),variant:ShehnatButtonVariant.secondary,onPressed:c.read<SettlementBloc>().repo.isCurrent?()=>widget.onOpen(settlementId(l['id'])):null),
     ])),
     ShehnatButton(label:tr('Refresh','تحديث'),onPressed:()=>c.read<SettlementBloc>().add(const SettlementRefresh())),
   ]);
 });
}
