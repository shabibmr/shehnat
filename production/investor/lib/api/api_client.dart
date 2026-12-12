import 'dart:convert';
import 'package:shehnat_investor/features/authentication/domain/repositories/session_repository.dart';

import 'package:http/http.dart' as http;

class ApiException implements Exception {
  ApiException(this.status, this.code, {this.requestId});

  final int status;
  final String code;
  final String? requestId;

  @override
  String toString() => 'ApiException($status, $code)';
}

/// Never display arbitrary server messages, tokens or unvalidated reference text.
String safeSupportReference(Object error) {
  final ref=error is ApiException?error.requestId:null;
  return ref!=null&&RegExp(r'^[A-Za-z0-9_.:-]{1,100}
  ApiClient({required this.baseUrl, this.token, this.tokenProvider, this.onSessionRejected, this.credentialTimeout = const Duration(seconds: 20), http.Client? httpClient})
    : _http = httpClient ?? http.Client(),
      _ownsClient = httpClient == null;

  final String baseUrl;
  final String? token;
  final Future<String> Function()? tokenProvider;
  final void Function()? onSessionRejected;
  final Duration credentialTimeout;
  final http.Client _http;
  final bool _ownsClient;
  bool _closed = false;
  bool Function()? _sessionIsCurrent;
  Future<String>? _credentialInFlight;

  void bindSessionGuard(bool Function() isCurrent) {
    if (_closed || _sessionIsCurrent != null) {
      throw StateError('API scope already bound or closed');
    }
    _sessionIsCurrent = isCurrent;
  }

  void _checkCurrent() {
    // Local lifecycle failure is not a definitive HTTP rejection. An in-flight
    // money command may have committed; preserve durable replay intent.
    if (_closed || _sessionIsCurrent?.call() == false) {
      throw const SessionRevoked();
    }
  }

  Future<String?> _credential() async {
    _checkCurrent();
    final provider = tokenProvider;
    if (provider == null) return token;
    final pending = _credentialInFlight ??= Future<String>.sync(provider).timeout(credentialTimeout);
    try {
      final value = await pending;
      _checkCurrent();
      if (value.trim().isEmpty) throw const SessionRevoked();
      return value;
    } on SessionRevoked {
      if (!_closed && _sessionIsCurrent?.call() != false && identical(_credentialInFlight,pending)) {
        onSessionRejected?.call();
      }
      rethrow;
    } finally {
      if (identical(_credentialInFlight, pending)) _credentialInFlight = null;
    }
  }

  Future<Map<String, String>> _headers({String? idempotencyKey}) async {
    final credential = await _credential();
    _checkCurrent();
    final bearer = (credential != null && credential.isNotEmpty)
        ? 'Bearer $credential'
        : null;
    return {
      'Accept': 'application/json',
      'Content-Type': 'application/json',
      'Authorization': ?bearer,
      'Idempotency-Key': ?idempotencyKey,
    };
  }

  Future<Map<String, dynamic>> getJson(String path) async {
    final headers = await _headers();
    _checkCurrent();
    final response = await _http
        .get(_uri(path), headers: headers)
        .timeout(const Duration(seconds: 20));
    _checkCurrent();
    return _decode(response);
  }

  Future<Map<String, dynamic>> sendJson(
    String method,
    String path,
    Map<String, dynamic> body, {
    String? idempotencyKey,
  }) async {
    final headers = await _headers(idempotencyKey: idempotencyKey);
    _checkCurrent();
    final response = await _http
        .send(
          http.Request(method, _uri(path))
            ..headers.addAll(headers)
            ..body = jsonEncode(body),
        )
        .timeout(const Duration(seconds: 20));
    final streamed = await http.Response.fromStream(response)
        .timeout(const Duration(seconds: 20));
    _checkCurrent();
    return _decode(streamed);
  }

  Uri _uri(String path) {
    final root = baseUrl.endsWith('/')
        ? baseUrl.substring(0, baseUrl.length - 1)
        : baseUrl;
    return Uri.parse('$root$path');
  }

  Map<String, dynamic> _decode(http.Response response) {
    final text = response.body;
    Object? decoded;
    if (text.isNotEmpty) {
      try {
        decoded = jsonDecode(text);
      } on FormatException {
        decoded = null;
      }
    }
    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is Map) {
        return decoded.map((key, value) => MapEntry(key.toString(), value));
      }
      throw ApiException(response.statusCode, 'invalid_response');
    }
    final body = decoded is Map ? decoded : const <String, dynamic>{};
    final code = body['code'];
    if (response.statusCode == 401 ||
        (response.statusCode == 403 && code == 'account_not_active')) {
      onSessionRejected?.call();
    }
    throw ApiException(
      response.statusCode,
      code is String ? code : 'request_failed',
      requestId: body['requestId']?.toString(),
    );
  }

  void close() {
    if (_closed) return;
    _closed = true;
    if (_ownsClient) _http.close();
  }
}

