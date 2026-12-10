import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:shehnat_investor/features/authentication/domain/repositories/session_repository.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:shehnat_investor/app.dart';
import 'package:shehnat_investor/config.dart';
import 'package:shehnat_investor/features/authentication/data/firebase_bootstrap.dart';
import 'package:shehnat_investor/features/authentication/data/repositories/firebase_session_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  usePathUrlStrategy();
  final firebase = await initializeInvestorFirebase();
  runApp(ShehnatInvestorApp(sessionRepository: firebase == null
      ? (kDebugMode ? null : const UnconfiguredSessionRepository()) : FirebaseSessionRepository(firebase, apiBaseUrl)));
}
