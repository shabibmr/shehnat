import 'package:flutter/foundation.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'config.dart';
import 'demo/demo_app.dart';
import 'features/authentication/data/firebase_bootstrap.dart';
import 'features/authentication/data/repositories/firebase_session_repository.dart';
import 'features/authentication/domain/repositories/session_repository.dart';
import 'startup.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  usePathUrlStrategy();
  final prefs = await SharedPreferences.getInstance();
  runApp(
    DemoRoot(
      prefs: prefs,
      real: (_) => InvestorStartup(initialize: _initialize),
    ),
  );
}

// Kept across demo visits: Firebase must be initialised only once.
SessionRepository? _firebaseSession;

Future<Widget> _initialize() async {
  if (!validConfiguredInvestorApiOrigin) {
    return const InvestorConfigurationError();
  }
  // A compiled smoke artifact is deliberately disconnected. Integration tests
  // use debug/testing against disposable infrastructure or injected fixtures.
  if (investorEnvironment == InvestorEnvironment.testing && !kDebugMode) {
    return const InvestorConfigurationError();
  }
  var session = _firebaseSession;
  if (session == null) {
    final firebase = await initializeInvestorFirebase();
    session = firebase == null
        ? (devTokenEnabled ? null : const UnconfiguredSessionRepository())
        : _firebaseSession = FirebaseSessionRepository(firebase, apiBaseUrl);
  }
  return ShehnatInvestorApp(sessionRepository: session);
}
