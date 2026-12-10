import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/models/records.dart';

import '../../domain/repositories/session_repository.dart';

/// Firebase retains the provider session. The backend remains the authority
/// for customer account identity and eligibility.
final class FirebaseSessionRepository implements GoogleSessionRepository {
  FirebaseSessionRepository(this._auth, this._baseUrl);
  final FirebaseAuth _auth;
  final String _baseUrl;

  @override
  Future<SessionAccount?> restore() async {
    final user = await _auth.authStateChanges().first;
    return user == null ? null : _verify(user);
  }

  @override
  Future<SessionAccount> signInWithGoogle() async {
    final provider = GoogleAuthProvider();
    final result = kIsWeb
        ? await _auth.signInWithPopup(provider)
        : await _auth.signInWithProvider(provider);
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
    } finally {
      client.close();
    }
  }

  Future<String> _tokenFor(String uid, {bool force = false}) async {
    final user = _auth.currentUser;
    if (user == null || user.uid != uid) throw StateError('Session ended');
    var result = await user.getIdTokenResult(force);
    final issued = result.issuedAtTime;
    if (!force && (issued == null ||
        DateTime.now().difference(issued) >= const Duration(minutes: 10))) {
      result = await user.getIdTokenResult(true);
    }
    final token = result.token;
    if (_auth.currentUser?.uid != uid || token == null || token.isEmpty) {
      throw StateError('Session ended');
    }
    return token;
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
