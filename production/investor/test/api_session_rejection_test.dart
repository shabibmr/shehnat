import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shehnat_investor/api/api_client.dart';

void main() {
  test('definitive account denial invalidates but ordinary permission denial does not', () async {
    for (final item in [(401, 'invalid_token', true), (403, 'account_not_active', true), (403, 'forbidden', false), (503, 'unavailable', false), (503, 'authentication_unavailable', false)]) {
      var rejected = false;
      final client = ApiClient(baseUrl: 'https://example.invalid',
        tokenProvider: () async => 'test-token',
        onSessionRejected: () => rejected = true,
        httpClient: MockClient((request) async {
          expect(request.headers['authorization'], 'Bearer test-token');
          return http.Response('{"code":"${item.$2}"}', item.$1);
        }));
      await expectLater(client.getJson('/api/v1/me'), throwsA(isA<ApiException>()));
      expect(rejected, item.$3);
    }
  });
}
