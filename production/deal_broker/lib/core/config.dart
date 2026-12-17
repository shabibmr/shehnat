class AppConfig {
  static const apiOrigin = String.fromEnvironment('API_BASE_URL');
  /// Legal document code of the approved Deal Broker agreement (published via
  /// the legal document lifecycle). Empty means no approved agreement: broker
  /// registration submission stays disabled (fail closed).
  static const dealBrokerAgreementCode = String.fromEnvironment('DEAL_BROKER_AGREEMENT_CODE');

  static Uri parseOrigin(String value) {
    final uri = Uri.parse(value);
    if (uri.scheme != 'https' || uri.host.isEmpty ||
        uri.userInfo.isNotEmpty || uri.hasQuery || uri.hasFragment ||
        (uri.path.isNotEmpty && uri.path != '/')) {
      throw const FormatException('An HTTPS API origin is required');
    }
    return uri;
  }
}
