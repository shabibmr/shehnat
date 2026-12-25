import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/l10n/information_strings.dart';
import 'package:shehnat_investor/l10n/instant_format.dart';
import 'package:shehnat_investor/widgets/investor_layout.dart';
import 'package:shehnat_investor/widgets/investor_feedback.dart';
import 'package:file_selector/file_selector.dart';
import 'package:shehnat_investor/features/documents/pick_file.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_state.dart';
import 'package:shehnat_investor/router/screens.dart';
import 'package:shehnat_investor/screens/scaffold_page.dart';
import 'package:shehnat_investor/registration/registration_state.dart';
import '../data/kyc_repository.dart';
import '../domain/kyc_data.dart';
import 'bloc/kyc_bloc.dart';
import 'bloc/kyc_event.dart';
import 'bloc/kyc_state.dart';
import 'kyc_review_comments.dart';
import 'verification_status_card.dart';
import 'verification_stepper.dart';

class KycPage extends StatelessWidget {
  const KycPage({super.key});
  @override
  Widget build(BuildContext context) {
    final auth=context.watch<AuthBloc>().state;
    if(auth is! AuthAuthenticated) return const SizedBox.shrink();
    final api=context.watch<InvestorApi>();
    final bloc=context.read<AuthBloc>();
    final account=auth.account;
    if(!bloc.isCurrentSession(account))return const SizedBox.shrink();
    return BlocProvider(
      key:ValueKey((api,account.accountId)),
      create:(_) => KycBloc(KycRepository(api),isCurrent:()=>bloc.isCurrentSession(account))
        ..add(const KycLoad()),
      child:_KycForm(api:api,isCurrent:()=>bloc.isCurrentSession(account)),
    );
  }
}

