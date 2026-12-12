import 'package:flutter/foundation.dart';

enum InvestorEnvironment { development, testing, staging, production }

const _environmentName = String.fromEnvironment('INVESTOR_ENVIRONMENT');
const _configuredApiBaseUrl = String.fromEnvironment('API_BASE_URL');
const _approvedApiOrigin = String.fromEnvironment(
  'INVESTOR_APPROVED_API_ORIGIN',
);
const approvedFirebaseProject = String.fromEnvironment(
  'INVESTOR_APPROVED_FIREBASE_PROJECT',
);

InvestorEnvironment? get investorEnvironment {
  if (_environmentName.isEmpty && kDebugMode) {
    return InvestorEnvironment.development;
  }
  for (final environment in InvestorEnvironment.values) {
    if (environment.name == _environmentName) return environment;
  }
  return null;
}

/// An absent or invalid value is rejected before the app constructs a client.
String get apiBaseUrl {
  if (_configuredApiBaseUrl.isEmpty && devTokenEnabled) {
    return 'http://localhost:8080';
  }
  return _configuredApiBaseUrl;
}

bool get devTokenEnabled =>
    kDebugMode && investorEnvironment == InvestorEnvironment.development;

bool validInvestorApiOrigin(
  String value, {
  required InvestorEnvironment? environment,
  required bool debug,
  required String approvedOrigin,
}) {
  final uri = Uri.tryParse(value);
  if (environment == null ||
      uri == null ||
      !uri.hasAuthority ||
      uri.host.isEmpty ||
      uri.userInfo.isNotEmpty ||
      uri.hasQuery ||
      uri.hasFragment ||
      (uri.path.isNotEmpty && uri.path != '/')) {
    return false;
  }

  if (debug &&
      (environment == InvestorEnvironment.development ||
          environment == InvestorEnvironment.testing)) {
    return (uri.scheme == 'https' || uri.scheme == 'http') &&
        (value == uri.origin || value == '${uri.origin}/');
  }
  if (environment == InvestorEnvironment.development ||
      value != approvedOrigin ||
      !RegExp(r'^https://[a-z0-9.-]+$').hasMatch(value)) {
    return false;
  }
  if (environment == InvestorEnvironment.testing) {
    return value == 'https://investor-api.invalid';
  }
  final host = uri.host;
  return RegExp(r'^(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z]{2,63}$')
          .hasMatch(host) &&
      ![
        'localhost',
        'local',
        'invalid',
        'test',
        'example',
        'internal',
      ].contains(host.split('.').last);
}

bool get validConfiguredInvestorApiOrigin => validInvestorApiOrigin(
  apiBaseUrl,
  environment: investorEnvironment,
  debug: kDebugMode,
  approvedOrigin: _approvedApiOrigin,
);