/// Calls that exist on the server today. Proposed routes stay in [investorEndpoints].
class InvestorApi {
  InvestorApi(this._client);

  final ApiClient _client;
  String get baseUrl => _client.baseUrl;

  Future<Map<String, dynamic>> listingDetail(String id) =>
      _client.getJson('/api/v1/listings/$id');
  String _pagePath(String path, int offset) => offset == 0
      ? path
      : Uri(path: path, queryParameters: {'offset': '$offset', 'limit': '100'}).toString();

  Future<Map<String, dynamic>> portfolio({int offset = 0}) =>
      _client.getJson(_pagePath('/api/v1/me/portfolio', offset));
  Future<Map<String, dynamic>> holding(String id, {int offset = 0,String? versionId}) {
    final path='/api/v1/me/portfolio/${Uri.encodeComponent(id)}';
    if(versionId==null)return _client.getJson(_pagePath(path,offset));
    return _client.getJson(Uri(path:path,queryParameters:{
      'versionId':versionId,if(offset!=0)'offset':'$offset',if(offset!=0)'limit':'100',
    }).toString());
  }
  Future<Map<String, dynamic>> progress(String id) =>
      _client.getJson('/api/v1/listings/$id/progress');
  Future<Map<String, dynamic>> postedReturns({int offset = 0}) =>
      _client.getJson(_pagePath('/api/v1/me/returns', offset));

  Future<Map<String, dynamic>> countries() =>
      _client.getJson('/api/v1/meta/countries');

  Future<Map<String, dynamic>> categories() =>
      _client.getJson('/api/v1/meta/categories');

  Future<Map<String, dynamic>> listingOptions() =>
      _client.getJson('/api/v1/meta/listing-options');

  Future<Map<String, dynamic>> register({
    required String firstName,
    required String displayName,
  }) {
    return _client.sendJson('POST', '/api/v1/auth/register', {
      'firstName': firstName,
      'displayName': displayName,
    });
  }

  Future<Map<String, dynamic>> me() => _client.getJson('/api/v1/me');

  Future<Map<String, dynamic>> party() => _client.getJson('/api/v1/me/party');

  Future<Map<String, dynamic>> updateDisplayName({
    required String displayName,
    required int version,
  }) {
    return _client.sendJson('PATCH', '/api/v1/me/party', {
      'displayName': displayName,
      'version': version,
    });
  }

  Future<Map<String, dynamic>> recoverKycEvidence() => _client.getJson('/api/v1/me/kyc/evidence');

  Future<Map<String, dynamic>> kycProfile() => _client.getJson('/api/v1/me/kyc/profile');

  Future<Map<String, dynamic>> legalDocuments() =>
      _client.getJson('/api/v1/me/kyc/legal-documents');

  Future<Map<String, dynamic>> applications() =>
      _client.getJson('/api/v1/me/applications');

  Future<Map<String, dynamic>> createApplication(String applicationType) {
    return _client.sendJson('POST', '/api/v1/me/applications', {
      'applicationType': applicationType,
    });
  }

  Future<Map<String, dynamic>> submitKyc(
    String applicationId,
    Map<String, dynamic> body,
  ) {
    return _client.sendJson(
      'POST',
      '/api/v1/me/applications/$applicationId/submit',
      body,
    );
  }

  Future<Map<String, dynamic>> documents() =>
      _client.getJson('/api/v1/me/documents');

  Future<Map<String, dynamic>> uploadDocument(Map<String, dynamic> body) {
    return _client.sendJson('POST', '/api/v1/me/documents', body);
  }

  Future<Map<String, dynamic>> listings() =>
      _client.getJson('/api/v1/listings');

