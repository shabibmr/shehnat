import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shehnat_investor/api/api_client.dart';

void main() {
  test('sends the bearer token and reads a JSON object', () async {
    final client = ApiClient(
      baseUrl: 'http://localhost:8080',
      token: 'abc',
      httpClient: MockClient((request) async {
        expect(request.headers['Authorization'], 'Bearer abc');
        return http.Response(
          '{"currency":"USD","walletBalanceCents":"100"}',
          200,
        );
      }),
    );
    final body = await client.getJson('/api/v1/me/wallet');
    expect(body['walletBalanceCents'], '100');
    client.close();
  });

  test('raises the server error code', () async {
    final client = ApiClient(
      baseUrl: 'http://localhost:8080/',
      httpClient: MockClient((request) async {
        expect(request.url.path, '/api/v1/listings');
        return http.Response(
          '{"code":"investor_required","requestId":"req-1"}',
          403,
        );
      }),
    );
    await expectLater(
      client.getJson('/api/v1/listings'),
      throwsA(
        isA<ApiException>()
            .having((error) => error.status, 'status', 403)
            .having((error) => error.code, 'code', 'investor_required')
            .having((error) => error.requestId, 'requestId', 'req-1'),
      ),
    );
    client.close();
  });

  test('contribution posts cents and an idempotency key', () async {
    final api = InvestorApi(
      ApiClient(
        baseUrl: 'http://localhost:8080',
        token: 'abc',
        httpClient: MockClient((request) async {
          expect(request.method, 'POST');
          expect(request.headers['Idempotency-Key'], 'key-1');
          expect(request.body, '{"amountCents":"5000"}');
          return http.Response('{"ok":true}', 200);
        }),
      ),
    );
    final body = await api.contribute(
      'listing-1',
      '5000',
      idempotencyKey: 'key-1',
    );
    expect(body['ok'], isTrue);
  });
}
