import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../../../config.dart';

/// Public platform-specific Firebase configuration supplied at build time.
Future<FirebaseAuth?> initializeInvestorFirebase() async {
  const apiKey = String.fromEnvironment('FIREBASE_API_KEY');
  const appId = String.fromEnvironment('FIREBASE_APP_ID');
  const projectId = String.fromEnvironment('FIREBASE_PROJECT_ID');
  const sender = String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID');
  const iosClientId = String.fromEnvironment('FIREBASE_IOS_CLIENT_ID');
  const iosBundleId = String.fromEnvironment('FIREBASE_IOS_BUNDLE_ID');
  if (devTokenEnabled &&
      [
        apiKey,
        appId,
        projectId,
        sender,
        iosClientId,
        iosBundleId,
      ].every((value) => value.isEmpty)) {
    return null;
  }
  final platform = kIsWeb ? 'web' : defaultTargetPlatform.name;
  final projectMatches =
      (kDebugMode &&
          (investorEnvironment == InvestorEnvironment.development ||
              investorEnvironment == InvestorEnvironment.testing) &&
          approvedFirebaseProject.isEmpty) ||
      projectId == approvedFirebaseProject;
  if (!projectMatches ||
      !RegExp(r'^[a-z][a-z0-9-]{4,28}[a-z0-9]$').hasMatch(projectId) ||
      !RegExp(r'^[0-9]+$').hasMatch(sender) ||
      !RegExp('^1:$sender:$platform:[a-fA-F0-9]+\$').hasMatch(appId) ||
      !RegExp(r'^AIza[A-Za-z0-9_-]{35}$').hasMatch(apiKey) ||
      (platform == 'ios' &&
          (!RegExp(r'^[A-Za-z0-9-]+\.apps\.googleusercontent\.com$')
                  .hasMatch(iosClientId) ||
              iosBundleId != 'com.shehnat.shehnatInvestor'))) {
    throw StateError('Invalid Investor Firebase configuration.');
  }
  final app = await Firebase.initializeApp(
    options: FirebaseOptions(
      apiKey: apiKey,
      appId: appId,
      projectId: projectId,
      messagingSenderId: sender,
      authDomain: kIsWeb ? '$projectId.firebaseapp.com' : null,
      iosClientId: iosClientId.isEmpty ? null : iosClientId,
      iosBundleId: iosBundleId.isEmpty ? null : iosBundleId,
    ),
  );
  return FirebaseAuth.instanceFor(app: app);
}