  Future<Map<String, dynamic>> funding(String listingId) =>
      _client.getJson('/api/v1/listings/$listingId/funding');

  Future<Map<String, dynamic>> contribute(
    String listingId,
    String amountCents, {
    required String idempotencyKey,
    Map<String,dynamic>? review,
  }) {
    return _client.sendJson(
      'POST',
      '/api/v1/listings/$listingId/contributions',
      {'amountCents': amountCents, 'review': ?review},
      idempotencyKey: idempotencyKey,
    );
  }

  Future<Map<String, dynamic>> wallet() => _client.getJson('/api/v1/me/wallet');

  Future<Map<String, dynamic>> withdrawalOptions() =>
      _client.getJson('/api/v1/me/withdrawals/options');
  Future<Map<String, dynamic>> withdrawals({int offset = 0}) =>
      _client.getJson('/api/v1/me/withdrawals?offset=$offset');
  Future<Map<String, dynamic>> requestWithdrawal({
    required String bankId, required int bankVersion, required String amountCents,
    required String idempotencyKey,
  }) => _client.sendJson('POST', '/api/v1/me/withdrawals/reviewed',
      {'bankAccountId': bankId, 'bankVersion': bankVersion, 'amountCents': amountCents},
      idempotencyKey: idempotencyKey);

  Future<Map<String,dynamic>> notifications({String? before,bool unread=false}) =>
      _client.getJson(Uri(path:'/api/v1/me/notifications',
        queryParameters:{'unread':'$unread','before':?before}).toString());

  Future<Map<String,dynamic>> markNotificationRead(String id) =>
      _client.sendJson('POST','/api/v1/me/notifications/${Uri.encodeComponent(id)}/read',{});

  Future<Map<String, dynamic>> topUpHistory({int? offset}) =>
      _client.getJson(offset==null?'/api/v1/me/wallet/top-ups':
        Uri(path:'/api/v1/me/wallet/top-ups',queryParameters:{'offset':'$offset'}).toString());

  Future<Map<String, dynamic>> walletTransactions({
    int? limit,
    String? before,
    String? kind,
    String? direction,
  }) {
    final query = <String, String>{
      'limit': ?limit?.toString(),
      'before': ?before,
      'kind': ?kind,
      'direction': ?direction,
    };
    final path = query.isEmpty
        ? '/api/v1/me/wallet/transactions'
        : Uri(
            path: '/api/v1/me/wallet/transactions',
            queryParameters: query,
          ).toString();
    return _client.getJson(path);
  }
}
).hasMatch(ref)
    ? ' Support reference: $ref.' : '';
}

class ApiClient {
  ApiClient({required this.baseUrl, this.token, this.tokenProvider, this.onSessionRejected, this.credentialTimeout = const Duration(seconds: 20), http.Client? httpClient})
    : _http = httpClient ?? http.Client(),
      _ownsClient = httpClient == null;

  final String baseUrl;
  final String? token;
  final Future<String> Function()? tokenProvider;
  final void Function()? onSessionRejected;
  final Duration credentialTimeout;
  final http.Client _http;
  final bool _ownsClient;
  bool _closed = false;
  bool Function()? _sessionIsCurrent;
  Future<String>? _credentialInFlight;

  void bindSessionGuard(bool Function() isCurrent) {
    if (_closed || _sessionIsCurrent != null) {
      throw StateError('API scope already bound or closed');
    }
    _sessionIsCurrent = isCurrent;
  }

  void _checkCurrent() {
    // Local lifecycle failure is not a definitive HTTP rejection. An in-flight
    // money command may have committed; preserve durable replay intent.
    if (_closed || _sessionIsCurrent?.call() == false) {
      throw const SessionRevoked();
    }
  }

  Future<String?> _credential() async {
    _checkCurrent();
    final provider = tokenProvider;
    if (provider == null) return token;
    final pending = _credentialInFlight ??= Future<String>.sync(provider).timeout(credentialTimeout);
    try {
      final value = await pending;
      _checkCurrent();
      if (value.trim().isEmpty) throw const SessionRevoked();
      return value;
    } on SessionRevoked {
      if (!_closed && _sessionIsCurrent?.call() != false && identical(_credentialInFlight,pending)) {
        onSessionRejected?.call();
      }
      rethrow;
    } finally {
      if (identical(_credentialInFlight, pending)) _credentialInFlight = null;
    }
  }

