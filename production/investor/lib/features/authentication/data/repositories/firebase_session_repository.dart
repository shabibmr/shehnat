import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/models/records.dart';

import '../../domain/repositories/session_repository.dart';
import '../token_refresh.dart';

/// Firebase retains the provider session. The backend remains the authority
/// for customer account identity and eligibility.
final class FirebaseSessionRepository implements InvestorRegistrationRepository {
  FirebaseSessionRepository(this._auth, this._baseUrl) : _observedUid = _auth.currentUser?.uid;
  final FirebaseAuth _auth;
  final String _baseUrl;
  static const _storage = FlutterSecureStorage();
  static const _logoutKey = 'investor.firebase.logout_pending';
  String? _observedUid;
  int _generation = 0;
  bool _logoutPending = false;

  bool _current(String uid,int generation) => !_logoutPending && currentIdentity == uid && _generation == generation;

  @override
  Stream<String?> get identityChanges => _auth.authStateChanges().map((user) => user?.uid).distinct().map((uid) {
    if (_observedUid != uid) {
      _observedUid = uid;
      _generation++;
    }
    return uid;
  });

  @override
  String? get currentIdentity => _auth.currentUser?.uid;

  @override
  Future<SessionAccount?> restore() async {
    if (_logoutPending || await _storage.read(key: _logoutKey) != null) {
      await signOut();
      return null;
    }
    final user = await _auth.authStateChanges().first;
    return user == null ? null : _verify(user);
  }

  @override
  Future<SessionAccount> signInWithGoogle() async {
    if (_logoutPending || await _storage.read(key: _logoutKey) != null) await signOut();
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
    final generation = _generation;
    final token = await _tokenFor(user.uid, force: true);
    final client = ApiClient(baseUrl: _baseUrl, token: token)..bindSessionGuard(() => _current(user.uid,generation));
    try {
      final account = Account.fromJson(await InvestorApi(client).me());
      if (!_current(user.uid,generation)) {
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
        if (_current(user.uid,generation) && eligibility['eligible'] == true) {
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
    final generation = _generation;
    final token = await _tokenFor(providerUid, force: true);
    final client = ApiClient(baseUrl: _baseUrl, token: token)..bindSessionGuard(() => _current(providerUid,generation));
    try {
      final eligibility = await client.getJson('/api/v1/auth/registration-eligibility');
      if (!_current(providerUid,generation)) throw const SessionRevoked();
      if (eligibility['eligible'] != true) {
        // A previous submission may have succeeded despite a lost response.
        // Never register again; only accept a freshly verified customer.
        final user = _auth.currentUser;
        if (user == null || !_current(providerUid,generation)) throw const SessionRevoked();
        return await _verify(user);
      }
      await InvestorApi(client).register(firstName: firstName, displayName: displayName);
      final user = _auth.currentUser;
      if (user == null || !_current(providerUid,generation)) throw const SessionRevoked();
      return await _verify(user);
    } finally {
      client.close();
    }
  }

  Future<String> _tokenFor(String uid, {bool force = false}) async {
    final generation = _generation;
    final user = _auth.currentUser;
    if (user == null || !_current(uid,generation)) throw const SessionRevoked();
    try {
      return await freshProviderToken(
        uid: uid,
        currentIdentity: () => _current(uid,generation) ? uid : null,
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
  Future<void> signOut() async {
    _logoutPending = true;
    // Persist only a cleanup marker, never a credential. If storage fails,
    // remain fail-closed locally and retry cleanup before any new sign-in.
    try {
      await _storage.write(key:_logoutKey,value:'1');
    } catch (_) {
      // Even when persistence fails, still attempt to clear the provider.
      // If both operations fail, restart protection cannot be guaranteed.
    }
    await _auth.signOut();
    if (currentIdentity != null) throw StateError('Provider sign-out incomplete');
    await _storage.delete(key:_logoutKey);
    _logoutPending = false;
  }
}
