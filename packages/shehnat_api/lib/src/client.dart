import 'dart:convert';

import 'package:http/http.dart' as http;

/// An error the API returned, such as 409 `insufficient_funds`.
class ApiException implements Exception {
  ApiException(this.status, this.message);
  final int status;
  final String message;

  @override
  String toString() => 'ApiException($status): $message';
}

/// Thin JSON client. Sends the signed-in token as a Bearer header.
/// Request amounts are dollars (`amount_usd`); response amounts are cents.
class ShehnatApi {
  ShehnatApi(this.baseUrl, {http.Client? client}) : _http = client ?? http.Client();

  final Uri baseUrl;
  final http.Client _http;
  String? token;

  Future<dynamic> get(String path) => _send('GET', path);
  Future<dynamic> post(String path, [Object? body]) => _send('POST', path, body);
  Future<dynamic> put(String path, [Object? body]) => _send('PUT', path, body);
  Future<dynamic> patch(String path, [Object? body]) => _send('PATCH', path, body);

  Future<dynamic> _send(String method, String path, [Object? body]) async {
    final req = http.Request(method, baseUrl.resolve(path.replaceFirst(RegExp('^/'), '')));
    req.headers['Accept'] = 'application/json';
    if (token != null) req.headers['Authorization'] = 'Bearer $token';
    if (body != null) {
      req.headers['Content-Type'] = 'application/json';
      req.body = jsonEncode(body);
    }
    final res = await http.Response.fromStream(await _http.send(req));
    final data = res.body.isEmpty ? null : jsonDecode(res.body);
    if (res.statusCode >= 400) {
      final msg = data is Map && data['error'] != null ? '${data['error']}' : res.reasonPhrase ?? 'error';
      throw ApiException(res.statusCode, msg);
    }
    return data;
  }
}