  Future<Map<String, String>> _headers({String? idempotencyKey}) async {
    final credential = await _credential();
    _checkCurrent();
    final bearer = (credential != null && credential.isNotEmpty)
        ? 'Bearer $credential'
        : null;
    return {
      'Accept': 'application/json',
      'Content-Type': 'application/json',
      'Authorization': ?bearer,
      'Idempotency-Key': ?idempotencyKey,
    };
  }

  Future<Map<String, dynamic>> getJson(String path) async {
    final headers = await _headers();
    _checkCurrent();
    final response = await _http
        .get(_uri(path), headers: headers)
        .timeout(const Duration(seconds: 20));
    _checkCurrent();
    return _decode(response);
  }

  Future<Map<String, dynamic>> sendJson(
    String method,
    String path,
    Map<String, dynamic> body, {
    String? idempotencyKey,
  }) async {
    final headers = await _headers(idempotencyKey: idempotencyKey);
    _checkCurrent();
    final response = await _http
        .send(
          http.Request(method, _uri(path))
            ..headers.addAll(headers)
            ..body = jsonEncode(body),
        )
        .timeout(const Duration(seconds: 20));
    final streamed = await http.Response.fromStream(response)
        .timeout(const Duration(seconds: 20));
    _checkCurrent();
    return _decode(streamed);
  }

  Uri _uri(String path) {
    final root = baseUrl.endsWith('/')
        ? baseUrl.substring(0, baseUrl.length - 1)
        : baseUrl;
    return Uri.parse('$root$path');
  }

  Map<String, dynamic> _decode(http.Response response) {
    final text = response.body;
    Object? decoded;
    if (text.isNotEmpty) {
      try {
        decoded = jsonDecode(text);
      } on FormatException {
        decoded = null;
      }
    }
    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is Map) {
        return decoded.map((key, value) => MapEntry(key.toString(), value));
      }
      throw ApiException(response.statusCode, 'invalid_response');
    }
    final body = decoded is Map ? decoded : const <String, dynamic>{};
    final code = body['code'];
    if (response.statusCode == 401 ||
        (response.statusCode == 403 && code == 'account_not_active')) {
      onSessionRejected?.call();
    }
    throw ApiException(
      response.statusCode,
      code is String ? code : 'request_failed',
      requestId: body['requestId']?.toString(),
    );
  }

  void close() {
    if (_closed) return;
    _closed = true;
    if (_ownsClient) _http.close();
  }
}

/// Calls that exist on the server today. Proposed routes stay in [investorEndpoints].
class InvestorApi {
  InvestorApi(this._client);

  final ApiClient _client;
  String get baseUrl => _client.baseUrl;

  Future<Map<String, dynamic>> listingDetail(String id) =>
      _client.getJson('/api/v1/listings/$id');
  String _pagePath(String path, int offset) => offset == 0
      ? path
      : Uri(path: path, queryParameters: {'offset': '$offset', 'limit': '100'}).toString();

  Future<Map<String, dynamic>> portfolio({int offset = 0}) =>
      _client.getJson(_pagePath('/api/v1/me/portfolio', offset));
  Future<Map<String, dynamic>> holding(String id, {int offset = 0,String? versionId}) {
    final path='/api/v1/me/portfolio/${Uri.encodeComponent(id)}';
    if(versionId==null)return _client.getJson(_pagePath(path,offset));
    return _client.getJson(Uri(path:path,queryParameters:{
      'versionId':versionId,if(offset!=0)'offset':'$offset',if(offset!=0)'limit':'100',
    }).toString());
  }
  Future<Map<String, dynamic>> progress(String id) =>
      _client.getJson('/api/v1/listings/$id/progress');
  Future<Map<String, dynamic>> postedReturns({int offset = 0}) =>
      _client.getJson(_pagePath('/api/v1/me/returns', offset));

  Future<Map<String, dynamic>> countries() =>
      _client.getJson('/api/v1/meta/countries');

  Future<Map<String, dynamic>> categories() =>
      _client.getJson('/api/v1/meta/categories');

  Future<Map<String, dynamic>> listingOptions() =>
      _client.getJson('/api/v1/meta/listing-options');

  Future<Map<String, dynamic>> register({
    required String firstName,
    required String displayName,
  }) {
    return _client.sendJson('POST', '/api/v1/auth/register', {
      'firstName': firstName,
      'displayName': displayName,
    });
  }

