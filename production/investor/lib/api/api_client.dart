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

class ApiClient {
  ApiClient({
    required this.baseUrl,
    this.token,
    this.tokenProvider,
    this.onSessionRejected,
    this.credentialTimeout = const Duration(seconds: 20),
    http.Client? httpClient,
  }) : _http = httpClient ?? http.Client(),
       _ownsClient = httpClient == null;

  final String baseUrl;
  final String? token;
  final Future<String> Function()? tokenProvider;
  final void Function()? onSessionRejected;
  final Duration credentialTimeout;
  final http.Client _http;
  final bool _ownsClient;
  bool _closed = false;
  bool _rejected = false;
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
    if (_closed || _rejected || _sessionIsCurrent?.call() == false) {
      throw const SessionRevoked();
    }
  }

  // Only established session clients have a rejection callback. Bootstrap
  // clients must still be able to check registration eligibility after a 403.
  void _rejectSession() {
    final notify = onSessionRejected;
    if (notify == null ||
        _closed ||
        _rejected ||
        _sessionIsCurrent?.call() == false) {
      return;
    }
    _rejected = true;
    notify();
  }

  Future<String?> _credential() async {
    _checkCurrent();
    final provider = tokenProvider;
    if (provider == null) return token;
    final pending = _credentialInFlight ??= Future<String>.sync(provider)
        .timeout(credentialTimeout);
    try {
      final value = await pending;
      _checkCurrent();
      if (value.trim().isEmpty) throw const SessionRevoked();
      return value;
    } on SessionRevoked {
      if (!_closed &&
          _sessionIsCurrent?.call() != false &&
          identical(_credentialInFlight, pending)) {
        _rejectSession();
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

  Future<http.Response> getBytes(String path) async {
    final headers = await _headers();
    headers['Accept'] = '*/*';
    _checkCurrent();
    final response = await _http
        .get(_uri(path), headers: headers)
        .timeout(const Duration(seconds: 20));
    _checkCurrent();
    if (response.statusCode < 200 || response.statusCode >= 300) {
      _decode(response);
      throw ApiException(response.statusCode, 'request_failed');
    }
    return response;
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
      _rejectSession();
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
  String _pagePath(
    String path,
    int offset, {
    String? versionId,
    String? snapshot,
  }) {
    final query = <String, String>{
      if (offset != 0) ...{'offset': '$offset', 'limit': '100'},
      'versionId': ?versionId,
      'snapshot': ?snapshot,
    };
    return query.isEmpty
        ? path
        : Uri(path: path, queryParameters: query).toString();
  }

  Future<Map<String, dynamic>> portfolio({int offset = 0, String? snapshot}) =>
      _client.getJson(
        _pagePath('/api/v1/me/portfolio', offset, snapshot: snapshot),
      );
  Future<Map<String, dynamic>> holding(
    String id, {
    int offset = 0,
    String? versionId,
    String? snapshot,
  }) => _client.getJson(
    _pagePath(
      '/api/v1/me/portfolio/$id',
      offset,
      versionId: versionId,
      snapshot: snapshot,
    ),
  );
  Future<Map<String, dynamic>> progress(String id, {String? versionId}) =>
      _client.getJson(
        _pagePath('/api/v1/listings/$id/progress', 0, versionId: versionId),
      );
  Future<Map<String, dynamic>> quantities(String id, {String? versionId}) =>
      _client.getJson(
        _pagePath('/api/v1/listings/$id/quantities', 0, versionId: versionId),
      );
  /// A read: the body lets one request cover a page of cards.
  Future<Map<String, dynamic>> quantitySummaries(
    List<({String listingId, String? versionId})> pairs,
  ) => _client.sendJson('POST', '/api/v1/listings/quantities', {
    'items': [
      for (final pair in pairs)
        {'listingId': pair.listingId, 'versionId': ?pair.versionId},
    ],
  });
  Future<Map<String, dynamic>> postedReturns({
    int offset = 0,
    String? snapshot,
  }) => _client.getJson(
    _pagePath('/api/v1/me/returns', offset, snapshot: snapshot),
  );
  Future<Map<String, dynamic>> postedReturnsSummary({String? snapshot}) {
    final query = <String, String>{'snapshot': ?snapshot};
    final path = query.isEmpty
        ? '/api/v1/me/returns/summary'
        : Uri(
            path: '/api/v1/me/returns/summary',
            queryParameters: query,
          ).toString();
    return _client.getJson(path);
  }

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

  Future<Map<String, dynamic>> recoverKycEvidence() =>
      _client.getJson('/api/v1/me/kyc/evidence');

  Future<Map<String, dynamic>> kycProfile() =>
      _client.getJson('/api/v1/me/kyc/profile');

  Future<Map<String, dynamic>> legalDocuments() =>
      _client.getJson('/api/v1/me/kyc/legal-documents');

  Future<Map<String, dynamic>> legalConsentHistory({String? before}) =>
      _client.getJson(
        Uri(
          path: '/api/v1/me/consents',
          queryParameters: {'limit': '50', 'before': ?before},
        ).toString(),
      );

  Future<Map<String, dynamic>> applicationComments(
    String applicationId, {
    String? before,
  }) {
    final uuid = RegExp(
      r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
    );
    if (!uuid.hasMatch(applicationId) ||
        (before != null && !uuid.hasMatch(before))) {
      throw ArgumentError('Invalid application comment scope');
    }
    return _client.getJson(
      Uri(
        path: '/api/v1/applications/$applicationId/comments',
        queryParameters: {'limit': '50', 'before': ?before},
      ).toString(),
    );
  }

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

  Future<Map<String, dynamic>> kycRenewal() =>
      _client.getJson('/api/v1/me/kyc/renewal');

  Future<Map<String, dynamic>> submitKycRenewal(Map<String, dynamic> body) =>
      _client.sendJson('POST', '/api/v1/me/kyc/renewal', body);

  Future<Map<String, dynamic>> documents() =>
      _client.getJson('/api/v1/me/documents');

  Future<Map<String, dynamic>> uploadDocument(Map<String, dynamic> body) {
    return _client.sendJson('POST', '/api/v1/me/documents', body);
  }

  Future<Map<String, dynamic>> listings({
    int offset = 0,
    String query = '',
    String? categoryId,
    String? originCountryId,
    String? destinationCountryId,
  }) {
    const path = '/api/v1/listings';
    final params = <String, String>{
      if (offset != 0) 'offset': '$offset',
      if (query.isNotEmpty) 'q': query,
      'categoryId': ?categoryId,
      'originCountryId': ?originCountryId,
      'destinationCountryId': ?destinationCountryId,
    };
    return _client.getJson(
      params.isEmpty
          ? path
          : Uri(path: path, queryParameters: params).toString(),
    );
  }

  Future<Map<String, dynamic>> funding(String listingId) =>
      _client.getJson('/api/v1/listings/$listingId/funding');

  Future<Map<String, dynamic>> contribute(
    String listingId,
    String amountCents, {
    required String idempotencyKey,
    Map<String, dynamic>? review,
  }) {
    return _client.sendJson(
      'POST',
      '/api/v1/listings/$listingId/contributions',
      {'amountCents': amountCents, 'review': ?review},
      idempotencyKey: idempotencyKey,
    );
  }

  Future<Map<String, dynamic>> wallet() => _client.getJson('/api/v1/me/wallet');
  Future<Map<String, dynamic>> withdrawalOptions({String? after}) =>
      _client.getJson(
        after == null
            ? '/api/v1/me/withdrawals/options/page'
            : Uri(
                path: '/api/v1/me/withdrawals/options/page',
                queryParameters: {'after': after},
              ).toString(),
      );
  Future<Map<String, dynamic>> bankAccounts({String? after}) => _client.getJson(
    after == null
        ? '/api/v1/me/bank-accounts'
        : Uri(
            path: '/api/v1/me/bank-accounts',
            queryParameters: {'after': after},
          ).toString(),
  );
  Future<Map<String, dynamic>> bankHistory({String? before}) => _client.getJson(
    before == null
        ? '/api/v1/me/bank-accounts/history'
        : Uri(
            path: '/api/v1/me/bank-accounts/history',
            queryParameters: {'before': before},
          ).toString(),
  );
  Future<Map<String, dynamic>> addBankAccount(Map<String, dynamic> body) =>
      _client.sendJson('POST', '/api/v1/me/bank-accounts', body);
  Future<Map<String, dynamic>> setDefaultBankAccount(String id, int version) =>
      _client.sendJson(
        'POST',
        '/api/v1/me/bank-accounts/${Uri.encodeComponent(id)}/default',
        {'version': version},
      );
  Future<Map<String, dynamic>> removeBankAccount(String id, int version) =>
      _client.sendJson(
        'POST',
        '/api/v1/me/bank-accounts/${Uri.encodeComponent(id)}/remove',
        {'version': version},
      );

  Future<Map<String, dynamic>> withdrawals({int offset = 0}) =>
      _client.getJson('/api/v1/me/withdrawals?offset=$offset');
  Future<Map<String, dynamic>> requestWithdrawal({
    required String bankId,
    required int bankVersion,
    required String amountCents,
    required String idempotencyKey,
  }) => _client.sendJson('POST', '/api/v1/me/withdrawals/reviewed', {
    'bankAccountId': bankId,
    'bankVersion': bankVersion,
    'amountCents': amountCents,
  }, idempotencyKey: idempotencyKey);

  /// Reads an existing receipt using the original payload; cannot submit money.
  Future<Map<String, dynamic>> withdrawalOutcome({
    required String bankId,
    required int bankVersion,
    required String amountCents,
    required String idempotencyKey,
  }) => _client.sendJson('POST', '/api/v1/me/withdrawals/outcome', {
    'bankAccountId': bankId,
    'bankVersion': bankVersion,
    'amountCents': amountCents,
  }, idempotencyKey: idempotencyKey);

  Future<Map<String, dynamic>> equity() => _client.getJson('/api/v1/me/equity');
  Future<Map<String, dynamic>> equityStatement({String? before}) =>
      _client.getJson(
        before == null
            ? '/api/v1/me/equity/treasury'
            : Uri(
                path: '/api/v1/me/equity/treasury',
                queryParameters: {'before': before},
              ).toString(),
      );

  Future<Map<String, dynamic>> equityCapital({String? before}) =>
      _client.getJson(
        before == null
            ? '/api/v1/me/equity/capital'
            : Uri(
                path: '/api/v1/me/equity/capital',
                queryParameters: {'before': before},
              ).toString(),
      );

  Future<Map<String, dynamic>> accountActivity() =>
      _client.getJson('/api/v1/me/activity');

  Future<Map<String, dynamic>> topUpHistory({String? before}) =>
      _client.getJson(
        before == null
            ? '/api/v1/me/wallet/top-ups'
            : Uri(
                path: '/api/v1/me/wallet/top-ups',
                queryParameters: {'before': before},
              ).toString(),
      );

  /// Asks for a transfer reference. The response is not a wallet credit.
  Future<Map<String, dynamic>> createFundingRequest({
    required String amountCents,
    required String idempotencyKey,
  }) => _client.sendJson('POST', '/api/v1/me/wallet/top-ups', {
    'amountCents': amountCents,
  }, idempotencyKey: idempotencyKey);

  /// Attaches proof to an open request. This does not credit the wallet.
  Future<Map<String, dynamic>> uploadFundingProof({
    required String id,
    required String filename,
    required String mimeType,
    required List<int> bytes,
  }) => _client.sendJson(
    'POST',
    '/api/v1/me/wallet/top-ups/${Uri.encodeComponent(id)}/proof',
    {'filename': filename, 'mimeType': mimeType, 'base64': base64Encode(bytes)},
  );

  Future<Map<String, dynamic>> notifications({
    String? before,
    bool unread = false,
  }) => _client.getJson(
    Uri(
      path: '/api/v1/me/notifications',
      queryParameters: {'unread': '$unread', 'before': ?before},
    ).toString(),
  );

  Future<Map<String, dynamic>> registerPushDevice(
    String token,
    String platform,
  ) => _client.sendJson('PUT', '/api/v1/me/push-devices', {
    'token': token,
    'platform': platform,
  });

  Future<Map<String, dynamic>> removePushDevice(String token) => _client
      .sendJson('POST', '/api/v1/me/push-devices/remove', {'token': token});

  Future<Map<String, dynamic>> notificationPreferences() =>
      _client.getJson('/api/v1/me/notification-preferences');

  Future<Map<String, dynamic>> setNotificationPreferences(
    Map<String, bool> groups,
  ) => _client.sendJson('PUT', '/api/v1/me/notification-preferences', groups);

  Future<Map<String, dynamic>> markNotificationRead(String id) =>
      _client.sendJson(
        'POST',
        '/api/v1/me/notifications/${Uri.encodeComponent(id)}/read',
        {},
      );

  Future<Map<String, dynamic>> walletTransactions({
    int? limit,
    String? before,
    String? kind,
    String? direction,
    String? from,
    String? through,
  }) {
    final query = <String, String>{
      'limit': ?limit?.toString(),
      'before': ?before,
      'kind': ?kind,
      'direction': ?direction,
      'from': ?from,
      'through': ?through,
    };
    final path = query.isEmpty
        ? '/api/v1/me/wallet/transactions'
        : Uri(
            path: '/api/v1/me/wallet/transactions',
            queryParameters: query,
          ).toString();
    return _client.getJson(path);
  }

  Future<List<int>> walletStatement({
    required String from,
    required String through,
    required String format,
  }) => _downloadStatement(
    endpoint: '/api/v1/me/wallet/statement',
    from: from,
    through: through,
    format: format,
  );

  Future<List<int>> tradesStatement({
    required String from,
    required String through,
    required String format,
  }) => _downloadStatement(
    endpoint: '/api/v1/me/portfolio/statement',
    from: from,
    through: through,
    format: format,
  );

  Future<List<int>> returnsStatement({
    required String from,
    required String through,
    required String format,
  }) => _downloadStatement(
    endpoint: '/api/v1/me/returns/statement',
    from: from,
    through: through,
    format: format,
  );

  Future<List<int>> _downloadStatement({
    required String endpoint,
    required String from,
    required String through,
    required String format,
  }) async {
    if (format != 'csv' && format != 'pdf') {
      throw ArgumentError.value(format, 'format');
    }
    final path = Uri(
      path: endpoint,
      queryParameters: {'from': from, 'through': through, 'format': format},
    ).toString();
    final response = await _client.getBytes(path);
    final sha = response.headers['x-statement-sha256'] ?? '';
    if (!RegExp(r'^[0-9a-f]{64}$').hasMatch(sha)) {
      throw ApiException(503, 'statement_unavailable');
    }
    return response.bodyBytes;
  }
}
