import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/models/records.dart';

import '../../domain/repositories/session_repository.dart';
import '../token_refresh.dart';

/// Firebase retains the provider session. The backend remains the authority
/// for customer account identity and eligibility.
final class FirebaseSessionRepository implements InvestorRegistrationRepository {
  FirebaseSessionRepository(this._auth, this._baseUrl);
  final FirebaseAuth _auth;
  final String _baseUrl;

  @override
  Stream<String?> get identityChanges => _auth.authStateChanges().map((user) => user?.uid).distinct();

  @override
  String? get currentIdentity => _auth.currentUser?.uid;

  @override
  Future<SessionAccount?> restore() async {
    final user = await _auth.authStateChanges().first;
    return user == null ? null : _verify(user);
  }

  @override
  Future<SessionAccount> signInWithGoogle() async {
    final provider = GoogleAuthProvider();
    final UserCredential result;
    try {
      result = kIsWeb
          ? await _auth.signInWithPopup(provider)
          : await _auth.signInWithProvider(provider);
    } on FirebaseAuthException catch (error) {
      if (const {'popup-closed-by-user', 'cancelled-popup-request',
          'web-context-canceled', 'canceled', 'cancelled'}.contains(error.code)) {
        throw const GoogleSignInCancelled();
      }
      rethrow;
    }
    final user = result.user;
    if (user == null) throw StateError('No identity returned');
    return _verify(user);
  }

  Future<SessionAccount> _verify(User user) async {
    final token = await _tokenFor(user.uid, force: true);
    final client = ApiClient(baseUrl: _baseUrl, token: token);
    try {
      final account = Account.fromJson(await InvestorApi(client).me());
      if (_auth.currentUser?.uid != user.uid) {
        throw StateError('Session changed');
      }
      if (account.accountType != 'customer' ||
          account.id.trim().isEmpty ||
          account.partyId == null ||
          account.partyId!.trim().isEmpty) {
        throw ApiException(403, 'customer_required');
      }
      return SessionAccount(accountId: account.id, credential: token,
          providerUid: user.uid);
    } on ApiException catch (error) {
      if (error.status == 403 && error.code == 'account_not_active') {
        final eligibility = await client.getJson('/api/v1/auth/registration-eligibility');
        if (currentIdentity == user.uid && eligibility['eligible'] == true) {
          throw RegistrationRequired(user.uid);
        }
      }
      rethrow;
    } finally {
      client.close();
    }
  }

  @override
  Future<SessionAccount> registerInvestor({required String providerUid, required String firstName, required String displayName}) async {
    final token = await _tokenFor(providerUid, force: true);
    final client = ApiClient(baseUrl: _baseUrl, token: token);
    try {
      final eligibility = await client.getJson('/api/v1/auth/registration-eligibility');
      if (currentIdentity != providerUid) throw const SessionRevoked();
      if (eligibility['eligible'] != true) {
        // A previous submission may have succeeded despite a lost response.
        // Never register again; only accept a freshly verified customer.
        final user = _auth.currentUser;
        if (user == null || user.uid != providerUid) throw const SessionRevoked();
        return await _verify(user);
      }
      await InvestorApi(client).register(firstName: firstName, displayName: displayName);
      final user = _auth.currentUser;
      if (user == null || user.uid != providerUid) throw const SessionRevoked();
      return await _verify(user);
    } finally {
      client.close();
    }
  }

  Future<String> _tokenFor(String uid, {bool force = false}) async {
    final user = _auth.currentUser;
    if (user == null || user.uid != uid) throw const SessionRevoked();
    try {
      return await freshProviderToken(
        uid: uid,
        currentIdentity: () => currentIdentity,
        read: (force) async {
          final result = await user.getIdTokenResult(force);
          return ProviderToken(result.token, result.issuedAtTime);
        },
        now: DateTime.now,
        force: force,
      );
    } on FirebaseAuthException catch (error) {
      if (const {'user-disabled', 'user-not-found', 'user-token-expired',
          'invalid-user-token', 'requires-recent-login'}.contains(error.code)) {
        throw const SessionRevoked();
      }
      rethrow;
    }
  }

  @override
  Future<String> freshCredential(SessionAccount account) {
    final uid = account.providerUid;
    if (uid == null) throw StateError('Provider identity missing');
    return _tokenFor(uid);
  }

  @override
  Future<SessionAccount> authenticate(String credential) =>
      Future.error(StateError('Use Google sign-in'));

  @override
  Future<void> signOut() => _auth.signOut();
}
