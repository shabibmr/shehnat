import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shehnat_deal_broker/core/data/api_client.dart';
import 'package:shehnat_deal_broker/core/domain/session_repository.dart';
import 'package:shehnat_deal_broker/features/access/data/broker_access_repository.dart';
import 'package:shehnat_deal_broker/features/access/data/logout_recovery.dart';
void main(){
  test('401 locks client and emits denial once',()async{
    var count=0;
    final api=BrokerApiClient('https://example.test',SessionLease(()async=>'synthetic'),
      MockClient((_)async=>http.Response('{"code":"invalid_token"}',401)),onUnauthorized:()=>count++);
    await expectLater(api.get('/api/v1/me'),throwsA(isA<ApiFailure>()));
    await expectLater(api.get('/api/v1/me'),throwsA(isA<ApiFailure>()));
    expect(count,1);
  });
  test('inactive existing account cannot register again',()async{
    final api=BrokerApiClient('https://example.test',SessionLease(()async=>'synthetic'),MockClient((r)async=>
      r.url.path.endsWith('registration-eligibility')?http.Response('{"eligible":false}',200):
        http.Response('{"code":"account_not_active"}',403)));
    addTearDown(api.invalidate);
    expect(await resolveAccountAccess(api),AccountAccess.locked);
  });
  test('failed provider sign out preserves marker for restart',()async{
    var marker=false;String? uid='synthetic';var fail=true;
    LogoutRecovery recovery()=>LogoutRecovery(readMarker:()async=>marker,
      writeMarker:()async{marker=true;},clearMarker:()async{marker=false;},
      signOutProvider:()async{if(fail)throw StateError('offline');uid=null;},currentIdentity:()=>uid);
    await expectLater(recovery().signOut(),throwsStateError);
    expect(marker,isTrue);
    fail=false;expect(await recovery().recoverIfPending(),isTrue);
    expect(marker,isFalse);expect(uid,isNull);
  });
}
