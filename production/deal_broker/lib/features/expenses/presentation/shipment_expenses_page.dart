import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import '../domain/expenses.dart';
import '../data/expense_repository.dart';
import 'bloc/expense_bloc.dart';
import 'bloc/expense_event.dart';
import 'bloc/expense_state.dart';
typedef ExpenseDraftPicker=Future<ExpenseDraft?> Function();
class ShipmentExpensesPage extends StatelessWidget{
 const ShipmentExpensesPage({super.key,required this.repository,required this.listingId,required this.shipmentId,this.pickDraft});
 final ExpenseRepository repository;final String listingId,shipmentId;
 final ExpenseDraftPicker? pickDraft;
 @override Widget build(BuildContext context)=>BlocProvider(key:ValueKey((repository,listingId,shipmentId)),
   create:(_)=>ExpenseBloc(repository,listingId,shipmentId)..add(const ExpenseLoad()),child:_ExpenseBody(pickDraft:pickDraft));
}
class _ExpenseBody extends StatefulWidget{
 const _ExpenseBody({this.pickDraft});final ExpenseDraftPicker? pickDraft;
 @override State<_ExpenseBody> createState()=>_ExpenseBodyState();
}
class _ExpenseBodyState extends State<_ExpenseBody>{
 bool confirming=false;
 String tr(String en,String ar)=>Localizations.localeOf(context).languageCode=='ar'?ar:en;
 Future<void> propose(ExpenseState s)async{
   if(confirming)return;
   final bloc=context.read<ExpenseBloc>();setState(()=>confirming=true);
   try{
     final pending=s.pending,d=pending?.draft??await widget.pickDraft?.call();
     if(d==null||!mounted||bloc.isClosed||!bloc.repo.isCurrent)return;
     final ok=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(
       title:Text(pending==null?tr('Submit proposal?','إرسال الاقتراح؟'):tr('Retry original proposal?','إعادة محاولة الاقتراح الأصلي؟')),
       content:Text('${d.description}\n${d.kind}\nUSD ${expenseMoney(expenseCents(d.amountCents))}\n${d.evidence.versionId}\n${tr('No payment is authorized.','لا يتم تفويض أي دفع.')}'),
       actions:[ShehnatButton(label:tr('Cancel','إلغاء'),variant:ShehnatButtonVariant.secondary,onPressed:()=>Navigator.pop(c,false)),
         ShehnatButton(label:tr('Confirm','تأكيد'),onPressed:()=>Navigator.pop(c,true))]));
     if(ok==true&&mounted&&!bloc.isClosed&&bloc.repo.isCurrent&&identical(bloc.state,s))bloc.add(pending==null?ExpenseSubmit(s.plan!,d):ExpenseRetry(pending));
   }finally{if(mounted)setState(()=>confirming=false);}
 }
 Future<void> quote(ExpenseRecord e)async{
   final bloc=context.read<ExpenseBloc>();
   try{
     final q=await bloc.repo.quote(bloc.listingId,e);
     if(!mounted||bloc.isClosed||!bloc.repo.isCurrent)return;
     await showDialog<void>(context:context,builder:(c)=>AlertDialog(title:Text(tr('Server overrun assessment','تقييم التجاوز من الخادم')),
       content:Column(mainAxisSize:MainAxisSize.min,children:[
         Text('${tr('Budget excess','تجاوز الميزانية')}: USD ${expenseMoney(q.excess)}'),
         Text('${tr('Proceeds allocation','تخصيص العائدات')}: USD ${expenseMoney(q.proceeds)}'),
         Text('${tr('Capital shortfall','عجز رأس المال')}: USD ${expenseMoney(q.shortfall)}'),
         ShehnatCallout(message:tr('Operations and Treasury authorization required.','يلزم تفويض العمليات والخزينة.')),
       ]),actions:[ShehnatButton(label:tr('Close','إغلاق'),onPressed:()=>Navigator.pop(c))]));
   }catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(tr('Quote unavailable','التقييم غير متاح'))));}
 }
 @override Widget build(BuildContext context)=>BlocBuilder<ExpenseBloc,ExpenseState>(builder:(c,s){
   final bloc=c.read<ExpenseBloc>(),p=s.plan,e=s.expenses,o=s.overruns;
   if(!bloc.repo.isCurrent)return Center(child:ShehnatEmptyState(title:tr('Expenses unavailable','المصروفات غير متاحة')));
   if(p==null||e==null||o==null){return Center(child:s.busy?const CircularProgressIndicator():ShehnatEmptyState(title:tr('Expenses unavailable','المصروفات غير متاحة'),
     action:ShehnatButton(label:tr('Refresh','تحديث'),onPressed:()=>bloc.add(const ExpenseLoad()))));}
   final enabled=s.canWrite&&s.storageReady&&!s.busy&&!confirming&&bloc.repo.isCurrent;
   final visibleActual=e.items.where((r)=>r.status!='rejected').fold(BigInt.zero,(n,r)=>n+(r.actual??BigInt.zero));
   Widget row(String label,BigInt amount,String source)=>ShehnatMoneyRow(label:label,amount:expenseMoney(amount),currency:'USD',asOf:'Latest refresh',source:source);
   const serverSource='Approved plan / expense summary',clientSource='Client comparison of server amounts',pageSource='Loaded expense history, not a server total';
   return ListView(padding:const EdgeInsets.all(ShehnatSpace.space2),children:[
     ShehnatDocHeader(title:tr('Shipment expenses','مصروفات الشحنة')),
     if(s.busy)const LinearProgressIndicator(),
     ShehnatPanel(title:tr('Approved budget and payments','الميزانية المعتمدة والمدفوعات'),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
       row(tr('Goods budget','ميزانية البضاعة'),p.goods,serverSource),
       row(tr('Original approved budget','الميزانية الأصلية المعتمدة'),p.originalTotal,serverSource),
       row(tr('Total planned','إجمالي المخطط'),p.total,serverSource),
       row(tr('Confirmed paid','المدفوع المؤكد'),e.totalPaid,serverSource),
       row(tr('Original budget less paid','الميزانية الأصلية ناقص المدفوع'),p.originalTotal-e.totalPaid,clientSource),
       row(tr('Loaded non-rejected proposals','الاقتراحات المحملة غير المرفوضة'),visibleActual,pageSource),
       if(s.effectiveBudget!=null)...[
         ShehnatMoneyRow(label:tr('Effective amended budget','الميزانية المعدلة الفعلية'),amount:expenseMoney(s.effectiveBudget!),currency:'USD',asOf:'Latest refresh',source:'Verified effective plan projections'),
         row(tr('Paid vs effective budget','المدفوع مقابل الميزانية الفعلية'),e.totalPaid-s.effectiveBudget!,clientSource),
       ]else Text(tr('Effective amended budget unavailable','الميزانية المعدلة الفعلية غير متاحة')),
       for(final x in p.steps.entries)Text('${p.names[x.key]}: USD ${expenseMoney(x.value)}'),
       ShehnatCallout(message:tr('Original budget excludes live-added steps. Total planned is recorded step cost, not the effective amended budget. Budget comparisons are not free escrow; the reads are not atomic.','الميزانية الأصلية تستثني الخطوات المضافة. الإجمالي المخطط ليس الميزانية المعدلة الفعلية. المقارنات ليست رصيد ضمان متاحاً؛ القراءات ليست ذرية.')),
       if(!e.executionEnabled)ShehnatCallout(message:tr('Payment execution disabled.','تنفيذ الدفع معطل.')),
     ])),
     if(!bloc.repo.allowWrites)ShehnatCallout(message:tr('Read-only expenses. Commands are disabled.','المصروفات للقراءة فقط. الأوامر معطلة.')),
     if(bloc.repo.allowWrites&&!s.storageReady)ShehnatCallout(message:tr('Secure proposal storage unavailable; submission disabled.','تخزين الاقتراح الآمن غير متاح؛ الإرسال معطل.')),
     if(s.uncertain||s.pending!=null)ShehnatCallout(message:tr('Prior command requires reconciliation. Do not create another proposal.','يتطلب الأمر السابق تسوية. لا تنشئ اقتراحاً آخر.')),
     ShehnatButton(label:s.pending==null?tr('New expense proposal','اقتراح مصروف جديد'):tr('Retry original proposal','إعادة محاولة الاقتراح الأصلي'),
       onPressed:enabled&&(s.pending!=null||(!s.uncertain&&p.listingStatus=='live'&&widget.pickDraft!=null))?()=>propose(s):null),
     if(widget.pickDraft==null&&s.pending==null)ShehnatCallout(message:tr('Authorized category and evidence integration required.','يلزم ربط الفئة والمستندات المصرح بها.')),
     ShehnatButton(label:tr('Refresh','تحديث'),variant:ShehnatButtonVariant.secondary,onPressed:s.busy||confirming?null:()=>bloc.add(const ExpenseLoad())),
     if(e.hasMore)ShehnatCallout(message:tr('More expenses available; paid total is server-wide.','توجد مصروفات إضافية؛ إجمالي المدفوع من الخادم.')),
     for(final x in e.items)ShehnatPanel(title:x.description,child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
       Text('${x.kind} · ${x.status}'),
       Text('${tr('Budget bucket USD','بند الميزانية بالدولار')}: ${expenseMoney(x.planned)}'),
       if(x.actual!=null)Text('${tr('Proposed USD','المقترح بالدولار')}: ${expenseMoney(x.actual!)}'),
       if(x.paymentConfirmed)Text('${tr('Paid USD','المدفوع بالدولار')}: ${expenseMoney(x.paid!)}'),
       if(x.status=='proposed')ShehnatButton(label:tr('Overrun assessment','تقييم التجاوز'),variant:ShehnatButtonVariant.secondary,onPressed:s.busy?null:()=>quote(x)),
     ])),
     if(e.hasMore)ShehnatButton(label:tr('Load more expenses','تحميل المزيد من المصروفات'),variant:ShehnatButtonVariant.secondary,onPressed:s.busy||confirming?null:()=>bloc.add(const ExpenseMoreHistory())),
     if(s.receipts.isNotEmpty)ShehnatPanel(title:tr('Saved proposal receipts','إيصالات الاقتراح المحفوظة'),child:Column(children:[
       for(final saved in s.receipts)Text('${saved.intent.draft.description} · ${saved.receipt.id} · ${saved.receipt.status}'),
       ShehnatCallout(message:tr('Historical submission receipts, not current payment status.','إيصالات إرسال سابقة وليست حالة دفع حالية.')),
     ])),
     ShehnatPanel(title:tr('Treasury overrun funding','تمويل تجاوز الخزينة'),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
       for(final x in {tr('Initial capital','رأس المال الأولي'):o.initialCapital,tr('Overrun capital','رأس مال التجاوز'):o.overrunCapital,tr('Net capital','صافي رأس المال'):o.totalCapital,tr('Actual escrow','الضمان الفعلي'):o.actualEscrow,tr('Expected escrow','الضمان المتوقع'):o.expectedEscrow}.entries)
         if(x.value!=null)ShehnatMoneyRow(label:x.key,amount:expenseMoney(x.value!),currency:'USD',asOf:'Latest refresh',source:'Server reconciliation')else Text('${x.key}: ${tr('Unavailable','غير متاح')}'),
       Text('${tr('Reconciliation','التسوية')}: ${o.reconciliation}'),
       for(final row in s.rows)ShehnatPanel(title:row.status,child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
         Text('USD ${expenseMoney(row.shortfall)}'),Text(row.reason),if(row.decisionReason!=null)Text(row.decisionReason!),
       ])),
       if(s.hasMore)ShehnatButton(label:tr('Load more overruns','تحميل المزيد من التجاوزات'),variant:ShehnatButtonVariant.secondary,onPressed:s.busy?null:()=>bloc.add(const ExpenseMore())),
     ])),
   ]);
 });
}
