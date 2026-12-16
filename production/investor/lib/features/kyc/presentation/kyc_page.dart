import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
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
import 'verification_stepper.dart';
import 'package:go_router/go_router.dart';
import 'package:shehnat_investor/widgets/investor_layout.dart';
import 'package:shehnat_investor/l10n/information_strings.dart';

class KycPage extends StatelessWidget {
  const KycPage({super.key});
  @override
  Widget build(BuildContext context) {
    final auth=context.watch<AuthBloc>().state;
    if(auth is! AuthAuthenticated) return const SizedBox.shrink();
    final api=context.watch<InvestorApi>();
    final bloc=context.read<AuthBloc>();
    final account=auth.account;
    if(!bloc.isCurrentSession(account)) return const SizedBox.shrink();
    return BlocProvider(
      key:ObjectKey(api),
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
  final _sections={for(final section in KycSection.values)section:GlobalKey()};
  KycDraft _draft()=>KycDraft({for(final e in _fields.entries)e.key:e.value.text},_nationality,_residence,_idType);
  void _jump(KycSection section){
    if(!widget.isCurrent())return;
    final target=_sections[section]?.currentContext;
    if(target!=null){
      FocusScope.of(context).unfocus();
      Scrollable.ensureVisible(target,alignment:0.08);
    }
  }
  Widget _section(KycSection section, {String? hint})=>Padding(
    key:_sections[section],padding:const EdgeInsets.only(top:ShehnatSpace.space3,bottom:ShehnatSpace.space1),
    child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      ShehnatSectionHeader(title:kycSectionLabel(InvestorStrings.of(context),section)),
      if(hint!=null)Text(hint),
    ]));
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
      entry.value.text=value is String?value:'';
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
      onChanged:(_)=>setState((){}),
      decoration:InputDecoration(labelText:label,counterText:'')));
  @override
  Widget build(BuildContext context)=>BlocBuilder<KycBloc,KycState>(
    builder:(context,state){
      if(!widget.isCurrent())return const SizedBox.shrink();
      final copy=InvestorStrings.of(context);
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
        if(state.busy||_picking)...[
          const InvestorLoading(showLabel:false),
          Semantics(liveRegion:true,child:Text(_picking?copy.kycFilePicking:copy.kycProcessing)),
        ],
        if(state.requiresReload)InvestorNotice(message:copy.kycRecoveryGuide,tone:ShehnatCalloutTone.attention),
        if(state.error!=null)Semantics(liveRegion:true,child:Text(state.error!,key:const Key('kyc-error'))),
        if(state.confirmed&&app!=null)...[
          const ShehnatIllustration(ShehnatArt.verification,size:96),
          ShehnatCallout(message: InvestorStrings.of(context).applicationSubmittedAwaitTheReview,
            tone: ShehnatCalloutTone.info),
          SelectableText(InvestorStrings.of(context).applicationReference(app.id)),
          Text(InvestorStrings.of(context).acknowledgedApplicationVersion('${app.version+1}')),
          Text(InvestorStrings.of(context).submissionIsNotApprovalRefresh),
          ScreenButton(label:copy.kycOpenStatus,onPressed:!state.busy&&widget.isCurrent()?()=>context.push('/kyc/status'):null),
        ],
        if(app!=null)ShehnatPanel(title:copy.infoApplicationStatus,child:Column(
          crossAxisAlignment:CrossAxisAlignment.stretch,children:[
            Text(copy.statusLabel(state.confirmed?copy.submitted:registrationStatusLabel(app.status))),
            if(!state.confirmed)SelectableText(copy.applicationReference(app.id)),
          ])),
        if(app?.decisionReason!=null)InvestorNotice(message:app!.decisionReason!,tone:ShehnatCalloutTone.attention),
        if(app!=null&&!state.requiresReload&&!state.busy)
          KycReviewComments(key:ValueKey((widget.api,app.id,app.version)),api:widget.api,
            applicationId:app.id,isCurrent:widget.isCurrent),
        if(snapshot!=null&&app==null)
          ScreenButton(label:InvestorStrings.of(context).startIdentityVerification,illustration:ShehnatArt.verification,onPressed:enabled?()=>context.read<KycBloc>().add(const KycCreate()):null),
        if(app!=null&&!app.canSubmit)Text(registrationActionMessage(app)),
        if(snapshot!=null&&app?.canSubmit==true&&!state.confirmed&&review==null)...[
          VerificationStepper(journey:KycJourney.from(_draft(),state),onSection:editable?_jump:null),
          _section(KycSection.personal,hint:copy.kycPersonalGuide),
          _field('firstName',InvestorStrings.of(context).firstName,editable),_field('lastName',InvestorStrings.of(context).lastName,editable),
          _field('dateOfBirth',InvestorStrings.of(context).dateOfBirthYyyyMm,editable),_field('mobile',InvestorStrings.of(context).mobileNumberCountryCode,editable),
          DropdownButtonFormField<String>(key:ValueKey(('nationality',_prefilledApplication)),initialValue:ids.contains(_nationality)?_nationality:null,
            decoration:InputDecoration(labelText:InvestorStrings.of(context).nationalityLabel),
            items: countries.map((c)=>DropdownMenuItem(value:c.id,child:Text(c.name))).toList(),
            onChanged:editable?(v)=>setState(()=>_nationality=v):null,isExpanded:true),
          const SizedBox(height:12),
          _section(KycSection.address,hint:copy.kycAddressGuide),
          DropdownButtonFormField<String>(key:ValueKey(('residence',_prefilledApplication)),initialValue:ids.contains(_residence)?_residence:null,
            decoration:InputDecoration(labelText:InvestorStrings.of(context).residenceLabel),
            items:countries.map((c)=>DropdownMenuItem(value:c.id,child:Text(c.name))).toList(),
            onChanged:editable?(v)=>setState(()=>_residence=v):null,isExpanded:true),
          const SizedBox(height:12),
          _field('line1',InvestorStrings.of(context).addressLine,editable),_field('line2',InvestorStrings.of(context).addressLineOptional,editable),
          _field('city',InvestorStrings.of(context).city,editable),_field('region',InvestorStrings.of(context).regionOptional,editable),
          _field('postalCode',InvestorStrings.of(context).postalCodeOptional,editable),
          _section(KycSection.financial,hint:copy.kycFinancialGuide),
          _field('occupation',InvestorStrings.of(context).occupation,editable),_field('sourceOfFunds',InvestorStrings.of(context).sourceOfFunds,editable),
          _section(KycSection.evidence,hint:copy.kycEvidenceGuide),
          DropdownButtonFormField<String>(key:ValueKey(('idType',_prefilledApplication)),initialValue:_idType,decoration:InputDecoration(labelText:InvestorStrings.of(context).identityDocumentType),
            items:{'passport':InvestorStrings.of(context).passport,'national_id':InvestorStrings.of(context).nationalId,'drivers_licence':InvestorStrings.of(context).drivingLicence,'residence_permit':InvestorStrings.of(context).residencePermit}.entries.map((e)=>DropdownMenuItem(value:e.key,child:Text(e.value))).toList(),
            onChanged:editable?(v)=>setState(()=>_idType=v):null,isExpanded:true),
          SizedBox(height:12),_field('idNumber',InvestorStrings.of(context).identificationNumber,editable),
          for(final entry in {'photo_id':InvestorStrings.of(context).photoIdentification,'proof_of_address':InvestorStrings.of(context).proofOfAddress}.entries)...[
            ShehnatHeading(entry.value),
            if(state.evidence[entry.key]!=null)...[
              Text(InvestorStrings.of(context).scanned(entry.value, state.evidence[entry.key]!.filename)),
              Text(copy.kycSingleEvidenceSelected),
            ]else Text(copy.kycEvidenceMissing),
            for(final item in snapshot.recovered.where((e)=>e.type==entry.key))
              ScreenButton(label:InvestorStrings.of(context).reuse(item.filename),onPressed:editable?()=>context.read<KycBloc>().add(KycRecover(item.versionId)):null),
            ScreenButton(label:InvestorStrings.of(context).upload(entry.value),onPressed:editable?()=>_pick(entry.key):null),
          ],
          _section(KycSection.legal,hint:copy.acceptanceIsRecordedOnlyWhen),
          if(snapshot.legal.ready)...[
            for(final doc in snapshot.legal.items)...[
              ExpansionTile(key:ValueKey((doc.id,doc.revision)),title:Text(doc.title),subtitle:Text('${copy.revisionLabel('${doc.revision}')} · ${copy.kycLegalEnglish}'),
                children:[Padding(padding:EdgeInsets.all(12),child:SelectableText(doc.body))]),
              CheckboxListTile(title:Text(InvestorStrings.of(context).iAcceptRevision(doc.title, '${doc.revision}')),
                value:state.accepted.contains(doc.id),onChanged:editable?(v)=>context.read<KycBloc>().add(KycConsentChanged(doc.id,v??false)):null),
            ],
          ]else Text(InvestorStrings.of(context).legalDocumentsUnavailableBlocked),
          _section(KycSection.review,hint:copy.kycReviewPending),
          Text(copy.kycBankLater),
          ScreenButton(label:copy.reviewIdentityVerification,illustration:ShehnatArt.documents,onPressed:editable&&snapshot.legal.ready?
            ()=>context.read<KycBloc>().add(KycReviewRequested(_draft())):null),
        ],
        if(snapshot!=null&&review!=null&&app?.canSubmit==true&&!state.confirmed)...[
          ShehnatHeading(InvestorStrings.of(context).reviewYourApplication),
          Text(copy.kycJourneyHint),
          Text(InvestorStrings.of(context).verifyAllDetailsEvidenceAnd),
          ShehnatDetailSection(title:copy.kycPersonalSection,items:[
          for(final entry in {
            'firstName':copy.firstName,'lastName':copy.lastName,
            'dateOfBirth':copy.dateOfBirth,'mobile':copy.mobileNumber,
          }.entries)
            ShehnatDisplayValue(entry.value,review.value(entry.key)),
          ShehnatDisplayValue(copy.nationalityLabel,countries.firstWhere((c)=>c.id==review.nationality).name),
          ]),
          const SizedBox(height:ShehnatSpace.space2),
          ShehnatDetailSection(title:copy.kycAddressSection,items:[
          ShehnatDisplayValue(copy.residenceLabel,countries.firstWhere((c)=>c.id==review.residence).name),
          for(final entry in {
            'line1':copy.addressLine,'line2':copy.addressLine2,'city':copy.city,
            'region':copy.region,'postalCode':copy.postalCode,
          }.entries)
            ShehnatDisplayValue(entry.value,review.value(entry.key).isEmpty?copy.kycNoValue:review.value(entry.key)),
          ]),
          const SizedBox(height:ShehnatSpace.space2),
          ShehnatDetailSection(title:copy.kycFinancialSection,items:[
            for(final entry in {'occupation':copy.occupation,'sourceOfFunds':copy.sourceOfFunds}.entries)
              ShehnatDisplayValue(entry.value,review.value(entry.key)),
          ]),
          const SizedBox(height:ShehnatSpace.space2),
          ShehnatDetailSection(title:copy.kycEvidenceSection,items:[
            ShehnatDisplayValue(copy.identityDocumentType,copy.idTypeLabel(review.idType)),
            ShehnatDisplayValue(copy.identificationNumber,review.value('idNumber')),
          ]),
          for(final entry in {'photo_id':copy.photoIdentification,'proof_of_address':copy.proofOfAddress}.entries)
            Text(copy.scanned(entry.value,state.evidence[entry.key]!.filename)),
          const SizedBox(height:ShehnatSpace.space2),
          ShehnatHeading(copy.kycLegalSection),
          Text(copy.acceptanceIsRecordedOnlyWhen),
          for(final doc in snapshot.legal.items)
            Text('${doc.title} · ${copy.revisionLabel('${doc.revision}')} · ${copy.kycSelectedForSubmission}'),
          ScreenButton(label:InvestorStrings.of(context).editApplication,onPressed:enabled?()=>context.read<KycBloc>().add(const KycReviewCancelled()):null),
          ScreenButton(label:InvestorStrings.of(context).submitIdentityVerification,illustration:ShehnatArt.documents,onPressed:enabled?()=>context.read<KycBloc>().add(const KycSubmit()):null),
        ],
        ScreenButton(label:InvestorStrings.of(context).refreshVerificationStatus,onPressed:state.busy||_picking||!widget.isCurrent()?null:()=>context.read<KycBloc>().add(const KycLoad())),
      ]);
    });
}
