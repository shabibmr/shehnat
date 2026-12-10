class AppConfig {
  static const apiOrigin = String.fromEnvironment('API_BASE_URL');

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
