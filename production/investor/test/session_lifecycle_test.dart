import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/api/api_session_scope.dart';
import 'package:shehnat_investor/features/authentication/domain/repositories/session_repository.dart';

void main(){
  test('definitive server rejection immediately retires established client and late money receipt', () async {
    var rejections = 0, calls = 0;
    final dispatched = Completer<void>();
    final receipt = Completer<http.Response>();
    final client = ApiClient(baseUrl: 'https://test.invalid', token: 'old',
      onSessionRejected: () => rejections++,
      httpClient: MockClient((request) async {
        calls++;
        if (request.method == 'POST') {
          expect(request.headers['idempotency-key'], 'durable-key');
          dispatched.complete();
          return receipt.future;
        }
        return http.Response('{"code":"account_not_active"}', 403);
      }));
    addTearDown(client.close);
    final pending = expectLater(
      InvestorApi(client).contribute('listing', '100', idempotencyKey: 'durable-key'),
      throwsA(isA<SessionRevoked>()));
    await dispatched.future;
    await expectLater(client.getJson('/api/v1/me'),
      throwsA(isA<ApiException>().having((e) => e.code, 'code', 'account_not_active')));
    await expectLater(client.getJson('/api/v1/me/wallet'), throwsA(isA<SessionRevoked>()));
    receipt.complete(http.Response('{"contributionId":"c","journalId":"j","replayed":false}', 200));
    await pending;
    expect(calls, 2);
    expect(rejections, 1);
  });

  test('bootstrap denial does not prevent verified registration eligibility lookup', () async {
    final client = ApiClient(baseUrl: 'https://test.invalid', token: 'verified',
      httpClient: MockClient((request) async => request.url.path.endsWith('eligibility')
        ? http.Response('{"eligible":true}', 200)
        : http.Response('{"code":"account_not_active"}', 403)));
    addTearDown(client.close);
    await expectLater(client.getJson('/api/v1/me'), throwsA(isA<ApiException>()));
    expect(await client.getJson('/api/v1/auth/registration-eligibility'), {'eligible':true});
  });

  test('timed-out acquisition cannot revoke a later successful request', () async {
    var calls=0, rejects=0, reads=0;
    final stale=Completer<String>();
    final client=ApiClient(baseUrl:'https://test.invalid',
      credentialTimeout:const Duration(milliseconds:20),
      tokenProvider:(){calls++;return calls==1?stale.future:Future.value('fresh');},
      onSessionRejected:()=>rejects++,
      httpClient:MockClient((r)async{
        reads++;
        expect(r.headers['authorization'],'Bearer fresh');
        return http.Response('{}',200);
      }));
    await expectLater(client.getJson('/api/v1/me'),throwsA(isA<TimeoutException>()));
    await client.getJson('/api/v1/me');
    stale.completeError(const SessionRevoked());
    await Future<void>.delayed(Duration.zero);
    expect(rejects,0);expect(reads,1);expect(calls,2);
  });
  test('retired scope rejects requests even with injected transport',() async{
    var calls=0;
    final scope=ApiSessionScope(baseUrl:'https://test.invalid',token:'old',
      createClient:(_)=>ApiClient(baseUrl:'https://test.invalid',token:'old',httpClient:MockClient((_)async{
        calls++;return http.Response('{}',200);
      })));
    scope.close();
    await expectLater(scope.api.me(),throwsA(isA<SessionRevoked>()));
    expect(calls,0);
  });
  test('identity change during credential acquisition prevents financial dispatch',() async{
    var current=true;
    var calls=0;
    final token=Completer<String>();
    final client=ApiClient(baseUrl:'https://test.invalid',tokenProvider:()=>token.future,httpClient:MockClient((_)async{
      calls++;return http.Response('{}',200);
    }))..bindSessionGuard(()=>current);
    final result=expectLater(InvestorApi(client).contribute('listing','100',idempotencyKey:'durable-key'),throwsA(isA<SessionRevoked>()));
    current=false;token.complete('old-token');await result;
    expect(calls,0);
  });
  test('retired response cannot publish data or invalidate replacement session',()async{
    var current=true;
    var rejections=0;
    final dispatched=Completer<void>();
    final response=Completer<http.Response>();
    final client=ApiClient(baseUrl:'https://test.invalid',token:'old',onSessionRejected:()=>rejections++,httpClient:MockClient((_)async{
      dispatched.complete();return response.future;
    }))..bindSessionGuard(()=>current);
    final result=expectLater(client.getJson('/api/v1/me/wallet'),throwsA(isA<SessionRevoked>()));
    await dispatched.future;current=false;response.complete(http.Response('{"code":"invalid_token"}',401));await result;
    expect(rejections,0);
  });
  test('late equity response cannot cross an identity generation',() async {
    var current=true;
    var rejected=0;
    final dispatched=Completer<void>();
    final response=Completer<http.Response>();
    final client=ApiClient(baseUrl:'https://test.invalid',token:'old',onSessionRejected:()=>rejected++,httpClient:MockClient((r) async {
      expect(r.url.path,'/api/v1/me/equity/treasury');
      dispatched.complete();return response.future;
    }))..bindSessionGuard(()=>current);
    final result=expectLater(InvestorApi(client).equityStatement(),throwsA(isA<SessionRevoked>()));
    await dispatched.future;current=false;
    response.complete(http.Response('{"items":[{"id":"private-old-row"}]}',200));
    await result;expect(rejected,0);client.close();
  });
  test('late successful money receipt after scope close is uncertain, not HTTP rejection',()async{
    final dispatched=Completer<void>();
    final response=Completer<http.Response>();
    final client=ApiClient(baseUrl:'https://test.invalid',token:'old',httpClient:MockClient((_)async{
      dispatched.complete();return response.future;
    }));
    final result=expectLater(InvestorApi(client).contribute('listing','100',idempotencyKey:'durable-key'),throwsA(isA<SessionRevoked>()));
    await dispatched.future;client.close();response.complete(http.Response('{"contributionId":"c","journalId":"j","replayed":false}',200));await result;
  });
  test('concurrent requests share credential acquisition but not later requests',()async{
    var refreshes=0;
    var calls=0;
    final first=Completer<String>();
    final client=ApiClient(baseUrl:'https://test.invalid',tokenProvider:(){
      refreshes++;return refreshes==1?first.future:Future.value('fresh');
    },httpClient:MockClient((r)async{
      expect(r.headers['authorization'],'Bearer fresh');calls++;return http.Response('{}',200);
    }));
    final a=client.getJson('/api/v1/me');
    final b=client.getJson('/api/v1/me/party');
    expect(refreshes,1);first.complete('fresh');await Future.wait([a,b]);
    expect(calls,2);await client.getJson('/api/v1/me');expect(refreshes,2);
  });
  test('transient credential failure does not poison future acquisition',()async{
    var attempts=0;
    final client=ApiClient(baseUrl:'https://test.invalid',tokenProvider:()async{
      if(++attempts==1)throw StateError('temporary');
      return 'fresh';
    },httpClient:MockClient((_)async=>http.Response('{}',200)));
    await expectLater(client.getJson('/api/v1/me'),throwsStateError);
    await client.getJson('/api/v1/me');expect(attempts,2);
  });
}
