import '../domain/repositories/session_repository.dart';

/// Injectable credential policy independent of the Firebase SDK.
final class ProviderToken {
  const ProviderToken(this.value, this.issuedAt);
  final String? value;
  final DateTime? issuedAt;
}

Future<String> freshProviderToken({
  required String uid,
  required String? Function() currentIdentity,
  required Future<ProviderToken> Function(bool force) read,
  required DateTime Function() now,
  bool force = false,
}) async {
  void checkIdentity() {
    if (currentIdentity() != uid) throw const SessionRevoked();
  }
  checkIdentity();
  var result = await read(force);
  checkIdentity();
  final issued = result.issuedAt;
  if (!force && (issued == null ||
      now().difference(issued) >= const Duration(minutes: 10) ||
      issued.isAfter(now().add(const Duration(seconds: 30))))) {
    result = await read(true);
    checkIdentity();
  }
  final token = result.value;
  final refreshedAt = result.issuedAt;
  if (token == null || token.isEmpty || refreshedAt == null ||
      now().difference(refreshedAt) >= const Duration(minutes: 10) ||
      refreshedAt.isAfter(now().add(const Duration(seconds: 30)))) {
    throw const SessionRevoked();
  }
  return token;
}
