import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../../core/data/api_client.dart';
import '../../../core/domain/session_repository.dart';
import '../domain/account_access.dart';
import '../domain/account_session.dart';
import '../domain/auth_gateway.dart';
import '../domain/token_freshness.dart';
import 'broker_access_repository.dart';
import 'firebase_auth_gateway.dart';
import 'logout_recovery.dart';
import 'secure_logout_marker_store.dart';

export 'firebase_auth_gateway.dart' show initializeBrokerFirebase;

enum BrokerIdentityState {
  signedOut, registrationRequired, roleSelection, onboarding, approved, suspended, locked,
}

/// Sanitized, user-presentable reason for the last failed identity action.
/// Never contains provider or server response bodies.
enum IdentityFailure {
  cancelled, verifiedEmailRequired, authenticationUnavailable, sessionRevoked, actionFailed,
}

IdentityFailure _failureFor(Object error) => switch (error) {
      GoogleSignInCancelled() => IdentityFailure.cancelled,
      ProviderSessionRevoked() => IdentityFailure.sessionRevoked,
      ApiFailure(code: 'verified_email_required') => IdentityFailure.verifiedEmailRequired,
      ApiFailure(status: 503) => IdentityFailure.authenticationUnavailable,
      ApiFailure(status: 401) => IdentityFailure.sessionRevoked,
      _ => IdentityFailure.actionFailed,
    };

/// One generation per observed provider identity. Every generation gets a new
/// [SessionLease] and [BrokerApiClient]; replacing the identity (sign-out,
/// account switch, A-B-A) permanently revokes the previous lease first.
final class BrokerIdentity extends ChangeNotifier implements AccountSessionActions {
  BrokerIdentity(this.gateway, this.origin, {this.markers = const SecureLogoutMarkerStore(),
      http.Client Function()? httpClient, DateTime Function()? now})
      : _httpClient = httpClient ?? http.Client.new, _now = now ?? DateTime.now;

  /// Production entry point backed by Firebase Authentication.
  factory BrokerIdentity.firebase(FirebaseAuth auth, String origin) =>
      BrokerIdentity(FirebaseAuthGateway(auth), origin);

  final AuthGateway gateway;
  final String origin;
  final LogoutMarkerStore markers;
  final http.Client Function() _httpClient;
  final DateTime Function() _now;
  late final _logout = LogoutRecovery(
    readMarker: markers.read, writeMarker: markers.write, clearMarker: markers.clear,
    signOutProvider: gateway.signOut, currentIdentity: () => gateway.currentUid);
  StreamSubscription<String?>? _subscription;
  SessionLease? _lease;
  BrokerApiClient? _api;
  BrokerApiClient? get api => _api;
  BrokerIdentityState state = BrokerIdentityState.locked;
  IdentityFailure? failure;
  int _generation = 0;
  int get generation => _generation;
  bool _disposed = false, _busy = false, _started = false, _logoutBlocked = false, _roleSelected = false;
  String? _boundUid;
  bool get busy => _busy;

  void _clear() {
    _generation++;
    _roleSelected = false;
    _lease?.revoke(); _api?.invalidate(); _lease = null; _api = null;
  }
  void _set(BrokerIdentityState next) {
    if (_disposed) return;
    state = next; notifyListeners();
  }
  void _notify() { if (!_disposed) notifyListeners(); }

  Future<void> start() async {
    if (_disposed || _started) return;
    _started = true;
    try { await _logout.recoverIfPending(); }
    catch (_) { _logoutBlocked = true; _set(BrokerIdentityState.locked); return; }
    if (_disposed) return;
    _subscribe();
  }
  void _subscribe() {
    if (_disposed || _subscription != null) return;
    _subscription = gateway.identityChanges.listen((uid) {
      if (!_logoutBlocked && !_logout.pending && !_busy) unawaited(_bind(uid));
    }, onError: (Object _) { _clear(); _set(BrokerIdentityState.locked); });
  }

  @override
  Future<SignInOutcome> signInWithGoogle() async {
    if (_busy || _disposed || _logoutBlocked || state != BrokerIdentityState.signedOut) {
      throw StateError('Sign-in unavailable');
    }
    _busy = true; failure = null; _notify();
    try {
      await _logout.recoverIfPending();
      final uid = await gateway.signInWithGoogle();
      if (gateway.currentUid != uid) throw const ProviderSessionRevoked();
      await _bind(uid);
      return SignInOutcome.signedIn;
    } on GoogleSignInCancelled {
      failure = IdentityFailure.cancelled;
      return SignInOutcome.cancelled;
    } catch (error) {
      failure = _failureFor(error);
      rethrow;
    } finally { _busy = false; _notify(); }
  }

  /// Backwards-compatible alias used by earlier shell code.
  Future<void> signIn() async { await signInWithGoogle(); }

