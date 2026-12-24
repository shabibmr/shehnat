import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/authentication/domain/repositories/session_repository.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_event.dart';
import 'package:shehnat_investor/features/documents/data/document_inventory.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'participation_fixtures.dart';
import 'participation_test.dart' show click, start;

Map<String,dynamic> row(int n,{String type='photo_id'})=> {
 'id':'00000000-0000-0000-0000-${n.toString().padLeft(12,'0')}',
 'document_type':type,'status':'uploaded','created_at':'2026-12-10T00:00:00Z'
};
void main(){
 test('bounded inventory and category filter preserve metadata only',(){
  final inventory=DocumentInventory.fromJson({'items':[for(var i=0;i<100;i++)row(i,type:i==0?'bank_proof':'photo_id')]});
  expect(inventory.mayBeTruncated,isTrue);
  expect(inventory.categories,['bank_proof','photo_id']);
  expect(inventory.matching('bank_proof').single.documentType,'bank_proof');
  expect(inventory.matching(null).length,100);
 });
 test('invalid inventory size, duplicate id and invalid timestamps fail closed',(){
  for(final items in [[row(1),row(1)],[for(var i=0;i<101;i++)row(i)],[{...row(1),'created_at':'invalid'}]]){
   expect(()=>DocumentInventory.fromJson({'items':items}),throwsFormatException);
  }
 });
 test('authenticated document read cannot publish after session change',()async{
  var current=true;
  final client=ApiClient(baseUrl:'https://test.invalid',token:'fixture',httpClient:MockClient((request)async{
   expect(request.url.path,'/api/v1/me/documents');
   expect(request.headers['Authorization'],'Bearer fixture');
   current=false;
   return http.Response(jsonEncode({'items':[row(1)]}),200);
  }));
  addTearDown(client.close);
  await expectLater(DocumentInventory.load(InvestorApi(client),current:()=>current),throwsA(isA<SessionRevoked>()));
 });

 const copy=InvestorStrings();
 InvestorFixture documents({bool legalFails=false})=>InvestorFixture()..intercept=(request)async=>switch(request.url.path){
  '/api/v1/me/documents'=>http.Response(jsonEncode({'items':[row(1)]}),200),
  '/api/v1/me/kyc/legal-documents'=>legalFails?http.Response('{"code":"unavailable"}',503):http.Response(jsonEncode({'ready':true,'items':[
   for(final (code,title) in [('terms_of_service','Fixture terms'),('privacy_notice','Fixture privacy')])
    {'id':code,'code':code,'title':title,'body':'Synthetic $title text','revision':1,'locale':'en','accepted':true}
  ]}),200),
  _=>null,
 };
 testWidgets('terms and privacy open the published text',(tester)async{
  final router=await start(tester,documents());
  router.go('/profile/documents');await tester.pumpAndSettle();
  expect(find.text(copy.uploadedDocumentsScope),findsOneWidget);
  expect(find.text('Fixture terms'),findsNothing);
  await click(tester,copy.viewTermsAndPrivacy);
  for(final title in ['Fixture terms','Fixture privacy']){
   await click(tester,title);
   expect(find.text('Synthetic $title text'),findsOneWidget);
  }
 });
 testWidgets('unpublished or failed legal text says so and can be retried',(tester)async{
  final router=await start(tester,documents(legalFails:true));
  router.go('/profile/documents');await tester.pumpAndSettle();
  await click(tester,copy.viewTermsAndPrivacy);
  expect(find.text(copy.unableToLoadCurrentLegal),findsOneWidget);
  expect(find.text(copy.refreshLegalDocuments),findsOneWidget);
 });
 testWidgets('receipts open real screens and missing agreements are named',(tester)async{
  for(final (label,location) in [
   (copy.openWalletStatement,'/wallet'),(copy.openInvestmentReceipts,'/portfolio'),
   (copy.openSettlementStatement,'/portfolio?statement=posted'),
  ]){
   final router=await start(tester,documents());
   router.go('/profile/documents');await tester.pumpAndSettle();
   expect(find.text(copy.investmentAgreementsMissing),findsOneWidget);
   await click(tester,label);
   expect('${router.routeInformationProvider.value.uri}',location);
   await tester.pumpWidget(const SizedBox.shrink());
  }
 });
 testWidgets('a switched account never keeps the previous documents',(tester)async{
  final f=documents(),router=await start(tester,f);
  router.go('/profile/documents');await tester.pumpAndSettle();
  await click(tester,copy.viewTermsAndPrivacy);
  expect(find.text('Fixture terms'),findsOneWidget);
  final auth=BlocProvider.of<AuthBloc>(tester.element(find.text('Fixture terms')));
  auth.add(const AuthSignOutRequested());await tester.pumpAndSettle();
  f.intercept=null;
  auth.add(const AuthCredentialSubmitted('next'));await tester.pumpAndSettle();
  router.go('/profile/documents');await tester.pumpAndSettle();
  expect(find.text('Fixture terms'),findsNothing);
  expect(find.text(copy.viewTermsAndPrivacy),findsOneWidget);
  expect(find.text('photo id'),findsNothing);
 });
 for(final width in [320.0,390.0,768.0,1200.0]){
  testWidgets('documents fit ${width.toInt()} px with 200% text',(tester)async{
   final router=await start(tester,documents());
   tester.view.physicalSize=Size(width,800);
   tester.platformDispatcher.textScaleFactorTestValue=2;
   addTearDown(tester.platformDispatcher.clearAllTestValues);
   router.go('/profile/documents');await tester.pumpAndSettle();
   await click(tester,copy.viewTermsAndPrivacy);
   expect(tester.takeException(),isNull);
  });
 }
}
