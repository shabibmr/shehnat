import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_event.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_state.dart';
import 'package:shehnat_investor/features/kyc/presentation/kyc_page.dart';
import 'dart:async';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/widgets/investor_feedback.dart';
import 'package:file_selector/file_selector.dart';
import 'package:shehnat_investor/demo/demo_stores.dart' show demoPickFile;
import 'package:shehnat_investor/features/documents/pick_file.dart';
import 'package:shehnat_investor/features/kyc/data/kyc_repository.dart';
import 'package:shehnat_investor/features/kyc/domain/kyc_data.dart';
import 'package:shehnat_investor/features/kyc/presentation/bloc/kyc_event.dart';
import 'package:shehnat_investor/features/kyc/presentation/verification_stepper.dart';
import 'demo/demo_support.dart';
import 'participation_fixtures.dart';
import 'package:shehnat_investor/features/kyc/presentation/bloc/kyc_bloc.dart';

Future<void> mountKyc(WidgetTester tester,{String status='draft',bool legalReady=true,void Function()? onComments,int Function()? applicationVersion,String Function()? profileName,PickFile? pickFile,http.Response Function(Map<String,dynamic>)? onUpload,void Function(AuthBloc)? onAuth}) async {
  final auth=AuthBloc(FixtureSessionRepository(initialCredential:'fixture'));
  final authenticated=auth.stream.firstWhere((s)=>s is AuthAuthenticated);
  auth.add(const AuthRestoreRequested());
  await authenticated;
  onAuth?.call(auth);
  final client=ApiClient(baseUrl:'https://test.invalid',token:'fixture',httpClient:MockClient((r) async {
    if(r.url.path=='/api/v1/applications/00000000-0000-0000-0000-000000000001/comments'){
      onComments?.call();
      expect(r.method,'GET');
      expect(r.headers['authorization'],'Bearer fixture');
      return http.Response(jsonEncode({'items':[{'id':'00000000-0000-0000-0000-000000000002',
        'visibility':'participant','body':'Please clarify the residential address.','authoredByMe':false,
        'createdAt':'2026-12-10T12:00:00Z'}],'nextBefore':null}),200);
    }
    if(r.method=='POST'&&r.url.path=='/api/v1/me/documents'){
      return onUpload!(jsonDecode(r.body) as Map<String,dynamic>);
    }
    final Object body=switch(r.url.path){
      '/api/v1/me/applications'=>{'items':[{'id':'00000000-0000-0000-0000-000000000001','application_type':'identity_kyc','status':status,'current_revision':1,'version':applicationVersion?.call()??2,'decision_reason':status=='returned'?'Correct address':null}]},
      '/api/v1/me/kyc/profile'=>{'firstName':profileName?.call()??'Amina'},
      '/api/v1/me/kyc/legal-documents'=>{'ready':legalReady,'items':[
        for(final code in ['terms_of_service','privacy_notice'])
          {'id':code,'code':code,'title':code,'body':'Synthetic legal text','revision':1,'locale':'en','accepted':false}
      ]},
      '/api/v1/me/kyc/evidence'=>{'items':[{'documentType':'photo_id','documentVersionId':'photo','filename':'id.pdf','scanStatus':'clean'}]},
      _=>{'items':[{'id':'ae','name':'United Arab Emirates'}]}
    };
    return http.Response(jsonEncode(body),200);
  }));
  addTearDown(() async {await auth.close();client.close();});
  await tester.pumpWidget(MultiRepositoryProvider(providers:[
    RepositoryProvider<InvestorApi>.value(value:InvestorApi(client)),
    if(pickFile!=null)RepositoryProvider<PickFile>.value(value:pickFile),
  ],child:BlocProvider<AuthBloc>.value(value:auth,child:const MaterialApp(home:KycPage()))));
  await tester.pumpAndSettle();
}
Future<void> revealKyc(WidgetTester tester,Finder target) async {
  final list=find.descendant(of:find.byKey(const Key('screen-REG-04')),matching:find.byType(ListView));
  expect(list,findsOneWidget);
  for(var i=0;i<30&&target.hitTestable().evaluate().isEmpty;i++){
    await tester.drag(list,const Offset(0,-250));
    await tester.pumpAndSettle();
  }
  expect(target.hitTestable(),findsOneWidget);
}
void main(){
 testWidgets('same application revision retains edits but changed revision reloads owned profile',(tester) async{
  var version=2;
  var name='Amina';
  await mountKyc(tester,applicationVersion:()=>version,profileName:()=>name);
  final first=find.byWidgetPredicate((w)=>w is TextField&&w.decoration?.labelText=='First name');
  final refresh=find.text('Refresh verification status');
  final list=find.descendant(of:find.byKey(const Key('screen-REG-04')),matching:find.byType(ListView));
  Future<void> returnToFirst() async {
    final scrolling=find.descendant(of:list,matching:find.byType(Scrollable)).first;
    tester.state<ScrollableState>(scrolling).position.jumpTo(0);
    await tester.pumpAndSettle();
    await revealKyc(tester,first);
  }
  await returnToFirst();
  await tester.enterText(first,'Unsaved edit');
  await tester.testTextInput.receiveAction(TextInputAction.done);
  await revealKyc(tester,refresh);
  await tester.tap(refresh);
  await tester.pumpAndSettle();
  await returnToFirst();
  expect(tester.widget<TextField>(first).controller!.text,'Unsaved edit');
  version=3;
  name='Updated profile';
  await revealKyc(tester,refresh);
  await tester.tap(refresh);
  await tester.pumpAndSettle();
  await returnToFirst();
  expect(tester.widget<TextField>(first).controller!.text,'Updated profile');
 });

 testWidgets('returned KYC displays only requested participant comment history',(tester) async{
  var reads=0;
  await mountKyc(tester,status:'returned',onComments:()=>reads++);
  expect(reads,0);
  final show=find.text('View review comments');
  await revealKyc(tester,show);
  await tester.tap(show);
  await tester.pumpAndSettle();
  expect(reads,1);
  expect(find.text('Please clarify the residential address.'),findsOneWidget);
  expect(find.text('Review team'),findsOneWidget);
  expect(find.byType(TextField),findsWidgets);
 });

 testWidgets('incomplete form cannot reach confirmation or submit',(tester) async{
  await mountKyc(tester);
  final review=find.text('Review identity verification');
  await revealKyc(tester,review);
  final bloc=BlocProvider.of<KycBloc>(tester.element(review));
  await tester.tap(review);
  await tester.pumpAndSettle();
  expect(find.text('Submit identity verification'),findsNothing);
  expect(bloc.state.review,isNull);
  expect(bloc.state.error,isNotNull);
 });

 testWidgets('recovered evidence is not selected until explicit user action',(tester) async{
  await mountKyc(tester);
  final reuse=find.text('Reuse id.pdf');
  await revealKyc(tester,reuse);
  final bloc=BlocProvider.of<KycBloc>(tester.element(reuse));
  expect(bloc.state.evidence,isEmpty);
  expect(find.text('Photo identification: id.pdf — scanned'),findsNothing);
  await tester.tap(reuse);
  await tester.pumpAndSettle();
  final selected=find.text('Photo identification: id.pdf — scanned');
  expect(bloc.state.evidence['photo_id']?.versionId,'photo');
  // The selected row precedes the reuse button in a lazy list. Move to
  // the top, then reveal the exact selected row instead of guessing an offset.
  final list=find.descendant(of:find.byKey(const Key('screen-REG-04')),matching:find.byType(ListView));
  for(var i=0;i<20&&selected.hitTestable().evaluate().isEmpty;i++){
    await tester.drag(list,const Offset(0,100));
    await tester.pumpAndSettle();
  }
  if(selected.hitTestable().evaluate().isEmpty) {
    await revealKyc(tester,selected);
  }
  expect(selected.hitTestable(),findsOneWidget);
 });
 testWidgets('rejected application exposes no editable submission form',(tester) async{
  await mountKyc(tester,status:'rejected');
  expect(find.text('Status: Rejected'),findsOneWidget);
  expect(find.byType(TextField),findsNothing);
  expect(find.text('Submit identity verification'),findsNothing);
  expect(find.text('Review identity verification'),findsNothing);
 });
 testWidgets('returned application exposes correction reason and form',(tester) async{
  await mountKyc(tester,status:'returned');
  expect(find.text('Correct address'),findsOneWidget);
  expect(find.byType(TextField),findsWidgets);
 });
 testWidgets('unpublished legal documents disable submission',(tester) async{
  await mountKyc(tester,legalReady:false);
  await revealKyc(tester,find.text('Review identity verification'));
  final button=find.ancestor(of:find.text('Review identity verification'),matching:find.byType(FilledButton));
  expect(tester.widget<FilledButton>(button).onPressed,isNull);
 });
 testWidgets('a chosen file is uploaded and selected as evidence',(tester) async{
  Map<String,dynamic>? sent;
  await mountKyc(tester,pickFile:demoPickFile,onUpload:(body){
    sent=body;
    return http.Response(jsonEncode({'documentVersionId':'new-version','scanStatus':'clean'}),200);
  });
  final upload=find.text('Upload Proof of address');
  await revealKyc(tester,upload);
  final bloc=BlocProvider.of<KycBloc>(tester.element(upload));
  await tester.tap(upload);
  await tester.pumpAndSettle();
  expect(sent?['documentType'],'proof_of_address');
  expect(sent?['mimeType'],'application/pdf');
  expect(bloc.state.evidence['proof_of_address']?.versionId,'new-version');
  expect(find.text('Proof of address: demo-document.pdf — scanned'),findsOneWidget);
 });
 testWidgets('an interrupted upload selects nothing and asks for a refresh',(tester) async{
  await mountKyc(tester,pickFile:demoPickFile,onUpload:(_)=>http.Response('{"code":"service_unavailable"}',503));
  final upload=find.text('Upload Proof of address');
  await revealKyc(tester,upload);
  final bloc=BlocProvider.of<KycBloc>(tester.element(upload));
  await tester.tap(upload);
  await tester.pumpAndSettle();
  expect(bloc.state.evidence,isEmpty);
  expect(bloc.state.requiresReload,isTrue);
  expect(find.byKey(const Key('kyc-error')),findsOneWidget);
  final refresh=find.text('Refresh verification status');
  await revealKyc(tester,refresh);
  await tester.tap(refresh);
  await tester.pumpAndSettle();
  expect(bloc.state.requiresReload,isFalse);
  expect(find.byKey(const Key('kyc-error')),findsNothing);
 });
 testWidgets('a file chosen after sign-out is never uploaded',(tester) async{
  final picked=Completer<XFile?>();
  var uploads=0;
  late AuthBloc auth;
  await mountKyc(tester,onAuth:(value)=>auth=value,
    pickFile:({List<XTypeGroup> acceptedTypeGroups=const []})=>picked.future,
    onUpload:(_){uploads++;return http.Response('{}',200);});
  final upload=find.text('Upload Proof of address');
  await revealKyc(tester,upload);
  await tester.tap(upload);
  await tester.pump();
  auth.add(const AuthSignOutRequested());
  await tester.pumpAndSettle();
  picked.complete(await demoPickFile());
  await tester.pumpAndSettle();
  expect(uploads,0);
  expect(tester.takeException(),isNull);
 });
 testWidgets('each step shows its state and exactly one action, with one marked next',(tester) async{
  final opened=<KycSection>[];
  await tester.pumpWidget(MaterialApp(home:Scaffold(body:SingleChildScrollView(child:VerificationStepper(
    journey:const KycJourney({KycSection.personal,KycSection.evidence}),onSection:opened.add)))));
  expect(find.text('Next: Address and residence'),findsOneWidget);
  expect(find.text('Continue'),findsOneWidget);
  expect(find.text('Complete'),findsNothing);
  expect(find.text('Edit'),findsNWidgets(2));
  expect(find.text('Open'),findsNWidgets(3));
  expect(find.text('Complete the steps above first'),findsOneWidget);
  for(final section in KycSection.values){
    final row=find.byKey(ValueKey('kyc-step-${section.name}'));
    await tester.ensureVisible(row);
    await tester.tap(row);
  }
  expect(opened,KycSection.values);
 });
 testWidgets('with every section filled the next step is review',(tester) async{
  await tester.pumpWidget(MaterialApp(home:Scaffold(body:SingleChildScrollView(child:VerificationStepper(
    journey:KycJourney(KycJourney.preparation.toSet()),onSection:null)))));
  expect(find.text('Next: Review and submit'),findsOneWidget);
  expect(find.text('Ready to review'),findsOneWidget);
  expect(tester.widgetList<OutlinedButton>(find.byType(OutlinedButton)).every((b)=>b.onPressed==null),isTrue);
 });
 testWidgets('a refused review shows its reason on a phone screen',(tester) async{
  tester.view..physicalSize=const Size(375,812)..devicePixelRatio=1;
  addTearDown(tester.view.reset);
  await mountKyc(tester);
  final review=find.text('Review identity verification');
  for(var attempt=0;attempt<2;attempt++){
    await revealKyc(tester,review);
    await tester.tap(review);
    await tester.pumpAndSettle();
    final error=find.byKey(const Key('kyc-error'));
    expect(error.hitTestable(),findsOneWidget);
    expect(tester.widget<InvestorNotice>(error).tone,ShehnatCalloutTone.error);
  }
 });
 testWidgets('every step opens its section on a phone screen',(tester) async{
  tester.view..physicalSize=const Size(375,812)..devicePixelRatio=1;
  addTearDown(tester.view.reset);
  await mountKyc(tester);
  final list=find.descendant(of:find.byKey(const Key('screen-REG-04')),matching:find.byType(ListView));
  for(final (section,title) in [
    (KycSection.personal,'Identity and contact information'),(KycSection.financial,'Financial background'),
    (KycSection.evidence,'Identity evidence'),(KycSection.legal,'Current legal revisions'),
  ]){
    final row=find.byKey(ValueKey('kyc-step-${section.name}'));
    await tester.scrollUntilVisible(row,-300,scrollable:find.descendant(of:list,matching:find.byType(Scrollable)).first);
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ShehnatSectionHeader,title).hitTestable(),findsOneWidget,reason:section.name);
  }
 });
 test('the demo accepts an upload through the same repository',() async{
  final file=(await demoPickFile())!;
  final repository=KycRepository(DemoHarness().api);
  final uploaded=await repository.upload('photo_id',file.name,await file.readAsBytes());
  expect(uploaded.versionId,isNotEmpty);
  expect(uploaded.filename,'demo-document.pdf');
 });
 testWidgets('returning from review to a scrolled form rebuilds and opens the legal text',(tester) async{
  await mountKyc(tester,pickFile:demoPickFile,onUpload:(body)=>
    http.Response(jsonEncode({'documentVersionId':'v-${body['documentType']}','scanStatus':'clean'}),200));
  final review=find.text('Review identity verification');
  await revealKyc(tester,review);
  final bloc=BlocProvider.of<KycBloc>(tester.element(review));
  for(final type in ['photo_id','proof_of_address']){
    final file=(await demoPickFile())!;
    bloc.add(KycUpload(type,file.name,await file.readAsBytes()));
    await tester.pumpAndSettle();
  }
  for(final id in ['terms_of_service','privacy_notice']){
    bloc.add(KycConsentChanged(id,true));
    await tester.pumpAndSettle();
  }
  bloc.add(const KycReviewRequested(KycDraft({
    'firstName':'Amina','lastName':'Example','dateOfBirth':'1990-01-01','mobile':'+971501234567',
    'line1':'Address','city':'Dubai','occupation':'Engineer','sourceOfFunds':'Salary','idNumber':'fixture-id','idExpiryDate':'2099-01-01',
  },'ae','ae','passport')));
  await tester.pumpAndSettle();
  final edit=find.text('Edit application');
  await revealKyc(tester,edit);
  await tester.tap(edit);
  await tester.pumpAndSettle();
  expect(tester.takeException(),isNull);
  final terms=find.text('terms_of_service');
  await tester.ensureVisible(terms);
  await tester.pumpAndSettle();
  await tester.tap(terms);
  await tester.pumpAndSettle();
  expect(find.text('Synthetic legal text'),findsOneWidget);
  expect(tester.takeException(),isNull);
 });
}