  Future<void> _bind(String? uid) async {
    _clear();
    if (_disposed) return;
    if (_logout.pending || _logoutBlocked) { _set(BrokerIdentityState.locked); return; }
    _boundUid = uid;
    if (uid == null) { _set(BrokerIdentityState.signedOut); return; }
    final generation = _generation;
    _set(BrokerIdentityState.locked);
    bool current() => !_disposed && !_logout.pending && !_logoutBlocked &&
        _generation == generation && gateway.currentUid == uid;
    // Token freshness: reuse the provider token while it is younger than
    // [maxProviderTokenAge]; otherwise force exactly one provider refresh.
    final lease = SessionLease(() => freshProviderToken(
          uid: uid, currentIdentity: () => current() ? uid : null,
          read: (force) => gateway.readToken(uid, force: force), now: _now),
        isIdentityCurrent: current);
    _lease = lease;
    try {
      final client = BrokerApiClient(origin, lease, _httpClient(), onUnauthorized: () {
        if (current()) { failure = IdentityFailure.sessionRevoked; _clear(); _set(BrokerIdentityState.locked); }
      });
      _api = client;
      await _resolve(client, generation);
    } catch (error) {
      if (!_disposed && _generation == generation) {
        failure = _failureFor(error); _clear(); _set(BrokerIdentityState.locked);
      }
    }
  }

  Future<void> _resolve(BrokerApiClient client, int generation) async {
    final result = await resolveAccountAccess(client);
    if (_disposed || _generation != generation) return;
    if (!client.session.isCurrent) { _clear(); _set(BrokerIdentityState.locked); return; }
    _set(switch (result) {
      AccountAccess.registrationRequired => BrokerIdentityState.registrationRequired,
      AccountAccess.roleSelection =>
        _roleSelected ? BrokerIdentityState.onboarding : BrokerIdentityState.roleSelection,
      AccountAccess.onboarding => BrokerIdentityState.onboarding,
      AccountAccess.approved => BrokerIdentityState.approved,
      AccountAccess.suspended => BrokerIdentityState.suspended,
      AccountAccess.locked => BrokerIdentityState.locked,
    });
  }

  @override
  Future<void> createAccount(String firstName, String displayName) async {
    final client = _api, generation = _generation;
    if (_busy || state != BrokerIdentityState.registrationRequired || client == null) {
      throw StateError('Registration unavailable');
    }
    if (validateAccountName(firstName, displayName) != null) throw const FormatException('Invalid name');
    final first = firstName.trim(), display = displayName.trim();
    _busy = true; failure = null; _notify();
    try {
      final eligibility = await client.get('/api/v1/auth/registration-eligibility');
      if (_generation != generation) throw StateError('Session changed');
      // A previous attempt may have succeeded despite a lost response: never
      // register twice, only re-read the authoritative account state.
      if (eligibility['eligible'] == true) {
        try {
          await client.post('/api/v1/auth/register', {'firstName': first, 'displayName': display});
        } on ApiFailure catch (e) {
          if (e.status != 409 || e.code != 'identity_conflict') rethrow;
        }
      }
      if (_generation != generation) throw StateError('Session changed');
      await _resolve(client, generation);
    } catch (error) {
      if (_generation == generation) failure = _failureFor(error);
      rethrow;
    } finally { _busy = false; _notify(); }
  }

  /// Backwards-compatible alias used by earlier shell code.
  Future<void> register(String firstName, String displayName) => createAccount(firstName, displayName);

  @override
  Future<void> selectDealBrokerRole() async {
    if (_busy || _disposed || state != BrokerIdentityState.roleSelection || _api == null) {
      throw StateError('Role selection unavailable');
    }
    _roleSelected = true;
    _set(BrokerIdentityState.onboarding);
  }

  Future<void> refresh() async {
    if (_busy || _disposed) return;
    _busy = true; failure = null; _notify();
    final keepRole = _roleSelected, previousUid = _boundUid;
    try {
      await _logout.recoverIfPending();
      _logoutBlocked = false;
      _subscribe();
      final uid = gateway.currentUid;
      await _bind(uid);
      // A refresh of the same identity keeps the explicit role choice.
      if (keepRole && uid != null && uid == previousUid && gateway.currentUid == uid && state == BrokerIdentityState.roleSelection) {
        _roleSelected = true; _set(BrokerIdentityState.onboarding);
      }
    } catch (_) { _logoutBlocked = true; _clear(); _set(BrokerIdentityState.locked); }
    finally { _busy = false; _notify(); }
  }

  Future<void> signOut() async {
    if (_busy || _disposed) return;
    _busy = true; _logoutBlocked = true; failure = null; _clear(); _set(BrokerIdentityState.locked);
    try {
      await _logout.signOut();
      _logoutBlocked = false; _set(BrokerIdentityState.signedOut);
    } finally { _busy = false; _notify(); }
  }

  @override
  void dispose() { _disposed = true; _clear(); unawaited(_subscription?.cancel()); super.dispose(); }
}
