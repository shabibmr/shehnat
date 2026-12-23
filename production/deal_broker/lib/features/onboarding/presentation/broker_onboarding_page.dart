import 'package:file_selector/file_selector.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import '../domain/registration.dart';
import '../data/onboarding_repository.dart';
import 'bloc/onboarding_bloc.dart';
import 'bloc/onboarding_event.dart';
import 'bloc/onboarding_state.dart';

/// Mount with the auth generation as key; isCurrent must verify that generation.
class BrokerOnboardingPage extends StatelessWidget{
  const BrokerOnboardingPage({super.key,required this.repository,required this.isCurrent,required this.onRefreshAccess});
  final OnboardingRepository repository;
  final bool Function() isCurrent;
  final VoidCallback onRefreshAccess;
  @override Widget build(BuildContext context)=>BlocProvider(
    key:ObjectKey(repository),create:(_)=>OnboardingBloc(repository,isCurrent:isCurrent)..add(const OnboardingLoad()),
    child:_OnboardingForm(onRefreshAccess:onRefreshAccess));
}
class _OnboardingForm extends StatefulWidget{
  const _OnboardingForm({required this.onRefreshAccess});
  final VoidCallback onRefreshAccess;
  @override State<_OnboardingForm> createState()=>_OnboardingFormState();
}
class _OnboardingFormState extends State<_OnboardingForm>{
  final fields={for(final k in ['firstName','lastName','dateOfBirth','mobile','line1','line2','city','region','postalCode',
    'occupation','sourceOfFunds','idNumber','idExpiryDate','tradingName','registrationNumber','activities','years','shipments'])k:TextEditingController()};
  String? nationality,residence,idType,registrationCountry;
  bool company=false,acknowledged=false,prefilled=false,picking=false;
  IdExpiryProblem? expiryProblem;
  final viewed=<String>{};
  String tr(String en,String ar)=>Localizations.localeOf(context).languageCode=='ar'?ar:en;
  @override void dispose(){for(final c in fields.values){c.dispose();}super.dispose();}
  void prefill(OnboardingSnapshot s){
    if(prefilled)return;prefilled=true;
    final addr=s.identity['address'],mobile=s.identity['mobile'];
    for(final e in fields.entries){
      final value=e.key=='mobile'&&mobile is Map?mobile['value']:
        addr is Map&&addr.containsKey(e.key)?addr[e.key]:s.identity[e.key];
      if(value is String)e.value.text=value;
    }
    nationality=s.identity['nationalityId'] as String?;
    residence=s.identity['residenceId'] as String?;
  }
  Future<void> pick(String type)async{
    if(picking)return;
    final bloc=context.read<OnboardingBloc>();
    setState(()=>picking=true);
    try{
      final file=await openFile(acceptedTypeGroups:const [XTypeGroup(label:'PDF and images',
        extensions:['pdf','jpg','jpeg','png'],mimeTypes:['application/pdf','image/jpeg','image/png'],
        uniformTypeIdentifiers:['com.adobe.pdf','public.jpeg','public.png'])]);
      if(file==null||!mounted||bloc.isClosed)return;
      final length=await file.length();
      if(length<=0||length>5*1024*1024)throw ArgumentError('File size');
      final bytes=await file.readAsBytes();
      if(mounted&&!bloc.isClosed)bloc.add(OnboardingUpload(type,file.name,bytes));
    }catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(tr('Select a PDF or image up to 5 MiB.','اختر ملف PDF أو صورة حتى 5 ميغابايت.'))));}
    finally{if(mounted)setState(()=>picking=false);}
  }
  String get expiredMessage=>tr('This ID has expired. Use an ID that is still valid.','انتهت صلاحية هذه الهوية. استخدم هوية سارية.');
  String expiryMessage(IdExpiryProblem problem)=>switch(problem){
    IdExpiryProblem.missing=>tr('Enter the ID expiry date.','أدخل تاريخ انتهاء الهوية.'),
    IdExpiryProblem.malformed=>tr('Enter the ID expiry date as YYYY-MM-DD.','أدخل تاريخ انتهاء الهوية بالصيغة YYYY-MM-DD.'),
    IdExpiryProblem.expired=>expiredMessage,
  };
  void submitIdentity(OnboardingBloc bloc){
    final problem=idExpiryProblem(fields['idExpiryDate']!.text,DateTime.now());
    setState(()=>expiryProblem=problem);
    if(problem!=null)return;
    bloc.add(OnboardingSubmitIdentity(IdentityDraft({for(final e in fields.entries)e.key:e.value.text},nationality!,residence!,idType!)));
  }
  Widget field(String key,String en,String ar,bool enabled)=>Padding(padding:const EdgeInsets.only(bottom:ShehnatSpace.space1),
    child:ShehnatTextField(label:tr(en,ar),controller:fields[key],enabled:enabled));
  Widget country(String en,String ar,String? value,List<Json> countries,ValueChanged<String?> change,bool enabled)=>
    DropdownButtonFormField<String>(initialValue:countries.any((c)=>c['id']==value)?value:null,isExpanded:true,
      decoration:InputDecoration(labelText:tr(en,ar)),items:countries.map((c)=>DropdownMenuItem(value:c['id'] as String,child:Text(c['name'] as String))).toList(),
      onChanged:enabled?change:null);
  Widget evidence(String type,String en,String ar,OnboardingState s,bool enabled)=>ShehnatPanel(title:tr(en,ar),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    if(s.evidence[type]!=null)Text(tr('Clean evidence selected','تم اختيار مستند مفحوص')),
    for(final item in s.snapshot!.recovered.where((e)=>e['documentType']==type&&e['scanStatus']=='clean'))
      ShehnatButton(label:tr('Reuse saved evidence','إعادة استخدام المستند'),variant:ShehnatButtonVariant.secondary,
        onPressed:enabled?()=>context.read<OnboardingBloc>().add(OnboardingRecover(item['documentVersionId'] as String)):null),
    ShehnatButton(label:tr('Select or replace file','اختيار أو استبدال الملف'),onPressed:enabled?()=>pick(type):null),
  ]));
  @override Widget build(BuildContext context)=>BlocBuilder<OnboardingBloc,OnboardingState>(builder:(c,s){
    final bloc=c.read<OnboardingBloc>(),snap=s.snapshot;
    if(snap==null){
      return Scaffold(body:Center(child:s.busy?const CircularProgressIndicator():ShehnatEmptyState(
        title:tr('Onboarding unavailable','التسجيل غير متاح'),action:ShehnatButton(label:tr('Refresh','تحديث'),onPressed:()=>bloc.add(const OnboardingLoad())))));
    }
    prefill(snap);
    final identity=snap.application('identity_kyc'),manager=snap.application('manager_registration');
    final enabled=!s.busy&&!s.requiresRefresh&&!picking;
    final kycEdit=enabled&&identity?.editable==true;
    final traderEdit=enabled&&manager?.editable==true;
    final role=snap.profile['role'],profile=snap.profile['profile'];
    final docs=(snap.legal['items'] as List).whereType<Map>().toList();
    return Scaffold(body:SafeArea(child:ListView(padding:const EdgeInsets.all(ShehnatSpace.space2),children:[
      ShehnatDocHeader(title:tr('Deal Broker onboarding','تسجيل وسيط الصفقات')),
      ShehnatStepper(steps:[
        ShehnatMilestone(title:tr('Identity','الهوية'),state:snap.identityApproved?ShehnatStepState.done:ShehnatStepState.current),
        ShehnatMilestone(title:tr('Trading profile','الملف التجاري'),state:role=='active'?ShehnatStepState.done:snap.identityApproved?ShehnatStepState.current:ShehnatStepState.upcoming),
        ShehnatMilestone(title:tr('Approval','الموافقة'),state:role=='active'?ShehnatStepState.done:ShehnatStepState.upcoming),
      ]),
      if(s.busy||picking)const LinearProgressIndicator(),
      if(s.requiresRefresh)ShehnatCallout(message:tr('Action not confirmed. Refresh before retrying.','تعذر تأكيد الإجراء. حدّث الحالة قبل المحاولة.')),
      for(final a in [identity,manager].whereType<RegistrationApplication>())
        ShehnatPanel(title:a.type.replaceAll('_',' '),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text(a.status),if(a.reason!=null)Text(a.reason!),
          if(a.type=='identity_kyc'&&snap.identityReview!=null)...[
            if(snap.identityReview!.revision!=null)
              Text(tr('Revision: ${snap.identityReview!.revision}','النسخة: ${snap.identityReview!.revision}')),
            if(snap.identityReview!.approvalStatus!=null)
              Text(tr('Review status: ${snap.identityReview!.approvalStatus}','حالة المراجعة: ${snap.identityReview!.approvalStatus}')),
            if(snap.identityReview!.submittedAt!=null)
              Text(tr('Submitted: ${snap.identityReview!.submittedAt!.toUtc().toIso8601String()}','تاريخ الإرسال: ${snap.identityReview!.submittedAt!.toUtc().toIso8601String()}')),
          ],
          if(a.finalRejection)Text(tr('Only the owner can reopen a rejected application.','يمكن للمالك فقط إعادة فتح الطلب المرفوض.')),
        ])),
      if(snap.identityExpired)ShehnatCallout(message:tr('KYC expired. Renewal requires an authorized workflow.','انتهت صلاحية التحقق. يلزم إجراء تجديد معتمد.')),
      if(!snap.identityApproved&&!snap.identityExpired)...[
        if(identity==null)ShehnatButton(label:tr('Start identity verification','بدء التحقق من الهوية'),onPressed:enabled?()=>bloc.add(const OnboardingCreate('identity_kyc')):null),
        if(identity?.editable==true)...[
          field('firstName','First name','الاسم الأول',kycEdit),field('lastName','Last name','اسم العائلة',kycEdit),
          field('dateOfBirth','Birth date (YYYY-MM-DD)','تاريخ الميلاد',kycEdit),field('mobile','Mobile (+country code)','الهاتف مع رمز الدولة',kycEdit),
          country('Nationality','الجنسية',nationality,snap.countries,(v)=>setState(()=>nationality=v),kycEdit),
          country('Residence','بلد الإقامة',residence,snap.countries,(v)=>setState(()=>residence=v),kycEdit),
          field('line1','Address line 1','العنوان',kycEdit),field('line2','Address line 2 (optional)','عنوان إضافي (اختياري)',kycEdit),
          field('city','City','المدينة',kycEdit),field('region','Region (optional)','المنطقة (اختياري)',kycEdit),
          field('postalCode','Postal code (optional)','الرمز البريدي (اختياري)',kycEdit),
          field('occupation','Occupation','المهنة',kycEdit),field('sourceOfFunds','Source of funds','مصدر الأموال',kycEdit),
          DropdownButtonFormField<String>(initialValue:idType,decoration:InputDecoration(labelText:tr('ID type','نوع الهوية')),
            items:['passport','national_id','drivers_licence','residence_permit'].map((v)=>DropdownMenuItem(value:v,child:Text(v.replaceAll('_',' ')))).toList(),
            onChanged:kycEdit?(v)=>setState(()=>idType=v):null),
          field('idNumber','ID number','رقم الهوية',kycEdit),
          field('idExpiryDate','ID expiry date (YYYY-MM-DD)','تاريخ انتهاء الهوية (YYYY-MM-DD)',kycEdit),
          evidence('photo_id','Photo ID','وثيقة الهوية',s,kycEdit),
          evidence('proof_of_address','Proof of address','إثبات العنوان',s,kycEdit),
          for(final doc in docs)...[
            ShehnatPanel(title:doc['title'] as String,child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
              Text('Revision ${doc['revision']} · ${doc['locale']}'),
              ShehnatButton(label:tr('Read document','قراءة الوثيقة'),variant:ShehnatButtonVariant.secondary,onPressed:kycEdit?()async{
                final id=doc['id'] as String;
                await showDialog<void>(context:context,builder:(c)=>AlertDialog(title:Text(doc['title'] as String),
                  content:SingleChildScrollView(child:SelectableText(doc['body'] as String)),
                  actions:[ShehnatButton(label:tr('Close','إغلاق'),onPressed:()=>Navigator.pop(c))]));
                if(mounted)setState(()=>viewed.add(id));
              }:null),
              CheckboxListTile(title:Text(tr('Accept this revision','أوافق على هذه النسخة')),value:s.accepted.contains(doc['id']),
                onChanged:kycEdit&&viewed.contains(doc['id'])?(v)=>bloc.add(OnboardingConsent(doc['id'] as String,v==true)):null),
            ])),
          ],
          if(snap.legal['ready']!=true)ShehnatCallout(message:tr('Legal documents unavailable.','الوثائق القانونية غير متاحة.')),
          if(expiryProblem case final problem?)ShehnatCallout(message:expiryMessage(problem)),
          if(expiryProblem==null&&s.error=='id_expired')ShehnatCallout(message:expiredMessage),
          if(expiryProblem==null&&s.error=='invalid_id_expiry_date')ShehnatCallout(message:tr('The ID expiry date was not accepted. Check the date and try again.','لم يُقبل تاريخ انتهاء الهوية. تحقق من التاريخ وحاول مرة أخرى.')),
          ShehnatButton(label:tr('Submit identity verification','إرسال التحقق من الهوية'),
            onPressed:kycEdit&&nationality!=null&&residence!=null&&idType!=null&&s.evidence.containsKey('photo_id')&&
              s.evidence.containsKey('proof_of_address')&&snap.legal['ready']==true&&s.accepted.length==2?
              ()=>submitIdentity(bloc):null),
        ],
      ],
      if(snap.identityApproved&&role!='active'&&!const {'suspended','revoked'}.contains(role))...[
        ShehnatPanel(title:tr('Trader type','نوع التاجر'),child:DropdownButtonFormField<bool>(
          initialValue:company,isExpanded:true,
          items:[
            DropdownMenuItem(value:false,child:Text(tr('Individual trader','تاجر فردي'))),
            DropdownMenuItem(value:true,child:Text(tr('Trading company','شركة تجارية'))),
          ],
          onChanged:enabled?(value){if(value!=null){setState(()=>company=value);}}:null,
        )),
        if(company)ShehnatCallout(message:tr('Company registration is blocked until the legal entity and signatory contract is approved.','تسجيل الشركات متوقف حتى اعتماد متطلبات الكيان القانوني والمفوض.')),
        if(!company)...[
          if(manager==null)ShehnatButton(label:tr('Start trading registration','بدء التسجيل التجاري'),onPressed:enabled?()=>bloc.add(const OnboardingCreate('manager_registration')):null),
          if(manager?.editable==true)...[
            field('tradingName','Trading name','الاسم التجاري',traderEdit),
            country('Registration country','بلد التسجيل',registrationCountry,snap.countries,(v)=>setState(()=>registrationCountry=v),traderEdit),
            field('registrationNumber','Registration number (optional)','رقم التسجيل (اختياري)',traderEdit),
            field('activities','Trading activities','الأنشطة التجارية',traderEdit),
            field('years','Years of experience','سنوات الخبرة',traderEdit),field('shipments','Previous shipments','الشحنات السابقة',traderEdit),
            evidence('trading_profile','Trading evidence','المستندات التجارية',s,traderEdit),
            CheckboxListTile(title:Text(tr('I confirm these trading details are accurate','أؤكد صحة البيانات التجارية')),value:acknowledged,
              onChanged:traderEdit?(v)=>setState(()=>acknowledged=v==true):null),
            ShehnatCallout(message:tr('Final submission is blocked until approved Deal Broker deed acceptance is available.','الإرسال النهائي متوقف حتى إتاحة الموافقة على عقد وسيط الصفقات المعتمد.')),
            ShehnatButton(label:tr('Submit trading registration','إرسال التسجيل التجاري'),onPressed:null),
          ],
        ],
      ],
      if(profile is Map)ShehnatPanel(title:tr('Broker profile','الملف التجاري'),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(profile['trading_name'] as String),Text(tr('Role: $role','الدور: $role')),
        if(profile['registration_number'] is String)
          Text(tr('Registration number: ${profile['registration_number']}','رقم التسجيل: ${profile['registration_number']}')),
        if(profile['trading_activities'] is String)
          Text(tr('Activities: ${profile['trading_activities']}','الأنشطة: ${profile['trading_activities']}')),
        if(profile['years_of_experience'] is int)
          Text(tr('Years of experience: ${profile['years_of_experience']}','سنوات الخبرة: ${profile['years_of_experience']}')),
        if(profile['previous_shipment_count'] is int)
          Text(tr('Previous shipments: ${profile['previous_shipment_count']}','الشحنات السابقة: ${profile['previous_shipment_count']}')),
        if(profile['version'] is int)
          Text(tr('Profile version: ${profile['version']}','نسخة الملف: ${profile['version']}')),
        if(approvedExposureUsd(profile['exposure_limit']) case final String amount)
          Text(tr('Approved exposure limit: $amount','حد التعرض المعتمد: $amount'))
        else
          Text(tr('Approved exposure limit unavailable','حد التعرض المعتمد غير متاح')),
        Text(tr('Used and available exposure require a server read model.','التعرض المستخدم والمتاح يتطلب بيانات الخادم.')),
      ])),
      ShehnatButton(label:tr('Refresh status','تحديث الحالة'),variant:ShehnatButtonVariant.secondary,onPressed:enabled||s.requiresRefresh&&!s.busy?()=>bloc.add(const OnboardingLoad()):null),
      ShehnatButton(label:tr('Check workspace access','التحقق من الوصول'),variant:ShehnatButtonVariant.secondary,onPressed:enabled?widget.onRefreshAccess:null),
    ])));
  });
}
