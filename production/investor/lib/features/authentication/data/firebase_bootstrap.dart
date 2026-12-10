import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Public platform-specific Firebase configuration supplied at build time.
Future<FirebaseAuth?> initializeInvestorFirebase() async {
  const apiKey = String.fromEnvironment('FIREBASE_API_KEY');
  const appId = String.fromEnvironment('FIREBASE_APP_ID');
  const projectId = String.fromEnvironment('FIREBASE_PROJECT_ID');
  const sender = String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID');
  const iosClientId = String.fromEnvironment('FIREBASE_IOS_CLIENT_ID');
  const iosBundleId = String.fromEnvironment('FIREBASE_IOS_BUNDLE_ID');
  if (apiKey.isEmpty || appId.isEmpty || projectId.isEmpty || sender.isEmpty) {
    return null;
  }
  await Firebase.initializeApp(options: FirebaseOptions(
    apiKey: apiKey,
    appId: appId,
    projectId: projectId,
    messagingSenderId: sender,
    authDomain: kIsWeb ? '$projectId.firebaseapp.com' : null,
    iosClientId: iosClientId.isEmpty ? null : iosClientId,
    iosBundleId: iosBundleId.isEmpty ? null : iosBundleId,
  ));
  return FirebaseAuth.instance;
}