  Future<Map<String, dynamic>> me() => _client.getJson('/api/v1/me');

  Future<Map<String, dynamic>> party() => _client.getJson('/api/v1/me/party');

  Future<Map<String, dynamic>> updateDisplayName({
    required String displayName,
    required int version,
  }) {
    return _client.sendJson('PATCH', '/api/v1/me/party', {
      'displayName': displayName,
      'version': version,
    });
  }

  Future<Map<String, dynamic>> recoverKycEvidence() => _client.getJson('/api/v1/me/kyc/evidence');

  Future<Map<String, dynamic>> kycProfile() => _client.getJson('/api/v1/me/kyc/profile');

  Future<Map<String, dynamic>> legalDocuments() =>
      _client.getJson('/api/v1/me/kyc/legal-documents');

  Future<Map<String, dynamic>> applications() =>
      _client.getJson('/api/v1/me/applications');

  Future<Map<String, dynamic>> createApplication(String applicationType) {
    return _client.sendJson('POST', '/api/v1/me/applications', {
      'applicationType': applicationType,
    });
  }

  Future<Map<String, dynamic>> submitKyc(
    String applicationId,
    Map<String, dynamic> body,
  ) {
    return _client.sendJson(
      'POST',
      '/api/v1/me/applications/$applicationId/submit',
      body,
    );
  }

  Future<Map<String, dynamic>> documents() =>
      _client.getJson('/api/v1/me/documents');

  Future<Map<String, dynamic>> uploadDocument(Map<String, dynamic> body) {
    return _client.sendJson('POST', '/api/v1/me/documents', body);
  }

  Future<Map<String, dynamic>> listings() =>
      _client.getJson('/api/v1/listings');

  Future<Map<String, dynamic>> funding(String listingId) =>
      _client.getJson('/api/v1/listings/$listingId/funding');

  Future<Map<String, dynamic>> contribute(
    String listingId,
    String amountCents, {
    required String idempotencyKey,
    Map<String,dynamic>? review,
  }) {
    return _client.sendJson(
      'POST',
      '/api/v1/listings/$listingId/contributions',
      {'amountCents': amountCents, 'review': ?review},
      idempotencyKey: idempotencyKey,
    );
  }

  Future<Map<String, dynamic>> wallet() => _client.getJson('/api/v1/me/wallet');

  Future<Map<String, dynamic>> withdrawalOptions() =>
      _client.getJson('/api/v1/me/withdrawals/options');
  Future<Map<String, dynamic>> withdrawals({int offset = 0}) =>
      _client.getJson('/api/v1/me/withdrawals?offset=$offset');
  Future<Map<String, dynamic>> requestWithdrawal({
    required String bankId, required int bankVersion, required String amountCents,
    required String idempotencyKey,
  }) => _client.sendJson('POST', '/api/v1/me/withdrawals/reviewed',
      {'bankAccountId': bankId, 'bankVersion': bankVersion, 'amountCents': amountCents},
      idempotencyKey: idempotencyKey);

  Future<Map<String,dynamic>> notifications({String? before,bool unread=false}) =>
      _client.getJson(Uri(path:'/api/v1/me/notifications',
        queryParameters:{'unread':'$unread','before':?before}).toString());

  Future<Map<String,dynamic>> markNotificationRead(String id) =>
      _client.sendJson('POST','/api/v1/me/notifications/${Uri.encodeComponent(id)}/read',{});

  Future<Map<String, dynamic>> topUpHistory({int? offset}) =>
      _client.getJson(offset==null?'/api/v1/me/wallet/top-ups':
        Uri(path:'/api/v1/me/wallet/top-ups',queryParameters:{'offset':'$offset'}).toString());

  Future<Map<String, dynamic>> walletTransactions({
    int? limit,
    String? before,
    String? kind,
    String? direction,
  }) {
    final query = <String, String>{
      'limit': ?limit?.toString(),
      'before': ?before,
      'kind': ?kind,
      'direction': ?direction,
    };
    final path = query.isEmpty
        ? '/api/v1/me/wallet/transactions'
        : Uri(
            path: '/api/v1/me/wallet/transactions',
            queryParameters: query,
          ).toString();
    return _client.getJson(path);
  }
}
