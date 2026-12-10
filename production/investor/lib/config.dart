import 'package:flutter/foundation.dart';

/// Production API origin. Android emulators need `http://10.0.2.2:8080`.
const apiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://localhost:8080',
);

/// Pasted tokens are debug-only, never enabled in release builds.
bool get devTokenEnabled => kDebugMode;

/// Placeholder id so detail routes can be opened before discovery is wired.
const sampleListingId = '00000000-0000-7000-8000-000000000001';
