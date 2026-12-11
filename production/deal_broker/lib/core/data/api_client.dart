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

  Future<Map<String, dynamic>> get(String path) => _request('GET', path);

  Future<Map<String, dynamic>> post(String path, Map<String, dynamic> body, {String? idempotencyKey}) =>
      _request('POST', path, body: body, idempotencyKey: idempotencyKey);
  Future<Map<String, dynamic>> put(String path, Map<String, dynamic> body) =>
      _request('PUT', path, body: body);
  Future<Map<String, dynamic>> patch(String path, Map<String, dynamic> body) =>
      _request('PATCH', path, body: body);

  Future<Map<String, dynamic>> _request(String method, String path,
      {Map<String, dynamic>? body, String? idempotencyKey}) async {
    _check();
    final relative = Uri.parse(path);
    final resolved = origin.resolveUri(relative);
    if (!path.startsWith('/api/v1/') || relative.hasAuthority ||
        relative.hasScheme || relative.hasFragment ||
        resolved.origin != origin.origin ||
        !resolved.path.startsWith('/api/v1/') ||
        resolved.path.startsWith('/api/v1/staff/') ||
        relative.pathSegments.any((s) => s.contains('/') || s.contains('\\\\')) ||
        relative.pathSegments.any((s) => s == '..' || s == '.')) {
      throw const FormatException('Invalid API path');
    }
    final token = await session.credential().timeout(const Duration(seconds: 20));
    _check();
    if (token.trim().isEmpty) throw const ApiFailure(401, 'missing_credential');
    if (idempotencyKey != null && !RegExp(r'^[A-Za-z0-9_.:-]{1,100}
      ..followRedirects = false
      ..headers.addAll({'Accept': 'application/json', 'Authorization': 'Bearer $token'});
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }
    if (idempotencyKey != null) request.headers['Idempotency-Key'] = idempotencyKey;
    final streamed = await transport.send(request).timeout(const Duration(seconds: 20));
    _check();
    final response = await http.Response.fromStream(streamed).timeout(const Duration(seconds: 20));
    _check();
    if (response.statusCode < 200 || response.statusCode >= 300) {
      if (response.statusCode == 401) invalidate();
      var code = 'request_failed';
      try {
        final error = jsonDecode(response.body);
        if (error is Map && error['code'] is String &&
            RegExp(r'^[a-z0-9_]{1,100}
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
).hasMatch(idempotencyKey)) {
      throw const FormatException('Invalid idempotency key');
    }
    final request = http.Request(method, resolved)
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
).hasMatch(error['code'] as String)) {
          code = error['code'] as String;
        }
      } on FormatException { /* Do not expose response bodies. */ }
      throw ApiFailure(response.statusCode, code);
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
).hasMatch(idempotencyKey)) {
      throw const FormatException('Invalid idempotency key');
    }
    final request = http.Request(method, resolved)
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
