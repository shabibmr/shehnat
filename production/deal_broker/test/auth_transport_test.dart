import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shehnat_deal_broker/core/data/api_client.dart';
import 'package:shehnat_deal_broker/core/domain/session_repository.dart';

void main() {
  test('writes send exact JSON and idempotency key', () async {
    final lease = SessionLease(() async => 'test-token');
    final api = BrokerApiClient('https://example.test', lease, MockClient((r) async {
      expect(r.method, 'POST');
      expect(r.headers['authorization'], 'Bearer test-token');
      expect(r.headers['idempotency-key'], 'retry-1');
      expect(jsonDecode(r.body), {'amountCents': '100'});
      return http.Response('{}', 200);
    }));
    await api.post('/api/v1/me/withdrawals', {'amountCents': '100'},
        idempotencyKey: 'retry-1');
    api.invalidate();
  });

  test('provider identity change rejects a delayed response', () async {
    var sameIdentity = true;
    final lease = SessionLease(() async => 'test-token',
        isIdentityCurrent: () => sameIdentity);
    var requests = 0;
    final api = BrokerApiClient('https://example.test', lease, MockClient((_) async {
      requests++;
      sameIdentity = false;
      return http.Response('{}', 200);
    }));
    addTearDown(api.invalidate);
    await expectLater(api.get('/api/v1/me'), throwsA(isA<ApiFailure>()));
    await expectLater(api.get('/api/v1/me'), throwsA(isA<ApiFailure>()));
    // Observed identity changes permanently revoke the old lease, even if
    // the original account later returns.
    sameIdentity = true;
    await expectLater(api.get('/api/v1/me'), throwsA(isA<ApiFailure>()));
    expect(lease.isCurrent, isFalse);
    expect(requests, 1);
  });

  test('staff route and revoked session never dispatch', () async {
    final lease = SessionLease(() async => 'token');
    final api = BrokerApiClient('https://example.test', lease, MockClient((_) async {
      fail('Request must not dispatch');
    }));
    await expectLater(api.get('/api/v1/staff/settings'), throwsFormatException);
    lease.revoke();
    await expectLater(api.get('/api/v1/me'), throwsA(isA<ApiFailure>()));
    api.invalidate();
  });
}
