import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/notifications/data/inbox.dart';
import 'package:shehnat_investor/features/notifications/presentation/inbox_cubit.dart';

const id='00000000-0000-0000-0000-000000000001';
Map<String,dynamic> row({String? readAt})=>{'id':id,'created_at':'2026-12-10T00:00:00Z','delivered_at':'2026-12-10T00:01:00Z','read_at':readAt};
void main(){
 test('invalid cursor rejected',(){
  expect(()=>InboxPage.fromJson({'items':[row()],'nextCursor':'bad','unreadCount':'1'}),throwsFormatException);
 });
 test('read acknowledgement retains older loaded page and authoritative count',()async{
  const newer='00000000-0000-0000-0000-000000000002';
  var marked=false;
  final client=ApiClient(baseUrl:'https://test.invalid',token:'token',httpClient:MockClient((request)async{
   if(request.method=='POST'){
    marked=true;
    return http.Response(jsonEncode({'id':id,'readAt':'2026-12-10T01:00:00Z'}),200);
   }
   final older=request.url.queryParameters['before']!=null;
   final item=older?row():{...row(),'id':newer};
   return http.Response(jsonEncode({'items':[item],'nextCursor':older?null:newer,'unreadCount':marked?'1':'2'}),200);
  }));
  final cubit=InboxCubit(InvestorApi(client),current:()=>true);
  addTearDown(client.close);addTearDown(cubit.close);
  await cubit.refresh();await cubit.more();await cubit.markRead(id);
  expect(cubit.state.items.map((item)=>item.id),[newer,id]);
  expect(cubit.state.items.last.readAt,isNotNull);
  expect(cubit.state.cursor,isNull);
  expect(cubit.state.unreadCount,'1');
 });
 test('authenticated inbox and idempotent read acknowledgement refresh',()async{
  var marked=false;
  final client=ApiClient(baseUrl:'https://test.invalid',token:'token',httpClient:MockClient((request)async{
   expect(request.headers['Authorization'],'Bearer token');
   if(request.method=='POST'){
    expect(request.url.path,'/api/v1/me/notifications/$id/read');
    marked=true;
    return http.Response(jsonEncode({'id':id,'readAt':'2026-12-10T01:00:00Z'}),200);
   }
   expect(request.url.path,'/api/v1/me/notifications');
   expect(request.url.queryParameters['unread'],'false');
   return http.Response(jsonEncode({'items':[row(readAt:marked?'2026-12-10T01:00:00Z':null)],'nextCursor':null,'unreadCount':marked?'0':'1'}),200);
  }));
  final cubit=InboxCubit(InvestorApi(client),current:()=>true);
  addTearDown(client.close);addTearDown(cubit.close);
  await cubit.refresh();
  expect(cubit.state.unreadCount,'1');
  await cubit.markRead(id);
  expect(cubit.state.unreadCount,'0');
  expect(cubit.state.items.single.readAt,isNotNull);
 });
}
