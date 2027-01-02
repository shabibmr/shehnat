import 'dart:convert';
import 'package:file_selector/file_selector.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import '../domain/listing_plan.dart';
import '../data/planning_repository.dart';
import 'bloc/planning_bloc.dart';
import 'bloc/planning_event.dart';
import 'bloc/planning_state.dart';

class ShipmentPlanEditor extends StatelessWidget{
 const ShipmentPlanEditor({super.key,required this.repository,required this.id,required this.basics,required this.expectedVersion,required this.onSaved,this.editable=true});
 final bool editable;
 final PlanningRepository repository;final String id;final PlanJson basics;final int expectedVersion;
 final ValueChanged<SavedPlan> onSaved;
 @override Widget build(BuildContext context)=>BlocProvider(key:ValueKey((repository,id,expectedVersion)),
   create:(_)=>PlanningBloc(repository,id)..add(const PlanningLoad()),
   child:_Editor(id:id,basics:basics,expectedVersion:expectedVersion,onSaved:onSaved,editable:editable));
}
class _Editor extends StatefulWidget{
 const _Editor({required this.id,required this.basics,required this.expectedVersion,required this.onSaved,required this.editable});
 final bool editable;
 final String id;final PlanJson basics;final int expectedVersion;final ValueChanged<SavedPlan> onSaved;
 @override State<_Editor> createState()=>_EditorState();
}
class _EditorState extends State<_Editor>{
 PlanJson? draft;bool dirty=false,allowPop=false,picking=false;String? error;
 // Suggestions only: if the list cannot load, the unit is still typed.
 late final Future<List<String>> units=context.read<PlanningBloc>().repo.units().catchError((Object _)=><String>[]);
 int formGeneration=0;
 String tr(String en,String ar)=>Localizations.localeOf(context).languageCode=='ar'?ar:en;
 void change(VoidCallback f)=>setState((){f();dirty=true;error=null;});
 List<PlanJson> rows(PlanJson m,String k)=>(m[k] as List).cast<PlanJson>();
 PlanJson item()=>{'description':'','quantity':'','unit':''};
 PlanJson step()=>{'name':'','ownerKind':'manager','durationDays':'','costCents':'','stageNo':null,'verificationRequired':false,'requiredDocuments':''};
 PlanJson shipment()=>{'name':'','startDays':'','goodsCostCents':'','saleCents':'','containerDescription':'','items':<PlanJson>[item()],'steps':<PlanJson>[]};
 Widget field(PlanJson row,String k,String label,bool enabled)=>Padding(padding:const EdgeInsets.only(bottom:ShehnatSpace.space1),
   child:_PlanField(key:ValueKey((row,k,formGeneration)),initial:row[k]?.toString()??'',label:label,enabled:enabled,onChanged:(v)=>change(()=>row[k]=v)));
 Widget button(String label,VoidCallback? action)=>ShehnatButton(label:label,variant:ShehnatButtonVariant.secondary,onPressed:action);
 Future<bool> discard()async{
   if(!dirty)return true;
   return await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title:Text(tr('Discard unsaved plan?','تجاهل الخطة غير المحفوظة؟')),actions:[
     button(tr('Keep editing','متابعة التحرير'),()=>Navigator.pop(c,false)),
     ShehnatButton(label:tr('Discard','تجاهل'),onPressed:()=>Navigator.pop(c,true))]))??false;
 }
 Future<void> pickProduct(PlanningRepository repo,PlanJson row)async{
   final picked=await showDialog<ProductOption>(context:context,builder:(_)=>_ProductPicker(repository:repo));
   if(picked==null||!mounted)return;
   // New generation so the description and unit fields rebuild with the picked text.
   change((){row['productId']=picked.id;row['description']=picked.label;row['unit']=picked.unit;formGeneration++;});
 }
 Future<void> pickUnit(List<String> names,PlanJson row)async{
   final picked=await showDialog<String>(context:context,builder:(c)=>SimpleDialog(title:Text(tr('Unit list','قائمة الوحدات')),
     children:[for(final n in names)SimpleDialogOption(onPressed:()=>Navigator.pop(c,n),child:Text(n))]));
   if(picked==null||!mounted)return;
   change((){row['unit']=picked;formGeneration++;});
 }
 Future<void> upload()async{
   if(picking)return;final bloc=context.read<PlanningBloc>();
   if(!widget.editable||!bloc.repo.allowWrites||!bloc.repo.allowUpload||!bloc.repo.isCurrent)return;
   setState(()=>picking=true);
   try{
     final file=await openFile(acceptedTypeGroups:const [XTypeGroup(label:'PDF and images',extensions:['pdf','jpg','jpeg','png'],mimeTypes:['application/pdf','image/jpeg','image/png'],uniformTypeIdentifiers:['com.adobe.pdf','public.jpeg','public.png'])]);
     if(file==null||!mounted||bloc.isClosed)return;
     if(await file.length()>5*1024*1024)throw StateError('File too large');
     final bytes=await file.readAsBytes();
     if(mounted&&!bloc.isClosed)bloc.add(PlanningUpload(file.name,bytes));
   }catch(_){if(mounted)setState(()=>error=tr('File unavailable or too large.','الملف غير متاح أو كبير جداً.'));}
   finally{if(mounted)setState(()=>picking=false);}
 }
 @override Widget build(BuildContext context)=>BlocConsumer<PlanningBloc,PlanningState>(listener:(c,s){
   if(s.uploaded!=null&&draft!=null){change((){final ids=draft!['documentVersionIds'] as List;if(!ids.contains(s.uploaded))ids.add(s.uploaded);});}
   if(s.saved!=null){dirty=false;widget.onSaved(s.saved!);}
 },builder:(c,s){
   final bloc=c.read<PlanningBloc>();
   if(draft==null&&s.detail!=null){
     try{
       if(s.detail!['listing']['version']!=widget.expectedVersion)throw StateError('Stale handoff');
       if(widget.editable)requireEditablePlanShape(s.detail!);
       draft=hydratePlan(widget.id,s.detail!,widget.basics);
     }catch(_){error=tr('Saved revision cannot be safely edited. Return to listing.','لا يمكن تحرير النسخة بأمان. عد إلى الصفقة.');}
   }
   final d=draft;
   if(d==null){return Scaffold(body:Center(child:s.busy?const CircularProgressIndicator():ShehnatEmptyState(title:error??tr('Plan unavailable','الخطة غير متاحة'),
     action:button(tr('Refresh','تحديث'),()=>bloc.add(const PlanningLoad())))));}
   final enabled=widget.editable&&bloc.repo.allowWrites&&bloc.repo.isCurrent&&!s.busy&&!s.reloadRequired&&!picking;
   PlanTotals? totals;
   try{final p=parseEditor(d);p.toJson();totals=p.estimate();}catch(_){}
   final shipments=rows(d,'shipments'),ids=d['documentVersionIds'] as List;
   final hasPins=shipments.any((sh)=>rows(sh,'steps').any((st)=>st['preserveTemplatePin']==true));
   final published=decodePublishedStepPage(s.options?['templatePage']);
   final rules=(s.options?['rules'] as List? ?? []).whereType<Map>().where((r)=>r['status']=='approved'||r['status']=='draft').toList();
   final stages=(s.options?['stages'] as List? ?? []).whereType<Map>().toList();
   return PopScope(canPop:allowPop||(!dirty&&!s.busy&&!picking),onPopInvokedWithResult:(didPop,result)async{
     if(didPop||s.busy||picking||!await discard()||!mounted)return;
     setState(()=>allowPop=true);WidgetsBinding.instance.addPostFrameCallback((_){if(mounted)Navigator.pop(context);});
   },child:Scaffold(appBar:AppBar(title:Text(tr('Shipment plan','خطة الشحن'))),body:ListView(padding:const EdgeInsets.all(ShehnatSpace.space2),children:[
     ShehnatDocHeader(title:d['name'] as String,subtitle:tr('Unsaved planning workspace','مساحة تخطيط غير محفوظة')),
     if(!widget.editable||!bloc.repo.allowWrites)const ShehnatCallout(message:'Read-only saved plan; editing and uploads require engineering acceptance.'),
     if(hasPins)ShehnatCallout(message:tr('Pinned template Steps retain their recorded identity and fields. Removing or reordering pinned positions is unavailable.','تحتفظ الخطوات المرتبطة بالقالب بهويتها وحقولها المسجلة. لا يمكن إزالة المواضع المرتبطة أو إعادة ترتيبها.')),
     if(s.busy||picking)const LinearProgressIndicator(),
     if(error!=null||s.error!=null)ShehnatCallout(message:error??tr('Action failed; inspect server state before retry.','فشل الإجراء؛ تحقق من حالة الخادم قبل المحاولة.')),
     if(s.reloadRequired)ShehnatCallout(message:tr('Save outcome uncertain or version changed. Return to listing and reopen latest revision.','نتيجة الحفظ غير مؤكدة أو تغيرت النسخة. عد إلى الصفقة وافتح أحدث نسخة.')),
     ShehnatPanel(title:tr('Financial terms','الشروط المالية'),child:Column(children:[
       field(d,'managerCapitalPct',tr('Manager capital % (20–90)','رأس مال المدير %'),enabled),
       field(d,'investorProfitPct',tr('Investor profit share % (40–95)','حصة أرباح المستثمر %'),enabled),
       field(d,'minimumInvestmentCents',tr('Minimum investment (USD cents)','الحد الأدنى للاستثمار بالسنت'),enabled),
       DropdownButtonFormField<String>(initialValue:rules.any((r)=>r['id']==d['financialRuleVersionId'])?d['financialRuleVersionId'] as String:null,
         isExpanded:true,decoration:InputDecoration(labelText:tr('Financial rule revision','نسخة القاعدة المالية')),
         items:rules.map((r)=>DropdownMenuItem(value:r['id'] as String,child:Text('${r['code']} · ${r['revision']} · ${r['status']}'))).toList(),
         onChanged:enabled?(v)=>change(()=>d['financialRuleVersionId']=v):null),
     ])),
     ShehnatPanel(title:tr('Ports (optional)','الموانئ (اختياري)'),child:Column(children:[
       _PortField(key:ValueKey((bloc.repo,d['originCountryId'],'loading')),repository:bloc.repo,countryId:d['originCountryId'] as String,
         label:tr('Loading port','ميناء التحميل'),selected:d['loadingPortId'] as String?,savedName:d['loadingPortName'] as String?,
         enabled:enabled,onChanged:(v)=>change(()=>v==null?d.remove('loadingPortId'):d['loadingPortId']=v)),
       _PortField(key:ValueKey((bloc.repo,d['destinationCountryId'],'discharge')),repository:bloc.repo,countryId:d['destinationCountryId'] as String,
         label:tr('Discharge port','ميناء التفريغ'),selected:d['dischargePortId'] as String?,savedName:d['dischargePortName'] as String?,
         enabled:enabled,onChanged:(v)=>change(()=>v==null?d.remove('dischargePortId'):d['dischargePortId']=v)),
     ])),
     if(published!=null)ShehnatPanel(title:tr('Published Step options','خيارات الخطوات المنشورة'),child:Column(children:[
       Text(tr('Select a published Step below when adding to a shipment. Owner, cost and evidence still require review.','اختر خطوة منشورة أدناه عند إضافتها إلى الشحنة. يجب مراجعة المسؤول والتكلفة والمستندات.')),
       if(published.items.isEmpty)Text(tr('No compatible published Steps on this page.','لا توجد خطوات منشورة متوافقة في هذه الصفحة.')),
       Wrap(children:[
         button(tr('Previous','السابق'),enabled&&published.offset>0?()=>bloc.add(PlanningTemplatePage(published.offset-100)):null),
         button(tr('Next','التالي'),enabled&&published.hasMore?()=>bloc.add(PlanningTemplatePage(published.offset+100)):null),
       ]),
     ])),
     for(final entry in shipments.asMap().entries)...[
       const SizedBox(height:ShehnatSpace.space2),
       ShehnatPanel(key:ObjectKey(entry.value),title:'${tr('Shipment','الشحنة')} ${entry.key+1}',child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
         field(entry.value,'name',tr('Name','الاسم'),enabled),
         field(entry.value,'startDays',tr('Start offset (days)','بداية الشحن بالأيام'),enabled),
         field(entry.value,'goodsCostCents',tr('Goods cost (USD cents)','تكلفة البضاعة بالسنت'),enabled),
         field(entry.value,'saleCents',tr('Expected sales (USD cents)','المبيعات المتوقعة بالسنت'),enabled),
         field(entry.value,'containerDescription',tr('Container description (optional)','وصف الحاوية (اختياري)'),enabled),
         for(final it in rows(entry.value,'items'))ShehnatPanel(key:ObjectKey(it),title:tr('Product item','بند المنتج'),child:Column(children:[
           if(it['productId']!=null)Text(tr('Linked to the product list','مرتبط بقائمة المنتجات')),
           Wrap(children:[
             button(tr('Pick from product list','اختر من قائمة المنتجات'),enabled?()=>pickProduct(bloc.repo,it):null),
             if(it['productId']!=null)button(tr('Unlink product','إلغاء ربط المنتج'),enabled?()=>change(()=>it.remove('productId')):null),
           ]),
           field(it,'description',tr('Description','الوصف'),enabled),field(it,'quantity',tr('Quantity','الكمية'),enabled),field(it,'unit',tr('Unit','الوحدة'),enabled),
           FutureBuilder<List<String>>(future:units,builder:(c,u)=>(u.data?.isEmpty??true)?const SizedBox.shrink()
             :button(tr('Pick a unit','اختر وحدة'),enabled?()=>pickUnit(u.data!,it):null)),
           button(tr('Remove item','حذف البند'),enabled?()=>change(()=>rows(entry.value,'items').remove(it)):null),
         ])),
         button(tr('Add product','إضافة منتج'),enabled&&rows(entry.value,'items').length<100?()=>change(()=>rows(entry.value,'items').add(item())):null),
         for(var j=0;j<rows(entry.value,'steps').length;j++)stepPanel(rows(entry.value,'steps'),j,stages,enabled),
         button(tr('Add step','إضافة خطوة'),enabled&&rows(entry.value,'steps').length<100?()=>change(()=>rows(entry.value,'steps').add(step())):null),
         if(published!=null&&published.items.isNotEmpty)DropdownButton<String>(
           value:null,isExpanded:true,hint:Text(tr('Add published template Step','إضافة خطوة من قالب منشور')),
           items:published.items.map((t)=>DropdownMenuItem(value:t.id,child:Text('${t.templateCode} · v${t.templateRevision} · ${t.sequence}. ${t.name}',overflow:TextOverflow.ellipsis))).toList(),
           onChanged:enabled&&rows(entry.value,'steps').length<100?(id){if(id!=null)change(()=>rows(entry.value,'steps').add(published.items.singleWhere((t)=>t.id==id).toEditorStep()));}:null),
         button(tr('Copy shipment template','نسخ قالب الشحنة'),enabled&&!hasPins&&shipments.length<20?()=>change(()=>shipments.add(Map<String,dynamic>.from(jsonDecode(jsonEncode(entry.value)) as Map))):null),
         button(tr('Remove shipment','حذف الشحنة'),enabled&&!hasPins?()=>change(()=>shipments.remove(entry.value)):null),
       ])),
     ],
     button(tr('Add shipment','إضافة شحنة'),enabled&&shipments.length<20?()=>change(()=>shipments.add(shipment())):null),
     ShehnatPanel(title:tr('Listing evidence','مستندات الصفقة'),child:Column(children:[
       for(final id in ids)Row(children:[Expanded(child:Text(id.toString())),button(tr('Remove','إزالة'),enabled?()=>change(()=>ids.remove(id)):null)]),
       button(tr('Upload scanned evidence','رفع مستند للفحص'),enabled&&bloc.repo.allowUpload&&ids.length<20?upload:null),
       ShehnatCallout(message:tr('Generic listing evidence only. Typed purchase orders, sales orders and certificates require backend contracts.','المستندات العامة فقط. تتطلب أنواع المستندات واجهات خادم معتمدة.')),
     ])),
     ShehnatPanel(title:tr('Estimated totals','الإجماليات التقديرية'),child:Column(children:[
       if(totals==null)Text(tr('Complete valid plan fields to calculate totals.','أكمل بيانات الخطة الصحيحة لحساب الإجماليات.')),
       if(totals!=null)...[
         for(final e in {tr('Funding target','هدف التمويل'):totals.target,tr('Sales','المبيعات'):totals.sale,tr('Gross result','النتيجة الإجمالية'):totals.gross}.entries)
           ShehnatMoneyRow(label:e.key,amount:usdMinorUnits(e.value),currency:'USD',asOf:'Unsaved',source:'Local estimate'),
         Text('${tr('Cycle days','أيام الدورة')}: ${totals.cycle}'),
       ],
       ShehnatCallout(message:tr('Not a guaranteed return. Exposure, deposit and investor allocation require authoritative server rules.','ليست عائداً مضموناً. يتطلب التعرض والإيداع والتوزيع قواعد خادم معتمدة.')),
     ])),
     ShehnatButton(label:tr('Save complete plan','حفظ الخطة الكاملة'),loading:s.busy,onPressed:enabled&&totals!=null?()=>bloc.add(PlanningSave(parseEditor(d))):null),
   ])));
 });
 Widget stepPanel(List<PlanJson> steps,int j,List<Map> stages,bool enabled){
   final st=steps[j];
   final pinned=st['templateItemId']!=null;
   final canReorder=enabled&&!steps.any((s)=>s['preserveTemplatePin']==true);
   final canRemove=enabled&&st['preserveTemplatePin']!=true&&!steps.skip(j+1).any((s)=>s['preserveTemplatePin']==true);
   return ShehnatPanel(key:ObjectKey(st),title:'${tr('Step','الخطوة')} ${j+1}',child:Column(children:[
     if(pinned)Text('${tr('Pinned template item','بند القالب المرتبط')}: ${st['templateItemId']}'),
     field(st,'name',tr('Step name','اسم الخطوة'),enabled&&!pinned),
     DropdownButtonFormField<String>(initialValue:st['ownerKind'] as String,decoration:InputDecoration(labelText:tr('Owner','المسؤول')),
       items:const [DropdownMenuItem(value:'manager',child:Text('Manager')),DropdownMenuItem(value:'operations',child:Text('Operations'))],
       onChanged:enabled?(v)=>change(()=>st['ownerKind']=v):null),
     DropdownButtonFormField<int>(initialValue:st['stageNo'] as int?,decoration:InputDecoration(labelText:tr('Stage','المرحلة')),
       items:stages.map((v)=>DropdownMenuItem(value:v['stage_no'] as int,child:Text(v['name'] as String))).toList(),
       onChanged:enabled&&!pinned?(v)=>change(()=>st['stageNo']=v):null),
     field(st,'durationDays',tr('Duration days','المدة بالأيام'),enabled&&!pinned),field(st,'costCents',tr('Cost USD cents','التكلفة بالسنت'),enabled),
     field(st,'requiredDocuments',tr('Required document codes (comma separated)','رموز المستندات المطلوبة'),enabled),
     Material(type:MaterialType.transparency,child:CheckboxListTile(title:Text(tr('Verification required','التحقق مطلوب')),value:st['verificationRequired'] as bool,
       onChanged:enabled&&!pinned?(v)=>change(()=>st['verificationRequired']=v==true):null)),
     Wrap(children:[
       button(tr('Move up','تحريك لأعلى'),canReorder&&j>0?()=>change(()=>steps.insert(j-1,steps.removeAt(j))):null),
       button(tr('Move down','تحريك لأسفل'),canReorder&&j<steps.length-1?()=>change(()=>steps.insert(j+1,steps.removeAt(j))):null),
       button(tr('Remove step','حذف الخطوة'),canRemove?()=>change(()=>steps.removeAt(j)):null),
     ]),
   ]));
 }
}
class _PortField extends StatefulWidget{
 const _PortField({super.key,required this.repository,required this.countryId,required this.label,required this.selected,required this.savedName,required this.enabled,required this.onChanged});
 final PlanningRepository repository;
 final String countryId,label;final String? selected,savedName;final bool enabled;final ValueChanged<String?> onChanged;
 @override State<_PortField> createState()=>_PortFieldState();
}
class _PortFieldState extends State<_PortField>{
 late final Future<List<PortOption>> ports=widget.repository.ports(widget.countryId);
 String tr(String en,String ar)=>Localizations.localeOf(context).languageCode=='ar'?ar:en;
 @override Widget build(BuildContext context)=>FutureBuilder<List<PortOption>>(future:ports,builder:(c,s){
   final loaded=s.data??const <PortOption>[];
   // A saved port stays listed even if it was deactivated afterwards.
   final names={for(final p in loaded)p.id:p.label,
     if(widget.selected!=null&&!loaded.any((p)=>p.id==widget.selected))widget.selected!:widget.savedName??widget.selected!};
   return DropdownButtonFormField<String>(key:ValueKey((widget.selected,names.length)),initialValue:widget.selected??'',isExpanded:true,
     decoration:InputDecoration(labelText:widget.label,helperText:s.hasError?tr('Port list unavailable.','قائمة الموانئ غير متاحة.'):null),
     items:[DropdownMenuItem(value:'',child:Text(tr('Not set','غير محدد'))),
       for(final e in names.entries)DropdownMenuItem(value:e.key,child:Text(e.value,overflow:TextOverflow.ellipsis))],
     onChanged:widget.enabled?(v)=>widget.onChanged(v==null||v.isEmpty?null:v):null);
 });
}
class _ProductPicker extends StatefulWidget{
 const _ProductPicker({required this.repository});
 final PlanningRepository repository;
 @override State<_ProductPicker> createState()=>_ProductPickerState();
}
class _ProductPickerState extends State<_ProductPicker>{
 final search=TextEditingController();
 late Future<ProductPage> page=widget.repository.products('');
 String tr(String en,String ar)=>Localizations.localeOf(context).languageCode=='ar'?ar:en;
 void run()=>setState((){page=widget.repository.products(search.text);});
 @override void dispose(){search.dispose();super.dispose();}
 @override Widget build(BuildContext context)=>AlertDialog(title:Text(tr('Product list','قائمة المنتجات')),
   content:SizedBox(width:420,height:420,child:Column(children:[
     ShehnatTextField(label:tr('Search name, code or HS code','ابحث بالاسم أو الرمز أو رمز النظام المنسق'),controller:search,onChanged:(_)=>run()),
     Expanded(child:FutureBuilder<ProductPage>(future:page,builder:(c,s){
       if(s.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator());
       final result=s.data;
       if(result==null)return Center(child:Text(tr('Product list unavailable. Type the item instead.','قائمة المنتجات غير متاحة. اكتب البند بدلاً من ذلك.')));
       if(result.items.isEmpty)return Center(child:Text(tr('No matching product. Type the item instead.','لا يوجد منتج مطابق. اكتب البند بدلاً من ذلك.')));
       return ListView(children:[
         for(final p in result.items)Material(type:MaterialType.transparency,child:ListTile(title:Text(p.label),subtitle:Text(p.unit),onTap:()=>Navigator.pop(context,p))),
         if(result.hasMore)Text(tr('More products exist. Search to narrow the list.','توجد منتجات أخرى. ابحث لتضييق القائمة.')),
       ]);
     })),
   ])),
   actions:[ShehnatButton(label:tr('Cancel','إلغاء'),variant:ShehnatButtonVariant.secondary,onPressed:()=>Navigator.pop(context))]);
}
class _PlanField extends StatefulWidget{
 const _PlanField({super.key,required this.initial,required this.label,required this.enabled,required this.onChanged});
 final String initial,label;final bool enabled;final ValueChanged<String> onChanged;
 @override State<_PlanField> createState()=>_PlanFieldState();
}
class _PlanFieldState extends State<_PlanField>{
 late final controller=TextEditingController(text:widget.initial);
 @override void dispose(){controller.dispose();super.dispose();}
 @override Widget build(BuildContext context)=>ShehnatTextField(label:widget.label,controller:controller,enabled:widget.enabled,onChanged:widget.onChanged);
}
