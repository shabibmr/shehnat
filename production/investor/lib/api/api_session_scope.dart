import 'api_client.dart';

/// Owns one API client for a verified session. A retired scope cannot be reused.
final class ApiSessionScope {
  ApiSessionScope({required String baseUrl, required String? token,
      ApiClient Function(String? token)? createClient,
      Future<String> Function()? tokenProvider,
      void Function()? onSessionRejected, bool Function()? isCurrent})
      : client = createClient?.call(token) ??
            ApiClient(baseUrl: baseUrl, token: token, tokenProvider: tokenProvider, onSessionRejected: onSessionRejected) {
    if (isCurrent != null) client.bindSessionGuard(isCurrent);
  }

  final ApiClient client;
  late final InvestorApi api = InvestorApi(client);
  bool _closed = false;
  bool get isClosed => _closed;

  void close() {
    if (_closed) return;
    _closed = true;
    client.close();
  }
}
