import 'dart:async';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/authentication/domain/repositories/session_repository.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_bloc.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_event.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_state.dart';
import 'package:shehnat_investor/features/kyc/data/kyc_comment_repository.dart';

String id(int n)=>'00000000-0000-0000-0000-${n.toString().padLeft(12,'0')}';
Map<String,dynamic> row(int n)=>{'id':id(n),'body':'Correction $n','visibility':'participant',
  'authoredByMe':n==1,'createdAt':'2026-12-10T12:00:00Z'};
Map<String,dynamic> firstPage()=>{'items':[for(var n=51;n>=2;n--)row(n)],'nextBefore':id(2)};
http.Response response(Map<String,dynamic> data)=>http.Response(jsonEncode(data),200);
KycCommentRepository repository(MockClient client,{bool Function()? current,String? applicationId}) {
  addTearDown(client.close);
  return KycCommentRepository(InvestorApi(ApiClient(baseUrl:'https://test.invalid',token:'fixture',httpClient:client)),
    applicationId??id(99),isCurrent:current??()=>true);
}

void main(){
 test('participant comment read binds owned application and strict cursor across pages',() async{
  final repo=repository(MockClient((request) async{
    expect(request.method,'GET');
    expect(request.url.path,'/api/v1/applications/${id(99)}/comments');
    expect(request.headers['authorization'],'Bearer fixture');
    expect(request.url.queryParameters['limit'],'50');
    final before=request.url.queryParameters['before'];
    if(before==null)return response(firstPage());
    expect(before,id(2));
    return response({'items':[row(1)],'nextBefore':null});
  }));
  final page=await repo.load();
  final all=await repo.more(page);
  expect(all.items.length,51);
  expect(all.items.last.body,'Correction 1');
  expect(all.items.last.authoredByMe,isTrue);
  expect(all.nextBefore,isNull);
 });
 test('invalid application scope is rejected without network access',() async{
  final repo=repository(MockClient((_) async=>throw StateError('unexpected network call')),applicationId:'../foreign');
  await expectLater(repo.load(),throwsArgumentError);
 });
 test('internal comments and malformed or non-progressing pages fail closed',(){
  expect(()=>KycCommentPage.fromJson({'items':[row(1)..['visibility']='internal'],'nextBefore':null}),throwsFormatException);
  expect(()=>KycCommentPage.fromJson({'items':[row(1),row(1)],'nextBefore':null}),throwsFormatException);
  expect(()=>KycCommentPage.fromJson({'items':[row(2)],'nextBefore':null},before:id(2)),throwsFormatException);
  expect(()=>KycCommentPage.fromJson({'items':[row(1)],'nextBefore':id(1)}),throwsFormatException);
  expect(()=>KycCommentPage.fromJson({'items':[row(1)..['authoredByMe']='false'],'nextBefore':null}),throwsFormatException);
  expect(()=>KycCommentPage.fromJson({'items':[row(1)..['createdAt']='invalid'],'nextBefore':null}),throwsFormatException);
 });
 test('late comment response cannot cross a retired session',() async{
  final started=Completer<void>(),pending=Completer<http.Response>();
  var current=true;
  final repo=repository(MockClient((_) {started.complete();return pending.future;}),current:()=>current);
  final result=repo.load();
  final checked=expectLater(result,throwsA(isA<SessionRevoked>()));
  await started.future;
  current=false;
  pending.complete(response({'items':[row(1)],'nextBefore':null}));
  await checked;
 });
 test('ownership denial on next page clears previously loaded comments',() async{
  final repo=repository(MockClient((request) async=>request.url.queryParameters['before']==null?
    response(firstPage()):http.Response('{"code":"not_found"}',404)));
  final bloc=ReadBloc<KycCommentPage>(repo.load,loadMore:repo.more);
  addTearDown(bloc.close);
  final ready=bloc.stream.firstWhere((s)=>s is ReadReady<KycCommentPage>);
  bloc.add(const ReadRequested());
  await ready;
  final denied=bloc.stream.firstWhere((s)=>s is ReadFailed<KycCommentPage>);
  bloc.add(const ReadMoreRequested());
  expect(await denied,isA<ReadFailed<KycCommentPage>>());
 });
}
