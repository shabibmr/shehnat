import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shehnat_deal_broker/core/data/api_client.dart';
import 'package:shehnat_deal_broker/core/domain/session_repository.dart';

void main() {
  test('401 invalidates transport and subsequent requests cannot use token', () async {
    var sends = 0;
    final lease = SessionLease(() async => 'synthetic-only');
    final api = BrokerApiClient('https://example.test', lease, MockClient((request) async {
      sends++;
      return http.Response('{}',401);
    }));
    addTearDown(api.invalidate);
    await expectLater(api.get('/api/v1/me'), throwsA(isA<ApiFailure>()));
    await expectLater(api.get('/api/v1/me/wallet'), throwsA(isA<ApiFailure>()));
    expect(sends,1);
  });
  test('redirect is not followed with bearer credentials', () async {
    var sends = 0;
    final api = BrokerApiClient('https://example.test',SessionLease(() async=>'synthetic-only'),
      MockClient((request) async {
        sends++;
        expect(request.followRedirects,isFalse);
        expect(request.url.host,'example.test');
        return http.Response('{}',302,headers:{'location':'https://foreign.test'});
      }));
    addTearDown(api.invalidate);
    await expectLater(api.get('/api/v1/me'),throwsA(isA<ApiFailure>()));
    expect(sends,1);
  });
  test('empty credential never reaches transport', () async {
    final api = BrokerApiClient('https://example.test',SessionLease(() async=>'  '),
      MockClient((_) async=>throw StateError('Unexpected send')));
    addTearDown(api.invalidate);
    await expectLater(api.get('/api/v1/me'),throwsA(isA<ApiFailure>()));
  });
  test('invalid JSON and non-object JSON are rejected', () async {
    for(final body in ['[]','null','malformed','42']){
      final api=BrokerApiClient('https://example.test',SessionLease(() async=>'synthetic-only'),
        MockClient((_) async=>http.Response(body,200)));
      try{await expectLater(api.get('/api/v1/me'),throwsA(isA<ApiFailure>()));}
      finally{api.invalidate();}
    }
  });
  test('revoked old identity cannot reveal delayed data to new identity', () async {
    final gate=Completer<http.Response>(),sent=Completer<void>();
    final oldLease=SessionLease(() async=>'synthetic-old');
    final old=BrokerApiClient('https://example.test',oldLease,MockClient((_) {
      sent.complete();return gate.future;
    }));
    final next=BrokerApiClient('https://example.test',SessionLease(() async=>'synthetic-new'),
      MockClient((_) async=>http.Response('{"scope":"new"}',200)));
    addTearDown(old.invalidate);addTearDown(next.invalidate);
    final stale=old.get('/api/v1/me');
    final rejected=expectLater(stale,throwsA(isA<ApiFailure>()));
    await sent.future;
    oldLease.revoke();
    expect(await next.get('/api/v1/me'),{'scope':'new'});
    gate.complete(http.Response('{"scope":"old"}',200));
    await rejected;
  });
}
