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
import 'participation_fixtures.dart';
import 'package:shehnat_investor/features/kyc/presentation/bloc/kyc_bloc.dart';

Future<void> mountKyc(WidgetTester tester,{String status='draft',bool legalReady=true,void Function()? onComments,int Function()? applicationVersion,String Function()? profileName}) async {
  final auth=AuthBloc(FixtureSessionRepository(initialCredential:'fixture'));
  final authenticated=auth.stream.firstWhere((s)=>s is AuthAuthenticated);
  auth.add(const AuthRestoreRequested());
  await authenticated;
  final client=ApiClient(baseUrl:'https://test.invalid',token:'fixture',httpClient:MockClient((r) async {
    if(r.url.path=='/api/v1/applications/00000000-0000-0000-0000-000000000001/comments'){
      onComments?.call();
      expect(r.method,'GET');
      expect(r.headers['authorization'],'Bearer fixture');
      return http.Response(jsonEncode({'items':[{'id':'00000000-0000-0000-0000-000000000002',
        'visibility':'participant','body':'Please clarify the residential address.','authoredByMe':false,
        'createdAt':'2026-12-10T12:00:00Z'}],'nextBefore':null}),200);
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
 testWidgets('guided sections expose existing requirements and no approval claim',(tester) async{
  await mountKyc(tester);
  expect(find.byKey(const Key('kyc-preparation-progress')),findsOneWidget);
  final step=find.byKey(const ValueKey('kyc-step-evidence'));
  await revealKyc(tester,step);
  await tester.tap(step);
  await tester.pumpAndSettle();
  expect(find.text('Identity and address evidence'),findsWidgets);
  expect(find.text('No clean scanned version selected'),findsWidgets);
  expect(find.text('Submit identity verification'),findsNothing);
  expect(tester.takeException(),isNull);
 });
 testWidgets('same application revision retains edits but changed revision reloads owned profile',(tester) async{
  var version=2;
  var name='Amina';
  await mountKyc(tester,applicationVersion:()=>version,profileName:()=>name);
  final first=find.byWidgetPredicate((w)=>w is TextField&&w.decoration?.labelText=='First name');
  final refresh=find.text('Refresh verification status');
  final list=find.descendant(of:find.byKey(const Key('screen-REG-04')),matching:find.byType(ListView));
  Future<void> returnToFirst() async {
    for(var i=0;i<30&&first.hitTestable().evaluate().isEmpty;i++){
      await tester.drag(list,const Offset(0,250));
      await tester.pumpAndSettle();
    }
    expect(first.hitTestable(),findsOneWidget);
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
}
