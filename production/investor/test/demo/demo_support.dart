import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/demo/demo_backend.dart';
import 'package:shehnat_investor/demo/demo_engine.dart';

/// An engine, its backend and the app's own API client on a manual clock.
class DemoHarness {
  DemoHarness() : engine = DemoEngine.fresh(start, seed: 42);
  static final start = DateTime.utc(2027, 1, 10, 9);
  DateTime now = start;
  DemoEngine engine;
  late final backend = DemoBackend(() => engine, clock: () => now);
  late final api = InvestorApi(
    ApiClient(
      baseUrl: 'https://demo.invalid',
      token: 'demo',
      httpClient: backend,
    ),
  );

  DemoChanges pass(Duration time) {
    now = now.add(time);
    return engine.advance(now);
  }

  Future<Map<String, dynamic>> post(
    String path,
    Map<String, dynamic> body,
    String key,
  ) async {
    final response = await backend.post(
      Uri.parse('https://demo.invalid$path'),
      headers: {'Idempotency-Key': key},
      body: jsonEncode(body),
    );
    return {
      'http': response.statusCode,
      ...jsonDecode(response.body) as Map<String, dynamic>,
    };
  }

  Future<http.Response> get(String path) =>
      backend.get(Uri.parse('https://demo.invalid$path'));
}
