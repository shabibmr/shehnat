import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/registration/legal_consent_history.dart';

String id(int n)=>'00000000-0000-0000-0000-${n.toString().padLeft(12,'0')}';
Map<String,dynamic> receipt(int n)=>{'id':id(n),'legalDocumentId':id(100),
  'code':'terms_of_service','locale':'en','revision':2,'contentHash':'a'*64,'acceptedAt':'2026-12-10T12:00:00Z'};

void main(){
 test('consent acceptance requires an explicit timezone',(){
  for(final value in ['2026-12-10T12:00:00','invalid']){
   expect(()=>LegalConsentReceipt.fromJson({...receipt(1),'acceptedAt':value}),throwsFormatException);
  }
  final parsed=LegalConsentReceipt.fromJson({...receipt(1),'acceptedAt':'2026-12-10T16:00:00+04:00'});
  expect(parsed.acceptedAt.toIso8601String(),'2026-12-10T12:00:00.000Z');
 });
 test('owned receipt history preserves exact revision and cursor across pages',() async{
  final client=MockClient((request) async{
    expect(request.url.path,'/api/v1/me/consents');
    expect(request.headers['authorization'],'Bearer fixture');
    expect(request.url.queryParameters['limit'],'50');
    final before=request.url.queryParameters['before'];
    if(before==null){
      return http.Response(jsonEncode({'items':[for(var n=51;n>=2;n--)receipt(n)],'nextBefore':id(2)}),200);
    }
    expect(before,id(2));
    return http.Response(jsonEncode({'items':[receipt(1)],'nextBefore':null}),200);
  });
  addTearDown(client.close);
  final api=InvestorApi(ApiClient(baseUrl:'https://test.invalid',token:'fixture',httpClient:client));
  final first=await LegalConsentHistory.load(api);
  final all=await first.more(api);
  expect(all.items.length,51);
  expect(all.items.last.revision,2);
  expect(all.items.last.documentId,id(100));
  expect(all.items.last.contentHash,'a'*64);
  expect(all.nextBefore,isNull);
 });
 test('malformed, duplicated or non-progressing receipts fail closed',(){
  expect(()=>LegalConsentHistory.fromJson({'items':[receipt(1),receipt(1)],'nextBefore':null}),throwsFormatException);
  expect(()=>LegalConsentHistory.fromJson({'items':[receipt(2)],'nextBefore':null},before:id(2)),throwsFormatException);
  expect(()=>LegalConsentHistory.fromJson({'items':[receipt(1)],'nextBefore':id(1)}),throwsFormatException);
  expect(()=>LegalConsentHistory.fromJson({'items':[receipt(1)..['contentHash']='bad'],'nextBefore':null}),throwsFormatException);
 });
}
