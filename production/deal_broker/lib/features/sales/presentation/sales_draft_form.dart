import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import '../domain/sales.dart';
import '../data/sales_repository.dart';

Future<SalesEvidence?> pickSalesEvidence(SalesRepository repo,String shipment,String type)async{
 final file=await openFile(acceptedTypeGroups:[const XTypeGroup(label:'PDF and images',extensions:['pdf','png','jpg','jpeg'],uniformTypeIdentifiers:['com.adobe.pdf','public.png','public.jpeg'])]);
 if(file==null)return null;
 final size=await file.length();if(size<1||size>5*1024*1024)throw StateError('File exceeds permitted size');
 return repo.upload(shipment,type,file.name,await file.readAsBytes());
}
class SalesDraftForm extends StatefulWidget{
 const SalesDraftForm({super.key,required this.repository,required this.snapshot,required this.kind,this.accounts=const [],this.receipts=const [],this.expenses=const []});
 final SalesRepository repository;final SaleSnapshot snapshot;final String kind;
 final List<SalesAccount> accounts;final List<SalesJson> receipts,expenses;
 @override State<SalesDraftForm> createState()=>_SalesDraftFormState();
}
class _SalesDraftFormState extends State<SalesDraftForm>{
 final amount=TextEditingController(),reference=TextEditingController(),date=TextEditingController(),payer=TextEditingController(),reason=TextEditingController();
 String? account,receipt,expense,error;SalesEvidence? evidence;bool busy=false;
 String tr(String en,String ar)=>Localizations.localeOf(context).languageCode=='ar'?ar:en;
 @override void initState(){super.initState();if(widget.kind=='invoice'){final s=widget.snapshot.sale;reference.text=s?.reference??'';date.text=s?.date??DateTime.now().toIso8601String().substring(0,10);amount.text=s?.invoice.toString()??'';}}
 @override void dispose(){for(final c in [amount,reference,date,payer,reason]){c.dispose();}super.dispose();}
 void finish(){
   try{
     final e=evidence;if(e==null||!widget.repository.isCurrent)throw StateError('Evidence required');
     final Object result;
     switch(widget.kind){
       case 'invoice':result=InvoiceDraft(reference:reference.text,date:date.text,amountCents:amount.text.trim(),evidence:e);
       case 'receipt':
         if(account==null||!widget.accounts.any((a)=>a.reference==account)||!RegExp(r'(Z|[+-][0-9]{2}:[0-9]{2})$').hasMatch(date.text))throw StateError('Account and timestamp required');
         result=ReceiptDraft(amountCents:amount.text.trim(),receivedAt:DateTime.parse(date.text),accountRef:account!,externalRef:reference.text,payer:payer.text,evidence:e);
       case 'proceeds':
         if(receipt==null||expense==null||!widget.receipts.any((r)=>r['id']==receipt)||!widget.expenses.any((r)=>r['id']==expense))throw StateError('Selection required');
         result=ProceedsDraft(receiptId:receipt!,expenseId:expense!,amountCents:amount.text.trim(),reason:reason.text,evidence:e);
       default:throw StateError('Unknown form');
     }
     Navigator.pop(context,result);
   }catch(_){setState(()=>error=tr('Complete valid fields and clean evidence.','أكمل الحقول الصحيحة والمستند المفحوص.'));}
 }
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(tr('Sales submission','إرسال المبيعات'))),body:ListView(padding:const EdgeInsets.all(ShehnatSpace.space2),children:[
   ShehnatTextField(label:tr('Amount in USD cents','المبلغ بالسنت الأمريكي'),controller:amount,enabled:!busy,keyboardType:TextInputType.number),
   if(widget.kind!='proceeds')...[
     ShehnatTextField(label:tr('Reference','المرجع'),controller:reference,enabled:!busy),
     ShehnatTextField(label:widget.kind=='invoice'?'YYYY-MM-DD':tr('Received timestamp with UTC offset','وقت الاستلام مع فرق UTC'),controller:date,enabled:!busy),
   ],
   if(widget.kind=='receipt')...[
     ShehnatTextField(label:tr('Payer','الدافع'),controller:payer,enabled:!busy),
     DropdownButtonFormField<String>(initialValue:account,isExpanded:true,items:widget.accounts.map((a)=>DropdownMenuItem(value:a.reference,child:Text(a.label))).toList(),onChanged:busy?null:(v)=>setState(()=>account=v)),
   ],
   if(widget.kind=='proceeds')...[
     DropdownButtonFormField<String>(initialValue:receipt,isExpanded:true,items:widget.receipts.map((r)=>DropdownMenuItem(value:r['id'] as String,child:Text('${r['id']} · USD ${salesMoney(salesCents(r['available_cents'],signed:true))}'))).toList(),onChanged:busy?null:(v)=>setState(()=>receipt=v)),
     DropdownButtonFormField<String>(initialValue:expense,isExpanded:true,items:widget.expenses.map((r)=>DropdownMenuItem(value:r['id'] as String,child:Text(r['description'] as String))).toList(),onChanged:busy?null:(v)=>setState(()=>expense=v)),
     ShehnatTextField(label:tr('Reason','السبب'),controller:reason,enabled:!busy),
   ],
   if(evidence!=null)Text(evidence!.versionId),
   ShehnatButton(label:tr('Upload evidence','رفع المستند'),loading:busy,onPressed:busy?null:()async{
     setState(()=>busy=true);try{final e=await pickSalesEvidence(widget.repository,widget.snapshot.shipmentId,widget.kind=='invoice'?'sale_invoice':widget.kind=='receipt'?'sale_receipt':'proceeds_evidence');if(mounted&&e!=null)setState(()=>evidence=e);}
     catch(_){if(mounted)setState(()=>error=tr('Upload or scan unavailable.','الرفع أو الفحص غير متاح.'));}
     finally{if(mounted)setState(()=>busy=false);}
   }),
   if(error!=null)ShehnatCallout(message:error!),
   ShehnatButton(label:tr('Review','مراجعة'),onPressed:busy?null:finish),
 ]));
}
