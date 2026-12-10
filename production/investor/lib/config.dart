import 'package:flutter/foundation.dart';

/// Production API origin. Android emulators need `http://10.0.2.2:8080`.
const apiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://localhost:8080',
);

/// Release builds hide the pasted-token field unless this define is set.
const allowDevToken = bool.fromEnvironment('ALLOW_DEV_TOKEN');

bool get devTokenEnabled => kDebugMode || allowDevToken;

/// Placeholder id so detail routes can be opened before discovery is wired.
const sampleListingId = '00000000-0000-7000-8000-000000000001';