class _KycForm extends StatefulWidget {
  const _KycForm({required this.api,required this.isCurrent});
  final InvestorApi api;
  final bool Function() isCurrent;
  @override
  State<_KycForm> createState()=>_KycFormState();
}
class _KycFormState extends State<_KycForm> {
  final _fields={for(final key in KycDraft.limits.keys)key:TextEditingController()};
  String? _nationality,_residence,_idType;
  (String?, int?, String?)? _prefilledApplication;
  bool _picking=false;
  final _errorKey=GlobalKey();
  final _sectionKeys={for(final section in KycSection.values)section:GlobalKey()};
  static const _dateFields={'dateOfBirth','idExpiryDate'};
  KycDraft _readDraft()=>KycDraft({for(final entry in _fields.entries)entry.key:
    _dateFields.contains(entry.key)?isoFromTypedDate(entry.value.text):entry.value.text},_nationality,_residence,_idType);
  Widget _heading(KycSection section,String title)=>ShehnatSectionHeader(key:_sectionKeys[section],title:title);
  void _navigate(KycSection section)=>_scrollTo(_sectionKeys[section]!);
  void _scrollTo(GlobalKey key){
    final target=key.currentContext;
    if(target!=null&&widget.isCurrent()){
      FocusScope.of(context).unfocus();
      Scrollable.ensureVisible(target,alignment:.15);
    }
  }
  @override
  void dispose(){for(final controller in _fields.values){controller.dispose();}super.dispose();}
  void _prefill(KycSnapshot snapshot){
    final app=snapshot.application;
    final scope=(app?.id,app?.version,app?.status);
    if(_prefilledApplication==scope)return;
    _prefilledApplication=scope;
    // Unsaved personal details belong to one application revision only.
    // On a changed revision, restart from the owned server profile.
    _nationality=null;
    _residence=null;
    _idType=null;
    final profile=snapshot.profile;
    final address=profile['address'];
    final mobile=profile['mobile'];
    for(final entry in _fields.entries){
      final key=entry.key;
      final value=key=='mobile'&&mobile is Map?mobile['value']:
        address is Map&&address.containsKey(key)?address[key]:profile[key];
      final text=value is String?value:'';
      entry.value.text=_dateFields.contains(key)?formatDateText(text):text;
    }
    final ids=snapshot.countries.map((c)=>c.id).toSet();
    if(ids.contains(profile['nationalityId']))_nationality=profile['nationalityId'] as String;
    if(ids.contains(profile['residenceId']))_residence=profile['residenceId'] as String;
  }
  Future<void> _pick(String type) async {
    if (_picking || !widget.isCurrent()) return;
    final bloc=context.read<KycBloc>();
    final initial=bloc.state;
    final app=initial.snapshot?.application;
    if (app?.canSubmit != true || initial.busy || initial.requiresReload ||
        initial.confirmed || initial.review != null) {
      return;
    }
    bool stillCurrent() => mounted && !bloc.isClosed && widget.isCurrent() &&
        identical(bloc.state, initial);
    setState(()=>_picking=true);
    try {
      final file=await (context.read<PickFile?>() ?? openFile)(acceptedTypeGroups:[
        XTypeGroup(label:InvestorStrings.of(context).pdfAndImages,extensions:['pdf','jpg','jpeg','png'],mimeTypes:['application/pdf','image/jpeg','image/png'],uniformTypeIdentifiers:['com.adobe.pdf','public.jpeg','public.png'])
      ]);
      if(file==null||!stillCurrent())return;
      final length=await file.length();
      if(!stillCurrent())return;
      if(length<=0||length>5*1024*1024||file.name.isEmpty||file.name.length>200||
          !RegExp(r'\.(pdf|jpe?g|png)$',caseSensitive:false).hasMatch(file.name)) {
        throw ArgumentError('File size or type');
      }
      final bytes=await file.readAsBytes();
      if(!stillCurrent())return;
      if(bytes.length!=length||bytes.isEmpty||bytes.length>5*1024*1024)throw ArgumentError('File changed');
      bloc.add(KycUpload(type,file.name,bytes));
    }catch(_){
      if(mounted&&widget.isCurrent())ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(InvestorStrings.of(context).selectAPdfJpegOr)));
    }finally{
      if(mounted)setState(()=>_picking=false);
    }
  }
  Widget _field(String key,String label,bool enabled)=>Padding(
    padding:const EdgeInsets.only(bottom:12),
    child:TextField(controller:_fields[key],enabled:enabled,maxLength:KycDraft.limits[key],
      onChanged:(_)=>setState((){}),decoration:InputDecoration(labelText:label,counterText:'')));
  @override
  Widget build(BuildContext context)=>BlocConsumer<KycBloc,KycState>(
    // The form is several screens long and its buttons are at the end.
    listenWhen:(before,after)=>before.error==null&&after.error!=null,
    listener:(context,_)=>WidgetsBinding.instance.addPostFrameCallback((_)=>_scrollTo(_errorKey)),
    builder:(context,state){
      if(!widget.isCurrent())return const SizedBox.shrink();
      final screen=screenById('REG-04');
      final snapshot=state.snapshot;
      if(snapshot!=null)_prefill(snapshot);
      final app=snapshot?.application;
      final enabled=!_picking&&!state.busy&&!state.requiresReload&&!state.confirmed&&widget.isCurrent();
      final editable=enabled&&app?.canSubmit==true;
      final review=state.review;
      final countries=snapshot?.countries??const <KycCountry>[];
      final ids=countries.map((c)=>c.id).toSet();
      return ScaffoldPage(illustration:ShehnatArt.verification,layout:InvestorPageLayout.detailedForm,screenId:screen.id,title:InvestorStrings.of(context).screenTitle(screen.id),purpose:InvestorStrings.of(context).screenPurpose(screen.id),children:[
        if(state.busy||_picking)const InvestorLoading(showLabel:false),
        if(state.requiresReload)InvestorNotice(message:InvestorStrings.of(context).kycRecoveryGuide,tone:ShehnatCalloutTone.attention),
        if(state.error!=null)Padding(key:_errorKey,padding:const EdgeInsets.only(bottom:ShehnatSpace.space2),
          child:InvestorNotice(key:const Key('kyc-error'),message:state.error!,tone:ShehnatCalloutTone.error)),
        if(state.confirmed&&app!=null)...[
          ShehnatCallout(message: InvestorStrings.of(context).applicationSubmittedAwaitTheReview,
            tone: ShehnatCalloutTone.info),
          Text(InvestorStrings.of(context).submissionIsNotApprovalRefresh),
        ],
        if(app!=null)VerificationStatusCard(title:InvestorStrings.of(context).infoApplicationStatus,
          status:state.confirmed?'submitted':app.status,
          label:InvestorStrings.of(context).statusLabel(registrationStatusLabel(state.confirmed?'submitted':app.status)),
          reason:state.confirmed?null:app.decisionReason),
        if(app!=null&&!state.requiresReload&&!state.busy)
          KycReviewComments(key:ValueKey((widget.api,app.id,app.version)),api:widget.api,
            applicationId:app.id,isCurrent:widget.isCurrent),
        if(snapshot!=null&&app==null)
          ScreenButton(label:InvestorStrings.of(context).startIdentityVerification,illustration:ShehnatArt.verification,onPressed:enabled?()=>context.read<KycBloc>().add(const KycCreate()):null),
        if(snapshot!=null&&app?.canSubmit==true&&!state.confirmed&&review==null)...[
          VerificationStepper(journey:KycJourney.from(_readDraft(),state),onSection:editable?_navigate:null),
          _heading(KycSection.personal,InvestorStrings.of(context).infoIdentitySection),
          _field('firstName',InvestorStrings.of(context).firstName,editable),_field('lastName',InvestorStrings.of(context).lastName,editable),
          _field('dateOfBirth',InvestorStrings.of(context).dateOfBirthDdMm,editable),_field('mobile',InvestorStrings.of(context).mobileNumberCountryCode,editable),
          DropdownButtonFormField<String>(key:ValueKey(('nationality',_prefilledApplication)),initialValue:ids.contains(_nationality)?_nationality:null,
            decoration:InputDecoration(labelText:InvestorStrings.of(context).nationalityLabel),
            items: countries.map((c)=>DropdownMenuItem(value:c.id,child:Text(c.name))).toList(),
            onChanged:editable?(v)=>setState(()=>_nationality=v):null,isExpanded:true),
          const SizedBox(height:12),
          _heading(KycSection.address,InvestorStrings.of(context).kycAddressSection),
          DropdownButtonFormField<String>(key:ValueKey(('residence',_prefilledApplication)),initialValue:ids.contains(_residence)?_residence:null,
            decoration:InputDecoration(labelText:InvestorStrings.of(context).residenceLabel),
            items:countries.map((c)=>DropdownMenuItem(value:c.id,child:Text(c.name))).toList(),
            onChanged:editable?(v)=>setState(()=>_residence=v):null,isExpanded:true),
          const SizedBox(height:12),
          _field('line1',InvestorStrings.of(context).addressLine,editable),_field('line2',InvestorStrings.of(context).addressLineOptional,editable),
          _field('city',InvestorStrings.of(context).city,editable),_field('region',InvestorStrings.of(context).regionOptional,editable),
          _field('postalCode',InvestorStrings.of(context).postalCodeOptional,editable),
          _heading(KycSection.financial,InvestorStrings.of(context).kycFinancialSection),
          _field('occupation',InvestorStrings.of(context).occupation,editable),_field('sourceOfFunds',InvestorStrings.of(context).sourceOfFunds,editable),
          _heading(KycSection.evidence,InvestorStrings.of(context).infoEvidenceSection),
          Text(InvestorStrings.of(context).kycEvidenceGuide),
          const SizedBox(height:12),
          DropdownButtonFormField<String>(key:ValueKey(('idType',_prefilledApplication)),initialValue:_idType,decoration:InputDecoration(labelText:InvestorStrings.of(context).identityDocumentType),
            items:{'passport':InvestorStrings.of(context).passport,'national_id':InvestorStrings.of(context).nationalId,'drivers_licence':InvestorStrings.of(context).drivingLicence,'residence_permit':InvestorStrings.of(context).residencePermit}.entries.map((e)=>DropdownMenuItem(value:e.key,child:Text(e.value))).toList(),
            onChanged:editable?(v)=>setState(()=>_idType=v):null,isExpanded:true),
          SizedBox(height:12),_field('idNumber',InvestorStrings.of(context).identificationNumber,editable),
          _field('idExpiryDate',InvestorStrings.of(context).idExpiryDateDdMm,editable),
          for(final entry in {'photo_id':InvestorStrings.of(context).photoIdentification,'proof_of_address':InvestorStrings.of(context).proofOfAddress}.entries)...[
            if(state.evidence[entry.key]!=null)Text(InvestorStrings.of(context).scanned(entry.value, state.evidence[entry.key]!.filename)),
            for(final item in snapshot.recovered.where((e)=>e.type==entry.key))
              ScreenButton(label:InvestorStrings.of(context).reuse(item.filename),onPressed:editable?()=>context.read<KycBloc>().add(KycRecover(item.versionId)):null),
            ScreenButton(label:InvestorStrings.of(context).upload(entry.value),onPressed:editable?()=>_pick(entry.key):null),
          ],
          _heading(KycSection.legal,InvestorStrings.of(context).infoConsentSection),
          if(snapshot.legal.ready)...[
            for(final doc in snapshot.legal.items)...[
              ExpansionTile(key:PageStorageKey('kyc-legal-${doc.id}'),title:Text(doc.title),subtitle:Text(InvestorStrings.of(context).revisionLabel('${doc.revision}')),
                children:[Padding(padding:EdgeInsets.all(12),child:SelectableText(doc.body,key:PageStorageKey('kyc-legal-text-${doc.id}')))]),
              CheckboxListTile(title:Text(InvestorStrings.of(context).iAcceptRevision(doc.title, '${doc.revision}')),
                value:state.accepted.contains(doc.id),onChanged:editable?(v)=>context.read<KycBloc>().add(KycConsentChanged(doc.id,v??false)):null),
            ],
          ]else Text(InvestorStrings.of(context).legalDocumentsUnavailableBlocked),
          _heading(KycSection.review,InvestorStrings.of(context).kycReviewSection),
          Text(InvestorStrings.of(context).kycBankLater),
          ScreenButton(label:InvestorStrings.of(context).reviewIdentityVerification,illustration:ShehnatArt.documents,onPressed:editable&&snapshot.legal.ready?
            ()=>context.read<KycBloc>().add(KycReviewRequested(_readDraft())):null),
        ],
        if(snapshot!=null&&review!=null&&app?.canSubmit==true&&!state.confirmed)...[
          ShehnatSectionHeader(title: InvestorStrings.of(context).reviewYourApplication),
          Text(InvestorStrings.of(context).verifyAllDetailsEvidenceAnd, style: Theme.of(context).textTheme.bodySmall),
          ShehnatDetailSection(title: InvestorStrings.of(context).infoReviewDetails, items: [
          for(final entry in {
            'firstName':InvestorStrings.of(context).firstName,'lastName':InvestorStrings.of(context).lastName,'dateOfBirth':InvestorStrings.of(context).dateOfBirth,'mobile':InvestorStrings.of(context).mobileNumber,
            'line1':InvestorStrings.of(context).addressLine,'line2':InvestorStrings.of(context).addressLine2,'city':InvestorStrings.of(context).city,'region':InvestorStrings.of(context).region,
            'postalCode':InvestorStrings.of(context).postalCode,'occupation':InvestorStrings.of(context).occupation,'sourceOfFunds':InvestorStrings.of(context).sourceOfFunds,'idNumber':InvestorStrings.of(context).identificationNumber,
            'idExpiryDate':InvestorStrings.of(context).idExpiryDate
          }.entries)
            ShehnatDisplayValue(entry.value, review.value(entry.key).isEmpty
              ? InvestorStrings.of(context).infoNotProvided : _dateFields.contains(entry.key)
              ? formatDateText(review.value(entry.key)) : review.value(entry.key)),
          ]),
          Text(InvestorStrings.of(context).nationality(countries.firstWhere((c)=>c.id==review.nationality).name)),
          Text(InvestorStrings.of(context).countryOfResidence(countries.firstWhere((c)=>c.id==review.residence).name)),
          Text(InvestorStrings.of(context).identityDocument(InvestorStrings.of(context).idTypeLabel(review.idType))),
          for(final entry in {'photo_id':InvestorStrings.of(context).photoIdentification,'proof_of_address':InvestorStrings.of(context).proofOfAddress}.entries)
            Text(InvestorStrings.of(context).scanned(entry.value, state.evidence[entry.key]!.filename)),
          for(final doc in snapshot.legal.items)
            Text(InvestorStrings.of(context).revisionAccepted(doc.title, '${doc.revision}')),
          ScreenButton(label:InvestorStrings.of(context).editApplication,onPressed:enabled?()=>context.read<KycBloc>().add(const KycReviewCancelled()):null),
          ScreenButton(label:InvestorStrings.of(context).submitIdentityVerification,illustration:ShehnatArt.documents,onPressed:enabled?()=>context.read<KycBloc>().add(const KycSubmit()):null),
        ],
        ScreenButton(label:InvestorStrings.of(context).refreshVerificationStatus,variant:ShehnatButtonVariant.secondary,onPressed:state.busy||_picking||!widget.isCurrent()?null:()=>context.read<KycBloc>().add(const KycLoad())),
      ]);
    });
}
