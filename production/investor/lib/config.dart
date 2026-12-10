import 'package:flutter/foundation.dart';

/// Production API origin. Android emulators need `http://10.0.2.2:8080`.
const apiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://localhost:8080',
);

/// Pasted credentials are never available in distributed release builds.
bool get devTokenEnabled => kDebugMode;
