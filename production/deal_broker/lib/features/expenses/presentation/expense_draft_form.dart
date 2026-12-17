import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import '../domain/expenses.dart';
/// Callers must supply active authorized categories and clean owned evidence.
/// No UUID entry, fake scanner, or staff endpoint fallback.
class ExpenseDraftForm extends StatefulWidget{
 const ExpenseDraftForm({super.key,required this.plan,required this.categories,required this.pickEvidence});
 final ExpensePlan plan;final List<ExpenseCategory> categories;final Future<ExpenseEvidence?> Function() pickEvidence;
 @override State<ExpenseDraftForm> createState()=>_ExpenseDraftFormState();
}
class _ExpenseDraftFormState extends State<ExpenseDraftForm>{
 String kind='goods';String? category,step;ExpenseEvidence? evidence;bool picking=false;String? error;
 final description=TextEditingController(),amount=TextEditingController();
 String tr(String en,String ar)=>Localizations.localeOf(context).languageCode=='ar'?ar:en;
 @override void dispose(){description.dispose();amount.dispose();super.dispose();}
 void finish(){
   try{
     if(category==null||evidence==null||!widget.categories.any((c)=>c.id==category))throw StateError('Missing authorized input');
     if(kind=='step'&&!widget.plan.steps.containsKey(step))throw StateError('Invalid step');
     final draft=ExpenseDraft(kind:kind,categoryId:category!,description:description.text,amountCents:amount.text.trim(),evidence:evidence!,stepId:kind=='step'?step:null);
     Navigator.pop(context,draft);
   }catch(_){setState(()=>error=tr('Complete valid expense fields.','أكمل حقول المصروف الصحيحة.'));}
 }
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(tr('Expense proposal','اقتراح مصروف'))),body:ListView(padding:const EdgeInsets.all(ShehnatSpace.space2),children:[
   DropdownButtonFormField<String>(initialValue:kind,decoration:InputDecoration(labelText:tr('Expense kind','نوع المصروف')),items:[
     DropdownMenuItem(value:'goods',child:Text(tr('Goods','بضاعة'))),DropdownMenuItem(value:'step',child:Text(tr('Step','خطوة'))),DropdownMenuItem(value:'unplanned',child:Text(tr('Unplanned','غير مخطط')))],
     onChanged:picking?null:(v)=>setState((){kind=v!;step=null;})),
   if(kind=='step')DropdownButtonFormField<String>(initialValue:step,isExpanded:true,items:widget.plan.names.entries.map((e)=>DropdownMenuItem(value:e.key,child:Text(e.value))).toList(),onChanged:picking?null:(v)=>setState(()=>step=v)),
   DropdownButtonFormField<String>(initialValue:category,isExpanded:true,decoration:InputDecoration(labelText:tr('Category','الفئة')),items:widget.categories.map((c)=>DropdownMenuItem(value:c.id,child:Text(c.name))).toList(),onChanged:picking?null:(v)=>setState(()=>category=v)),
   ShehnatTextField(label:tr('Description','الوصف'),controller:description,enabled:!picking),
   ShehnatTextField(label:tr('Amount in USD cents','المبلغ بالسنت الأمريكي'),controller:amount,enabled:!picking,keyboardType:TextInputType.number),
   if(evidence!=null)Text(evidence!.versionId),
   ShehnatButton(label:tr('Select clean evidence','اختيار مستند مفحوص'),loading:picking,onPressed:picking?null:()async{
     setState(()=>picking=true);try{final e=await widget.pickEvidence();if(mounted&&e!=null)setState(()=>evidence=e);}
     catch(_){if(mounted)setState(()=>error=tr('Evidence unavailable','المستند غير متاح'));}
     finally{if(mounted)setState(()=>picking=false);}
   }),
   if(error!=null)ShehnatCallout(message:error!),
   ShehnatButton(label:tr('Review proposal','مراجعة الاقتراح'),onPressed:picking||widget.categories.isEmpty?null:finish),
 ]));
}
