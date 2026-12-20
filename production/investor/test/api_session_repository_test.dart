import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/authentication/data/repositories/api_session_repository.dart';
import 'package:shehnat_investor/session/token_store.dart';
import 'package:shehnat_investor/features/authentication/domain/repositories/session_repository.dart';

void main() {
  late MemoryTokenStore store;
  late int calls;

  setUp(() {
    store = MemoryTokenStore();
    calls = 0;
  });

  ApiSessionRepository repository(int status, Map<String, dynamic> body) {
    final client = MockClient((request) async {
      calls++;
      expect(request.url.path, '/api/v1/me');
      expect(request.headers['Authorization'], 'Bearer test-token');
      return http.Response(jsonEncode(body), status);
    });
    addTearDown(client.close);
    return ApiSessionRepository(
      baseUrl: 'https://example.test',
      tokenStore: store,
      httpClient: client,
    );
  }

  const customer = {
    'id': 'account-1',
    'accountType': 'customer',
    'partyId': 'party-1',
    'permissions': ['profile.own'],
  };

  test('empty restore makes no API request', () async {
    expect(await repository(200, customer).restore(), isNull);
    expect(calls, 0);
  });

  test('valid credential is verified before persistence', () async {
    final account = await repository(200, customer).authenticate(' test-token ');
    expect(account.accountId, 'account-1');
    expect(store.value, 'test-token');
    expect(calls, 1);
  });

  test('invalid credential is not persisted', () async {
    await expectLater(
      repository(401, {'code': 'invalid_token'}).authenticate('test-token'),
      throwsA(isA<ApiException>()),
    );
    expect(store.value, isNull);
  });

  test('staff account cannot become an investor session', () async {
    await expectLater(
      repository(200, {...customer, 'accountType': 'staff'})
          .authenticate('test-token'),
      throwsA(isA<ApiException>()),
    );
    expect(store.value, isNull);
  });

  test('expired restored credential is cleared', () async {
    store.value = 'test-token';
    expect(await repository(401, {'code': 'invalid_token'}).restore(), isNull);
    expect(store.value, isNull);
  });

  test('inactive account cannot restore', () async {
    store.value = 'test-token';
    expect(await repository(403, {'code': 'account_not_active'}).restore(), isNull);
    expect(store.value, isNull);
  });

  test('transient server failure preserves stored credential', () async {
    store.value = 'test-token';
    await expectLater(
      repository(503, {'code': 'unavailable'}).restore(),
      throwsA(isA<TransientSessionRestoreFailure>()),
    );
    expect(store.value, 'test-token');
  });

  test('restore does not classify rate limits or malformed responses as transient', () async {
    store.value = 'test-token';
    await expectLater(
      repository(429, {'code': 'rate_limited'}).restore(),
      throwsA(isA<ApiException>()),
    );
    await expectLater(
      repository(200, {'id': 'account-1'}).restore(),
      throwsA(isA<FormatException>()),
    );
    expect(store.value, 'test-token');
  });

  test('malformed success response cannot authenticate', () async {
    await expectLater(
      repository(200, {'id': 'account-1'}).authenticate('test-token'),
      throwsA(isA<FormatException>()),
    );
    expect(store.value, isNull);
  });

  test('logout clears credential without a network request', () async {
    store.value = 'test-token';
    await repository(200, customer).signOut();
    expect(store.value, isNull);
    expect(calls, 0);
  });
}
