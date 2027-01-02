import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import '../../../core/ui/broker_ledger.dart';
import '../domain/listings.dart';
import '../data/listings_repository.dart';
import 'bloc/editor/editor_bloc.dart';
import 'bloc/editor/editor_event.dart';
import 'bloc/editor/editor_state.dart';
import 'owned_listings_page.dart';

/// The planner must preserve the complete existing plan and original version.
/// Returning true means the atomic save was independently confirmed.
typedef OpenPlanEditor=Future<bool> Function(ListingDetail detail,ListingJson basics);

class ListingDetailPage extends StatelessWidget{
  const ListingDetailPage({super.key,required this.repository,required this.id,this.openPlanEditor,this.onReview,this.onPlan,this.onSavedRevision,this.onFunding,this.onCompletion});
  final Future<void> Function()? onReview,onSavedRevision;
  final VoidCallback? onPlan,onFunding,onCompletion;
  final ListingsRepository repository;final String id;final OpenPlanEditor? openPlanEditor;
  @override Widget build(BuildContext context)=>BlocProvider(
    key:ValueKey((repository,id)),create:(_)=>ListingEditorBloc(repository,id)..add(const ListingEditorLoad()),
    child:_DetailBody(repository:repository,openPlanEditor:openPlanEditor,onReview:onReview,onPlan:onPlan,onSavedRevision:onSavedRevision,onFunding:onFunding,onCompletion:onCompletion));
}
class _DetailBody extends StatefulWidget{
  const _DetailBody({required this.repository,this.openPlanEditor,this.onReview,this.onPlan,this.onSavedRevision,this.onFunding,this.onCompletion});
  final Future<void> Function()? onReview,onSavedRevision;
  final VoidCallback? onPlan,onFunding,onCompletion;
  final ListingsRepository repository;final OpenPlanEditor? openPlanEditor;
  @override State<_DetailBody> createState()=>_DetailBodyState();
}
class _DetailBodyState extends State<_DetailBody>{
  final name=TextEditingController(),buyer=TextEditingController();
  String? category,origin,destination,buyerCountry,error;
  bool dirty=false,busy=false,allowPop=false,conflict=false;
  int? loadedVersion;
  String tr(String en,String ar)=>Localizations.localeOf(context).languageCode=='ar'?ar:en;
  @override void dispose(){name.dispose();buyer.dispose();super.dispose();}
  void seed(ListingDetail detail){
    if(loadedVersion==detail.listing.version)return;
    loadedVersion=detail.listing.version;
    final p=detail.plan;
    name.text=p?['name'] as String? ?? '';
    category=p?['category_id'] as String?;
    origin=p?['origin_country_id'] as String?;
    destination=p?['destination_country_id'] as String?;
    final party=detail.parties.where((v)=>v['role_code']=='buyer').firstOrNull;
    buyer.text=party?['counterparty_name'] as String? ?? '';
    buyerCountry=party?['country_id'] as String?;
    dirty=false;
  }
  Future<bool> discard()async{
    if(!dirty)return true;
    return await showDialog<bool>(context:context,builder:(c)=>AlertDialog(
      title:Text(tr('Discard unsaved changes?','تجاهل التغييرات غير المحفوظة؟')),
      actions:[ShehnatButton(label:tr('Keep editing','متابعة التحرير'),variant:ShehnatButtonVariant.secondary,onPressed:()=>Navigator.pop(c,false)),
        ShehnatButton(label:tr('Discard','تجاهل'),onPressed:()=>Navigator.pop(c,true))]))??false;
  }
  Future<void> reload()async{
    if(busy||!await discard()||!mounted)return;
    setState((){loadedVersion=null;dirty=false;conflict=false;error=null;});
    context.read<ListingEditorBloc>().add(const ListingEditorLoad());
  }
  Widget select(String label,String? value,List<ListingOption> options,ValueChanged<String?> update,bool enabled)=>
    DropdownButtonFormField<String>(initialValue:options.any((v)=>v.id==value)?value:null,isExpanded:true,
      decoration:InputDecoration(labelText:label),items:options.map((v)=>DropdownMenuItem(value:v.id,child:Text(v.name))).toList(),
      onChanged:enabled?(v)=>setState((){update(v);dirty=true;}):null);
  Future<void> next(ListingEditorSnapshot snapshot)async{
    if(busy||conflict||widget.openPlanEditor==null)return;
    setState((){busy=true;error=null;});
    try{
      final basics=ListingBasics(name:name.text,categoryId:category??'',originCountryId:origin??'',
        destinationCountryId:destination??'',buyerName:buyer.text,buyerCountryId:buyerCountry??'');
      final values=basics.toPlanFields(await widget.repository.countries(),await widget.repository.categories());
      final current=await widget.repository.detail(snapshot.detail.listing.id);
      if(!current.listing.canEdit||current.listing.version!=snapshot.detail.listing.version)throw const ListingConflict();
      if(!await widget.repository.canWrite()||!mounted||!widget.repository.isCurrent)return;
      final saved=await widget.openPlanEditor!(current,values);
      if(!mounted||!widget.repository.isCurrent)return;
      if(saved){setState((){dirty=false;loadedVersion=null;});context.read<ListingEditorBloc>().add(const ListingEditorLoad());}
    }on ListingConflict{if(mounted)setState((){conflict=true;error=tr('Draft changed on server. Reload before editing.','تغيرت المسودة على الخادم. أعد التحميل.');});}
    catch(_){if(mounted)setState(()=>error=tr('Unable to continue. Check fields and refresh if a save was attempted.','تعذر المتابعة. تحقق من الحقول وحدّث الحالة.'));}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> visit(Future<void> Function() action)async{
    if(busy||!await discard()||!mounted||!widget.repository.isCurrent)return;
    setState((){busy=true;dirty=false;});
    try{await action();}
    finally{
      if(mounted&&widget.repository.isCurrent){
        setState((){busy=false;loadedVersion=null;conflict=false;});
        context.read<ListingEditorBloc>().add(const ListingEditorLoad());
      }
    }
  }
  @override Widget build(BuildContext context)=>PopScope(
    canPop:allowPop||(!dirty&&!busy),
    onPopInvokedWithResult:(didPop,result)async{
      if(didPop||busy||!await discard()||!mounted)return;
      setState(()=>allowPop=true);
      WidgetsBinding.instance.addPostFrameCallback((_){if(mounted)Navigator.of(context).pop();});
    },
    child:Scaffold(appBar:AppBar(title:Text(tr('Listing details','تفاصيل الصفقة')),actions:[if(widget.onReview!=null) TextButton(onPressed:busy?null:()=>visit(widget.onReview!),child:Text(tr('Review','المراجعة')))]),
      body:BlocBuilder<ListingEditorBloc,ListingEditorState>(builder:(c,state){
        if(state is ListingEditorLoading)return const Center(child:CircularProgressIndicator());
        if(state is! ListingEditorReady){return Center(child:ShehnatEmptyState(title:tr('Listing unavailable','الصفقة غير متاحة'),
          action:ShehnatButton(label:tr('Refresh','تحديث'),onPressed:reload)));}
        final s=state.snapshot,d=s.detail,p=d.plan;
        seed(d);
        final edit=d.listing.canEdit&&s.canWrite&&!busy&&!conflict;
        return ListView(padding:const EdgeInsets.all(ShehnatSpace.space2),children:[
          ShehnatDocHeader(title:d.listing.title,subtitle:d.listing.reference),
          ListingStatusLabel(status:d.listing.status),
          if(const {'approved','live','completed','cancelled'}.contains(d.listing.status)&&widget.onCompletion!=null)ShehnatButton(label:tr('Financial summary','الملخص المالي'),onPressed:busy?null:widget.onCompletion),
          if(const {'approved','live','completed','cancelled','withdrawn'}.contains(d.listing.status)&&widget.onFunding!=null)ShehnatButton(label:tr('Funding status','حالة التمويل'),onPressed:busy?null:widget.onFunding),
          if(d.listing.canEdit&&p!=null&&widget.onPlan!=null)ShehnatButton(label:tr('View shipment plan','عرض خطة الشحن'),onPressed:busy?null:widget.onPlan),
          if(d.listing.canEdit&&p!=null&&widget.onSavedRevision!=null)ShehnatButton(label:tr('Review saved revision','مراجعة النسخة المحفوظة'),onPressed:busy?null:()=>visit(widget.onSavedRevision!)),
          if(error!=null)ShehnatCallout(message:error!),
          if(d.listing.canEdit)...[
            ShehnatPanel(title:tr('Listing basics','أساسيات الصفقة'),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
              ShehnatTextField(label:tr('Product / listing name','اسم المنتج / الصفقة'),controller:name,enabled:edit,onChanged:(_)=>setState(()=>dirty=true)),
              select(tr('Category','الفئة'),category,s.categories,(v)=>category=v,edit),
              select(tr('Sourcing country','بلد المنشأ'),origin,s.countries,(v)=>origin=v,edit),
              select(tr('Destination country','بلد الوجهة'),destination,s.countries,(v)=>destination=v,edit),
              ShehnatTextField(label:tr('Buyer name','اسم المشتري'),controller:buyer,enabled:edit,onChanged:(_)=>setState(()=>dirty=true)),
              select(tr('Buyer country','بلد المشتري'),buyerCountry,s.countries,(v)=>buyerCountry=v,edit),
              ShehnatCallout(message:tr('Country and category availability is checked again before planning. Final restrictions and approval are server controlled.','يتم التحقق مجدداً من البلدان والفئات قبل التخطيط. القيود والموافقة النهائية من الخادم.')),
              ShehnatButton(label:tr('Continue to shipment plan','متابعة خطة الشحن'),loading:busy,
                onPressed:edit&&widget.openPlanEditor!=null?()=>next(s):null),
              if(widget.openPlanEditor==null)ShehnatCallout(message:tr('Full plan editor integration required. Basics are not saved separately.','يلزم ربط محرر الخطة الكاملة. لا تحفظ البيانات الأساسية منفردة.')),
              ShehnatCallout(message:tr('Draft deletion and supplier entry are unavailable until authorized backend contracts exist.','حذف المسودة وإدخال المورد غير متاحين حتى اعتماد واجهات الخادم.')),
            ])),
          ]else if(p!=null)ShehnatPanel(title:tr('Saved plan','الخطة المحفوظة'),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text(p['name'] as String),
            for(final e in {'Funding target':p['funding_target_cents'],'Expected sales':p['expected_sale_cents']}.entries)
              if(e.value!=null)ShehnatMoneyRow(label:e.key,amount:formatListingCents(e.value),currency:'USD',asOf:'Saved revision',source:'Server'),
            for(final party in d.parties.where((v)=>v['counterparty_name']!=null))Text('${party['role_code']}: ${party['counterparty_name']}'),
          ])),
          ShehnatPanel(title:tr('Shipments','الشحنات'),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
            for(final entry in d.shipments.asMap().entries)...[
              BrokerContainerDoorCard(
                eyebrow:'${d.listing.reference} · #${entry.key+1}',
                title:entry.value['name'] as String,
                doorIndex:entry.key,
                body:BrokerStatusPill(status:d.listing.status),
              ),
              if(entry.key<d.shipments.length-1)const SizedBox(height:12),
            ],
            if(d.shipments.isEmpty)Text(tr('No saved shipments','لا توجد شحنات محفوظة')),
          ])),
          ShehnatButton(label:tr('Refresh','تحديث'),variant:ShehnatButtonVariant.secondary,onPressed:busy?null:reload),
        ]);
      })));
}
