import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../../core/data/api_client.dart';
import '../../../core/domain/session_repository.dart';

Future<FirebaseAuth?> initializeBrokerFirebase() async {
  const key = String.fromEnvironment('FIREBASE_API_KEY');
  const app = String.fromEnvironment('FIREBASE_APP_ID');
  const project = String.fromEnvironment('FIREBASE_PROJECT_ID');
  const sender = String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID');
  const iosClient = String.fromEnvironment('FIREBASE_IOS_CLIENT_ID');
  const iosBundle = String.fromEnvironment('FIREBASE_IOS_BUNDLE_ID');
  if ([key, app, project, sender].any((v) => v.isEmpty)) return null;
  await Firebase.initializeApp(options: FirebaseOptions(
    apiKey: key, appId: app, projectId: project, messagingSenderId: sender,
    authDomain: kIsWeb ? '$project.firebaseapp.com' : null,
    iosClientId: iosClient.isEmpty ? null : iosClient,
    iosBundleId: iosBundle.isEmpty ? null : iosBundle,
  ));
  return FirebaseAuth.instance;
}

enum BrokerIdentityState { signedOut, registrationRequired, onboarding, approved, locked }

/// Owns a single identity generation. All old clients are invalidated before
/// switching users. Backend permissions, not Firebase claims, grant access.
final class BrokerIdentity extends ChangeNotifier {
  BrokerIdentity(this.auth, this.origin);
  final FirebaseAuth auth;
  final String origin;
  StreamSubscription<User?>? _subscription;
  SessionLease? _lease;
  BrokerApiClient? _api;
  BrokerApiClient? get api => _api;
  BrokerIdentityState state = BrokerIdentityState.signedOut;
  int _generation = 0;
  bool _disposed = false;
  bool _signingOut = false;

  void _clear() {
    _generation++;
    _lease?.revoke();
    _api?.invalidate();
    _lease = null;
    _api = null;
  }

  void _set(BrokerIdentityState next) {
    if (_disposed) return;
    state = next;
    notifyListeners();
  }

  void start() {
    if (_disposed || _subscription != null) return;
    _subscription = auth.authStateChanges().listen((user) {
      unawaited(_bind(user));
    }, onError: (Object _) {
      _clear();
      _set(BrokerIdentityState.locked);
    });
  }

  Future<void> signIn() async {
    if (_signingOut || _disposed) return;
    final provider = GoogleAuthProvider();
    if (kIsWeb) {
      await auth.signInWithPopup(provider);
    } else {
      await auth.signInWithProvider(provider);
    }
  }

  Future<void> _bind(User? user) async {
    _clear();
    if (_disposed || _signingOut || user == null) {
      _set(BrokerIdentityState.signedOut);
      return;
    }
    final generation = _generation;
    _set(BrokerIdentityState.locked);
    bool current() => !_disposed && !_signingOut &&
        _generation == generation && auth.currentUser?.uid == user.uid;
    final lease = SessionLease(() async {
      if (!current()) throw StateError('Session changed');
      final token = await user.getIdToken(true);
      if (!current() || token == null || token.isEmpty) {
        throw StateError('Session changed');
      }
      return token;
    });
    _lease = lease;
    try {
      final client = BrokerApiClient(origin, lease, http.Client());
      _api = client;
      await _resolve(client, generation);
    } catch (_) {
      if (current()) _set(BrokerIdentityState.locked);
    }
  }

  Future<void> _resolve(BrokerApiClient client, int generation) async {
    final Map<String, dynamic> account;
    try {
      account = await client.get('/api/v1/me');
    } on ApiFailure catch (e) {
      if (e.status != 403 || e.code != 'account_not_active') rethrow;
      final eligibility = await client.get('/api/v1/auth/registration-eligibility');
      if (_generation == generation && !_disposed) {
        _set(eligibility['eligible'] == true
            ? BrokerIdentityState.registrationRequired : BrokerIdentityState.locked);
      }
      return;
    }
    if (_generation != generation || _disposed) return;
    if (account['accountType'] != 'customer' ||
        account['partyId'] is! String ||
        (account['partyId'] as String).isEmpty) {
      _set(BrokerIdentityState.locked);
      return;
    }
    final party = await client.get('/api/v1/me/party');
    final profile = await client.get('/api/v1/me/manager-profile');
    if (_generation != generation || _disposed) return;
    final active = party['status'] == 'active';
    final permissions = account['permissions'];
    final approved = active && party['kyc_status'] == 'approved' &&
        profile['role'] == 'active' && profile['profile'] is Map &&
        permissions is List && permissions.contains('listing.create');
    _set(!active ? BrokerIdentityState.locked :
        approved ? BrokerIdentityState.approved : BrokerIdentityState.onboarding);
  }

  Future<void> register(String firstName, String displayName) async {
    final client = _api;
    final generation = _generation;
    if (state != BrokerIdentityState.registrationRequired || client == null) {
      throw StateError('Registration unavailable');
    }
    final eligibility = await client.get('/api/v1/auth/registration-eligibility');
    if (_generation != generation) throw StateError('Session changed');
    if (eligibility['eligible'] == true) {
      await client.post('/api/v1/auth/register', {
        'firstName': firstName.trim(), 'displayName': displayName.trim(),
      });
    }
    if (_generation != generation) throw StateError('Session changed');
    await _resolve(client, generation);
  }

  Future<void> refresh() => _bind(auth.currentUser);

  Future<void> signOut() async {
    _signingOut = true;
    _clear();
    _set(BrokerIdentityState.signedOut);
    try {
      await auth.signOut();
    } finally {
      _signingOut = false;
      if (auth.currentUser != null) _set(BrokerIdentityState.locked);
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _clear();
    unawaited(_subscription?.cancel());
    super.dispose();
  }
}
