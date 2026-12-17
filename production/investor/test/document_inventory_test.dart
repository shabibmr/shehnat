import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/authentication/domain/repositories/session_repository.dart';
import 'package:shehnat_investor/features/documents/data/document_inventory.dart';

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
}
