import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../domain/auth_gateway.dart';

/// Firebase configuration comes only from build-time environment defines
/// (see DB-003). Missing configuration fails closed: the app starts locked.
/// No keys are committed to the repository.
Future<FirebaseAuth?> initializeBrokerFirebase() async {
  const key = String.fromEnvironment('FIREBASE_API_KEY');
  const app = String.fromEnvironment('FIREBASE_APP_ID');
  const project = String.fromEnvironment('FIREBASE_PROJECT_ID');
  const sender = String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID');
  const authDomain = String.fromEnvironment('FIREBASE_AUTH_DOMAIN');
  const iosClient = String.fromEnvironment('FIREBASE_IOS_CLIENT_ID');
  const iosBundle = String.fromEnvironment('FIREBASE_IOS_BUNDLE_ID');
  if ([key, app, project, sender].any((v) => v.isEmpty)) return null;
  await Firebase.initializeApp(options: FirebaseOptions(
    apiKey: key, appId: app, projectId: project, messagingSenderId: sender,
    authDomain: kIsWeb ? (authDomain.isEmpty ? '$project.firebaseapp.com' : authDomain) : null,
    iosClientId: iosClient.isEmpty ? null : iosClient,
    iosBundleId: iosBundle.isEmpty ? null : iosBundle,
  ));
  return FirebaseAuth.instance;
}

const _cancelledCodes = {'popup-closed-by-user', 'cancelled-popup-request',
  'web-context-canceled', 'web-context-cancelled', 'canceled', 'cancelled'};
const _revokedCodes = {'user-disabled', 'user-not-found', 'user-token-expired',
  'invalid-user-token', 'requires-recent-login'};

final class FirebaseAuthGateway implements AuthGateway {
  FirebaseAuthGateway(this._auth);
  final FirebaseAuth _auth;

  @override
  Stream<String?> get identityChanges => _auth.authStateChanges().map((user) => user?.uid);

  @override
  String? get currentUid => _auth.currentUser?.uid;

  @override
  Future<String> signInWithGoogle() async {
    final provider = GoogleAuthProvider()..setCustomParameters({'prompt': 'select_account'});
    final UserCredential result;
    try {
      result = kIsWeb ? await _auth.signInWithPopup(provider)
          : await _auth.signInWithProvider(provider);
    } on FirebaseAuthException catch (error) {
      if (_cancelledCodes.contains(error.code)) throw const GoogleSignInCancelled();
      rethrow;
    }
    final uid = result.user?.uid;
    if (uid == null || uid != _auth.currentUser?.uid) throw const ProviderSessionRevoked();
    return uid;
  }

  @override
  Future<ProviderToken> readToken(String uid, {required bool force}) async {
    final user = _auth.currentUser;
    if (user == null || user.uid != uid) throw const ProviderSessionRevoked();
    try {
      final result = await user.getIdTokenResult(force);
      return ProviderToken(result.token, result.issuedAtTime);
    } on FirebaseAuthException catch (error) {
      if (_revokedCodes.contains(error.code)) throw const ProviderSessionRevoked();
      rethrow;
    }
  }

  @override
  Future<void> signOut() => _auth.signOut();
}
