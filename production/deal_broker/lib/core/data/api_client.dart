import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config.dart';
import '../domain/session_repository.dart';

class ApiFailure implements Exception {
  const ApiFailure(this.status, this.code);
  final int status;
  final String code;
}

class BrokerApiClient {
  BrokerApiClient(String origin, this.session, this.transport)
      : origin = AppConfig.parseOrigin(origin);
  final Uri origin;
  final SessionRepository session;
  final http.Client transport;
  bool _closed = false;

  void invalidate() {
    if (_closed) return;
    _closed = true;
    transport.close();
  }

  void _check() {
    if (_closed || !session.isCurrent) {
      throw const ApiFailure(401, 'session_changed');
    }
  }

  Future<Map<String, dynamic>> get(String path) async {
    _check();
    final relative = Uri.parse(path);
    final resolved = origin.resolveUri(relative);
    if (!path.startsWith('/api/v1/') || relative.hasAuthority ||
        relative.hasScheme || relative.hasFragment ||
        resolved.origin != origin.origin ||
        !resolved.path.startsWith('/api/v1/') ||
        relative.pathSegments.any((s) => s == '..' || s == '.')) {
      throw const FormatException('Invalid API path');
    }
    final token = await session.credential().timeout(const Duration(seconds: 20));
    _check();
    if (token.trim().isEmpty) throw const ApiFailure(401, 'missing_credential');
    final request = http.Request('GET', resolved)
      ..followRedirects = false
      ..headers.addAll({'Accept': 'application/json', 'Authorization': 'Bearer $token'});
    final streamed = await transport.send(request).timeout(const Duration(seconds: 20));
    _check();
    final response = await http.Response.fromStream(streamed).timeout(const Duration(seconds: 20));
    _check();
    if (response.statusCode < 200 || response.statusCode >= 300) {
      if (response.statusCode == 401) invalidate();
      throw ApiFailure(response.statusCode, 'request_failed');
    }
    final Object? value;
    try {
      value = jsonDecode(response.body);
    } on FormatException {
      throw ApiFailure(response.statusCode, 'invalid_response');
    }
    if (value is! Map<String, dynamic>) {
      throw ApiFailure(response.statusCode, 'invalid_response');
    }
    return value;
  }
}
