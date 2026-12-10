import 'package:http/http.dart' as http;
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/models/records.dart';
import 'package:shehnat_investor/session/token_store.dart';

import '../../domain/repositories/session_repository.dart';

/// Validates registered customer sessions against the server before persistence.
/// Provider sign-in, token refresh and new-account registration are separate.
final class ApiSessionRepository implements SessionRepository {
  ApiSessionRepository({
    required this.baseUrl,
    required TokenStore tokenStore,
    http.Client? httpClient,
  }) : _tokenStore = tokenStore, _httpClient = httpClient;

  final String baseUrl;
  final TokenStore _tokenStore;
  final http.Client? _httpClient;

  @override
  Future<SessionAccount?> restore() async {
    final token = await _tokenStore.read();
    if (token == null || token.trim().isEmpty) return null;
    try {
      return await _validate(token.trim());
    } on ApiException catch (error) {
      // A definitive denial is not a session. Preserve credentials on
      // transient network/server failures so the user can retry restoration.
      if (error.status == 401 || error.status == 403) {
        await signOut();
        return null;
      }
      rethrow;
    }
  }

  @override
  Future<SessionAccount> authenticate(String credential) async {
    final token = credential.trim();
    if (token.isEmpty) throw ArgumentError('Missing credential');
    final account = await _validate(token);
    await _tokenStore.write(token);
    return account;
  }

  Future<SessionAccount> _validate(String token) async {
    final client = ApiClient(
      baseUrl: baseUrl,
      token: token,
      httpClient: _httpClient,
    );
    try {
      final account = Account.fromJson(await InvestorApi(client).me());
      if (account.accountType != 'customer' ||
          account.id.trim().isEmpty ||
          account.partyId == null ||
          account.partyId!.trim().isEmpty) {
        throw ApiException(403, 'customer_required');
      }
      return SessionAccount(accountId: account.id, credential: token);
    } finally {
      client.close();
    }
  }

  @override
  Future<void> signOut() => _tokenStore.write(null);
}
