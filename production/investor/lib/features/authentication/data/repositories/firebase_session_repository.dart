import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/models/records.dart';

import '../../domain/repositories/session_repository.dart';
import '../token_refresh.dart';
import '../logout_recovery.dart';
import '../restore_failure.dart';
import '../sign_in_failure.dart';

/// Firebase retains the provider session. The backend remains the authority
/// for customer account identity and eligibility.
final class FirebaseSessionRepository implements InvestorRegistrationRepository, EmailSessionRepository {
  FirebaseSessionRepository(this._auth, this._baseUrl, {this._httpClient}) : _observedUid = _auth.currentUser?.uid;
  final FirebaseAuth _auth;
  final String _baseUrl;
  final http.Client? _httpClient;
  static const _storage = FlutterSecureStorage();
  static const _logoutKey = 'investor.firebase.logout_pending';
  String? _observedUid;
  int _generation = 0;
  late final _logout = LogoutRecovery(
    readMarker: () async => await _storage.read(key: _logoutKey) != null,
    writeMarker: () => _storage.write(key: _logoutKey,value:'1'),
    clearMarker: () => _storage.delete(key: _logoutKey),
    signOutProvider: _auth.signOut,
    currentIdentity: () => currentIdentity,
  );

  bool _current(String uid,int generation) => !_logout.pending && currentIdentity == uid && _generation == generation;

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
    // Cleanup failures are not ordinary verification failures. Keep the
    // logout fence even when its persisted marker cannot be read.
    try {
      if (await _logout.recoverIfPending()) return null;
    } catch (_) {
      throw const PendingSessionLogoutRecovery();
    }
    try {
      final user = await _auth.authStateChanges().first;
      return user == null ? null : await _verify(user);
    } on FirebaseAuthException catch (error) {
      if (error.code == 'network-request-failed') {
        throw const TransientSessionRestoreFailure();
      }
      rethrow;
    } catch (error) {
      if (isTransientRestoreTransportFailure(error)) {
        throw const TransientSessionRestoreFailure();
      }
      rethrow;
    }
  }

  @override
  Future<SessionAccount> signInWithGoogle() async {
    await _logout.recoverIfPending();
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
      throw signInFailureFor(error) ?? error;
    }
    final user = result.user;
    if (user == null) throw StateError('No identity returned');
    return _verifyInteractive(user);
  }

  @override
  Future<SessionAccount> signInWithEmail({required String email, required String password}) async {
    await _logout.recoverIfPending();
    final result = await _provider(() => _auth.signInWithEmailAndPassword(email: email, password: password));
    final user = result.user;
    if (user == null) throw StateError('No identity returned');
    return _verifyInteractive(user);
  }

  @override
  Future<void> registerWithEmail({required String email, required String password}) async {
    await _logout.recoverIfPending();
    final result = await _provider(() => _auth.createUserWithEmailAndPassword(email: email, password: password));
    final user = result.user;
    if (user == null) throw StateError('No identity returned');
    var sendFailed = false;
    try {
      await user.sendEmailVerification();
    } catch (_) {
      // The login exists. The person can ask for the email again.
      sendFailed = true;
    }
    throw EmailConfirmationRequired(user.uid, user.email ?? email, sendFailed: sendFailed);
  }

  @override
  Future<void> resendEmailConfirmation(String providerUid) =>
      _provider(_currentUser(providerUid).sendEmailVerification);

  @override
  Future<SessionAccount> checkEmailConfirmation(String providerUid) =>
      _verifyInteractive(_currentUser(providerUid));

  @override
  Future<void> sendPasswordReset(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email);
    } on FirebaseAuthException catch (error) {
      // Never tell the caller whether this address has an account.
      if (const {'user-not-found', 'user-disabled'}.contains(error.code)) return;
      throw signInFailureFor(error) ?? error;
    }
  }

  User _currentUser(String uid) {
    final user = _auth.currentUser;
    if (user == null || !_current(uid, _generation)) throw const SessionRevoked();
    return user;
  }

  Future<T> _provider<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on FirebaseAuthException catch (error) {
      throw signInFailureFor(error) ?? error;
    }
  }

  /// Turns known refusals after a tap into reasons the person can act on.
  /// Restore keeps its own handling and never uses this.
  Future<SessionAccount> _verifyInteractive(User user) async {
    try {
      return await _verify(user);
    } on Exception catch (error) {
      throw signInFailureFor(error) ?? error;
    }
  }

  /// A password login must confirm its address before it can open a session.
  Future<User> _confirmed(User user) async {
    if (user.emailVerified || !user.providerData.every((info) => info.providerId == 'password')) {
      return user;
    }
    // The cached record does not learn about a confirmation by itself. The
    // provider may announce this same login while it reloads, so compare the
    // identity here; AuthBloc still rejects any switch in between.
    await user.reload();
    final fresh = _auth.currentUser;
    if (_logout.pending || fresh == null || fresh.uid != user.uid) throw const SessionRevoked();
    if (!fresh.emailVerified) throw EmailConfirmationRequired(fresh.uid, fresh.email ?? '');
    return fresh;
  }

  Future<SessionAccount> _verify(User signedIn) async {
    final user = await _confirmed(signedIn);
    final generation = _generation;
    final token = await _tokenFor(user.uid, force: true);
    final client = ApiClient(baseUrl: _baseUrl, token: token, httpClient: _httpClient)..bindSessionGuard(() => _current(user.uid,generation));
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
    final client = ApiClient(baseUrl: _baseUrl, token: token, httpClient: _httpClient)..bindSessionGuard(() => _current(providerUid,generation));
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
  Future<void> signOut() => _logout.signOut();
}
