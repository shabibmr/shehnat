import 'package:flutter/foundation.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'config.dart';
import 'features/authentication/data/firebase_bootstrap.dart';
import 'features/authentication/data/repositories/firebase_session_repository.dart';
import 'features/authentication/domain/repositories/session_repository.dart';
import 'startup.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  usePathUrlStrategy();
  runApp(InvestorStartup(initialize: _initialize));
}

Future<Widget> _initialize() async {
  if (!validConfiguredInvestorApiOrigin) {
    return const InvestorConfigurationError();
  }
  // A compiled smoke artifact is deliberately disconnected. Integration tests
  // use debug/testing against disposable infrastructure or injected fixtures.
  if (investorEnvironment == InvestorEnvironment.testing && !kDebugMode) {
    return const InvestorConfigurationError();
  }
  final firebase = await initializeInvestorFirebase();
  final session = firebase == null
      ? (devTokenEnabled ? null : const UnconfiguredSessionRepository())
      : FirebaseSessionRepository(firebase, apiBaseUrl);
  return ShehnatInvestorApp(sessionRepository: session);
}
