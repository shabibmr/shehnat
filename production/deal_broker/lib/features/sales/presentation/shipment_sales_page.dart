import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import '../domain/sales.dart';
import '../data/sales_repository.dart';
import 'sales_draft_form.dart';
import 'bloc/sales_bloc.dart';
import 'bloc/sales_event.dart';
import 'bloc/sales_state.dart';
typedef InvoicePicker=Future<InvoiceDraft?> Function(SaleSnapshot snapshot);
typedef ReceiptPicker=Future<ReceiptDraft?> Function(SaleSnapshot snapshot);
class ShipmentSalesPage extends StatelessWidget{
 const ShipmentSalesPage({super.key,required this.repository,required this.shipmentId,required this.listingId,this.pickInvoice,this.pickReceipt,this.accounts=const []});
 final SalesRepository repository;final String shipmentId,listingId;
 final InvoicePicker? pickInvoice;final ReceiptPicker? pickReceipt;final List<SalesAccount> accounts;
 @override Widget build(BuildContext context)=>BlocProvider(key:ValueKey((repository,listingId,shipmentId)),
   create:(_)=>SalesBloc(repository,listingId,shipmentId)..add(const SalesLoad()),child:_SalesBody(pickInvoice:pickInvoice,pickReceipt:pickReceipt,accounts:accounts));
}
class _SalesBody extends StatefulWidget{
 const _SalesBody({this.pickInvoice,this.pickReceipt,required this.accounts});
 final InvoicePicker? pickInvoice;final ReceiptPicker? pickReceipt;final List<SalesAccount> accounts;
 @override State<_SalesBody> createState()=>_SalesBodyState();
}
class _SalesBodyState extends State<_SalesBody>{
 bool reviewing=false;String? error,evidenceMessage;SalesState? evidenceState;
 String tr(String en,String ar)=>Localizations.localeOf(context).languageCode=='ar'?ar:en;
 Future<void> verifyEvidence(SalesState s,{ReceiptRecord? receipt,int offset=0})async{
   if(reviewing)return;
   final bloc=context.read<SalesBloc>();
   setState((){reviewing=true;evidenceMessage=null;evidenceState=s;});
   try{
     await bloc.repo.verifyEvidence(bloc.listingId,s.snapshot!,receipt:receipt,offset:offset);
     if(mounted&&!bloc.isClosed&&bloc.repo.isCurrent&&identical(bloc.state,s)){
       setState(()=>evidenceMessage=tr('Stored evidence verified.','تم التحقق من المستند المخزن.'));
     }
   }catch(_){
     if(mounted&&!bloc.isClosed&&bloc.repo.isCurrent&&identical(bloc.state,s)){
       setState(()=>evidenceMessage=tr('Evidence unavailable or changed. Refresh and try again.','المستند غير متاح أو تغير. حدّث وحاول مجدداً.'));
     }
   }finally{if(mounted)setState(()=>reviewing=false);}
 }
 Future<void> review(SalesState s,String kind,{SalesIntent? pending,ReceiptRecord? record})async{
   if(reviewing)return;final bloc=context.read<SalesBloc>(),snapshot=s.snapshot!;
   setState(()=>reviewing=true);
   try{
     final SalesEvent event;final String details;
     if(pending!=null){event=SalesRetry(pending);details='${pending.kind} · ${pending.targetId}\n${pending.body}';}
     else if(record!=null){
       final e=await pickSalesEvidence(bloc.repo,snapshot.shipmentId,'sale_receipt');if(e==null)return;
       event=SalesCorrect(record,e);details='${record.id}\n${e.versionId}';
     }else{
       Object? draft;
       if(kind=='invoice'&&widget.pickInvoice!=null){draft=await widget.pickInvoice!(snapshot);}
       else if(kind=='receipt'&&widget.pickReceipt!=null){draft=await widget.pickReceipt!(snapshot);}
       else{
         List<SalesJson> expenses=[];
         if(kind=='proceeds'){
           await bloc.repo.requireScope(bloc.listingId,bloc.shipmentId);
           final raw=await bloc.repo.api.get('/api/v1/shipments/${bloc.shipmentId}/expenses');
           expenses=(raw['items'] as List).whereType<Map>().where((e)=>const {'proposed','approved'}.contains(e['status'])).map((e)=>Map<String,dynamic>.from(e)).toList();
         }
         if(!mounted||bloc.isClosed||!bloc.repo.isCurrent)return;
         draft=await Navigator.push<Object>(context,MaterialPageRoute(builder:(_)=>SalesDraftForm(repository:bloc.repo,snapshot:snapshot,kind:kind,accounts:widget.accounts,
           receipts:s.proceeds!.receipts.where((r)=>salesCents(r['available_cents'],signed:true)>BigInt.zero).toList(),expenses:expenses)));
       }
       if(draft==null)return;
       if(draft is InvoiceDraft){event=SalesInvoice(snapshot,draft);details=draft.toJson().toString();}
       else if(draft is ReceiptDraft){event=SalesReceipt(snapshot,draft);details=draft.toJson().toString();}
       else if(draft is ProceedsDraft){event=SalesProceeds(draft);details='${draft.expenseId}\n${draft.toJson()}';}
       else{throw StateError('Invalid draft');}
     }
     if(!mounted||bloc.isClosed||!bloc.repo.isCurrent)return;
     final ok=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title:Text(tr('Confirm submission','تأكيد الإرسال')),
       content:SingleChildScrollView(child:Text('$details\n${tr('Independent review required. Not a posted payment.','يلزم تحقق مستقل. ليست دفعة مرحّلة.')}')),
       actions:[ShehnatButton(label:tr('Cancel','إلغاء'),variant:ShehnatButtonVariant.secondary,onPressed:()=>Navigator.pop(c,false)),ShehnatButton(label:tr('Confirm','تأكيد'),onPressed:()=>Navigator.pop(c,true))]));
     if(ok==true&&mounted&&!bloc.isClosed&&bloc.repo.isCurrent&&identical(bloc.state,s))bloc.add(event);
   }catch(_){if(mounted)setState(()=>error=tr('Submission preparation unavailable.','إعداد الإرسال غير متاح.'));}
   finally{if(mounted)setState(()=>reviewing=false);}
 }
 @override Widget build(BuildContext context)=>BlocBuilder<SalesBloc,SalesState>(builder:(c,s){
   final bloc=c.read<SalesBloc>(),snap=s.snapshot,p=s.proceeds;
   if(!bloc.repo.isCurrent)return Center(child:ShehnatEmptyState(title:tr('Sales unavailable','المبيعات غير متاحة')));
   if(snap==null||p==null)return Center(child:s.busy?const CircularProgressIndicator():ShehnatEmptyState(title:tr('Sales unavailable','المبيعات غير متاحة'),action:ShehnatButton(label:tr('Refresh','تحديث'),onPressed:()=>bloc.add(const SalesLoad()))));
   final sale=snap.sale,enabled=s.canWrite&&s.storageReady&&!reviewing&&!s.busy&&bloc.repo.isCurrent;
   final fresh=enabled&&!s.uncertain&&s.shipmentPending==null&&s.listingPending==null;
   return ListView(padding:const EdgeInsets.all(ShehnatSpace.space2),children:[
     ShehnatDocHeader(title:tr('Sales and collections','المبيعات والتحصيل')),
     if(error!=null)ShehnatCallout(message:error!),
     if(evidenceMessage!=null&&identical(evidenceState,s))ShehnatCallout(message:evidenceMessage!),
     if(!bloc.repo.allowWrites)ShehnatCallout(message:tr('Read-only sales. Commands are disabled.','المبيعات للقراءة فقط. الأوامر معطلة.')),
     if(bloc.repo.allowWrites&&!s.storageReady)ShehnatCallout(message:tr('Secure command storage unavailable; submissions disabled.','تخزين الأوامر الآمن غير متاح؛ الإرسال معطل.')),
     if(s.uncertain||s.shipmentPending!=null||s.listingPending!=null)ShehnatCallout(message:tr('Previous command requires reconciliation; do not create another.','الأمر السابق يتطلب تسوية؛ لا تنشئ أمراً جديداً.')),
     for(final pending in [s.shipmentPending,s.listingPending])if(pending!=null)
       ShehnatButton(label:'${tr('Retry saved command','إعادة محاولة الأمر المحفوظ')} · ${pending.kind}',onPressed:enabled?()=>review(s,pending.kind,pending:pending):null),
     if(sale==null||sale.canCorrect)ShehnatButton(label:sale==null?tr('Record invoice','تسجيل فاتورة'):tr('Correct invoice','تصحيح الفاتورة'),onPressed:fresh?()=>review(s,'invoice'):null),
     if(sale!=null)ShehnatPanel(title:tr('Invoice and collection','الفاتورة والتحصيل'),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
       Text('${sale.reference??''} · ${sale.status}'),Text(sale.collectionStatus),if(sale.reason!=null)Text(sale.reason!),
       if(sale.evidenceVersionId!=null)ShehnatButton(label:tr('Verify stored invoice evidence','تحقق من مستند الفاتورة المخزن'),onPressed:reviewing||s.busy?null:()=>verifyEvidence(s)),
       for(final x in {tr('Expected sales','المبيعات المتوقعة'):sale.expected,tr('Invoice','الفاتورة'):sale.invoice,tr('Confirmed receipts','المقبوضات المؤكدة'):sale.received,tr('Approved shortfall','العجز المعتمد'):sale.shortfall,tr('Outstanding','المتبقي'):sale.outstanding}.entries)
         ShehnatMoneyRow(label:x.key,amount:salesMoney(x.value),currency:'USD',asOf:'Latest refresh',source:'Server sale summary'),
       if(sale.canSubmitReceipt)ShehnatButton(label:tr('Record buyer payment','تسجيل دفعة المشتري'),onPressed:fresh&&(widget.accounts.isNotEmpty||widget.pickReceipt!=null)?()=>review(s,'receipt'):null),
       if(widget.accounts.isEmpty&&widget.pickReceipt==null)ShehnatCallout(message:tr('Authorized receiving account selector unavailable.','اختيار حساب الاستلام المصرح به غير متاح.')),
       if(!snap.executionEnabled)ShehnatCallout(message:tr('Financial posting disabled.','الترحيل المالي معطل.')),
     ])),
     ShehnatPanel(title:tr('Receipt verification','التحقق من المقبوضات'),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
       ShehnatCallout(message:tr('Your authorized receipt history; not a complete accounting statement.','سجل المقبوضات المصرح لك بعرضه؛ وليس كشف حساب كاملاً.')),
       for(final raw in s.receipts)...[
         Text('${raw['status']} · USD ${salesMoney(salesCents(raw['amount_cents']))}'),
         if(raw['decision_reason']!=null)Text(raw['decision_reason'] as String),
         if(raw['posted_receipt_id']!=null)SelectableText(raw['posted_receipt_id'] as String),
         if(raw['evidence_version_id']!=null)ShehnatButton(label:tr('Verify stored receipt evidence','تحقق من مستند المقبوضات المخزن'),onPressed:reviewing||s.busy?null:()=>verifyEvidence(s,receipt:ReceiptRecord.fromJson(raw),offset:(s.receipts.indexOf(raw)~/100)*100)),
         if(raw['status']=='returned'&&raw['evidence_version_id']!=null)ShehnatButton(label:tr('Correct evidence','تصحيح المستند'),onPressed:fresh?()=>review(s,'receipt',record:ReceiptRecord.fromJson(raw)):null),
       ],
       if(s.receiptMore)ShehnatButton(label:tr('More receipts','مزيد من المقبوضات'),onPressed:reviewing?null:()=>bloc.add(const SalesMore('receipt'))),
     ])),
     ShehnatPanel(title:tr('Payment shortfalls','عجز المدفوعات'),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
       ShehnatCallout(message:tr('Only shortfalls visible to your account are shown.','يتم عرض حالات العجز المتاحة لحسابك فقط.')),
       for(final raw in s.shortfalls)...[Text('${raw['status']} · USD ${salesMoney(salesCents(raw['amount_cents']))}'),if(raw['reason']!=null)Text(raw['reason'] as String)],
       if(s.shortfallMore)ShehnatButton(label:tr('More shortfalls','مزيد من العجز'),onPressed:reviewing?null:()=>bloc.add(const SalesMore('shortfall'))),
       ShehnatCallout(message:tr('Staff decisions only.','قرارات الموظفين فقط.')),
     ])),
     ShehnatPanel(title:tr('Listing proceeds','عائدات الصفقة'),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
       for(final x in {tr('Received','المستلم'):p.received,tr('Reserved','المحجوز'):p.reserved,tr('Consumed','المستخدم'):p.consumed,tr('Available','المتاح'):p.available}.entries)
         ShehnatMoneyRow(label:x.key,amount:salesMoney(x.value),currency:'USD',asOf:'Latest refresh',source:'Server proceeds summary'),
       Text(p.reconciliation),
       for(final raw in s.utilizations)Text('${raw['status']} · USD ${salesMoney(salesCents(raw['amount_cents']))}'),
       if(s.proceedsMore)ShehnatButton(label:tr('More utilization requests','مزيد من طلبات الاستخدام'),onPressed:reviewing?null:()=>bloc.add(const SalesMore('proceeds'))),
       ShehnatPanel(title:tr('Posted source receipts','المقبوضات المصدر المرحلة'),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
         for(final raw in s.sources)ShehnatPanel(title:raw['id'] as String,child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
           Text('${tr('Shipment','الشحنة')}: ${raw['shipment_id']}'),
           for(final entry in {tr('Received','المستلم'):'amount_cents',tr('Reserved','المحجوز'):'reserved_cents',tr('Consumed','المستخدم'):'consumed_cents',tr('Available','المتاح'):'available_cents'}.entries)
             Text('${entry.key}: USD ${salesMoney(salesCents(raw[entry.value],signed:entry.value=='available_cents'))}'),
         ])),
         if(s.sourceMore)ShehnatButton(label:tr('More source receipts','مزيد من المقبوضات المصدر'),onPressed:reviewing?null:()=>bloc.add(const SalesMore('source'))),
         ShehnatCallout(message:tr('Source receipt history is separate from utilization requests. Available proceeds are not withdrawable funds.','سجل المقبوضات المصدر مستقل عن طلبات الاستخدام. العائدات المتاحة ليست أموالاً قابلة للسحب.')),
       ])),
       ShehnatButton(label:tr('Request proceeds allocation','طلب تخصيص العائدات'),onPressed:fresh&&p.reconciliation=='matched'&&p.available>BigInt.zero?()=>review(s,'proceeds'):null),
       ShehnatCallout(message:tr('Independent authorization required; not withdrawable funds.','يلزم تفويض مستقل؛ ليست أموالاً قابلة للسحب.')),
     ])),
     if(s.submissions.isNotEmpty)ShehnatPanel(title:tr('Saved submission references','مراجع الإرسال المحفوظة'),child:Column(children:[for(final x in s.submissions)Text('${x.intent.kind} · ${x.resultId}')])),
     ShehnatButton(label:tr('Refresh','تحديث'),variant:ShehnatButtonVariant.secondary,onPressed:reviewing?null:()=>bloc.add(const SalesLoad())),
   ]);
 });
}
