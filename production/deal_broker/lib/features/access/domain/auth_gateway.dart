/// Provider-neutral authentication boundary (DBR-009). The Firebase SDK is
/// confined to the data layer so session policy can be tested without it.
final class ProviderToken {
  const ProviderToken(this.value, this.issuedAt);
  final String? value;
  final DateTime? issuedAt;
}

/// The user closed or cancelled the Google provider flow. Not an error state.
final class GoogleSignInCancelled implements Exception {
  const GoogleSignInCancelled();
}

/// The provider identity changed, was disabled or its token was revoked.
final class ProviderSessionRevoked implements Exception {
  const ProviderSessionRevoked();
}

abstract interface class AuthGateway {
  /// Emits the provider uid (or null) whenever the signed-in identity changes.
  Stream<String?> get identityChanges;
  String? get currentUid;

  /// Runs Google sign-in and returns the signed-in provider uid.
  /// Throws [GoogleSignInCancelled] when the user dismisses the flow.
  Future<String> signInWithGoogle();

  /// Reads the provider ID token for [uid]. Throws [ProviderSessionRevoked]
  /// when [uid] is no longer the current identity or the token is revoked.
  Future<ProviderToken> readToken(String uid, {required bool force});

  Future<void> signOut();
}

/// Durable logout fence. Only a marker is stored; never credentials.
abstract interface class LogoutMarkerStore {
  Future<bool> read();
  Future<void> write();
  Future<void> clear();
}
