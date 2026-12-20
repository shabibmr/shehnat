/// Session persistence and server validation boundary.
/// Implementations must validate a credential before returning an account.
abstract interface class SessionRepository {
  Future<SessionAccount?> restore();
  Future<SessionAccount> authenticate(String credential);
  Future<void> signOut();
}

final class SessionAccount {
  const SessionAccount({required this.accountId, this.credential = '', this.providerUid});
  final String accountId;
  final String credential;
  final String? providerUid;
}

/// Capability for interactive provider authentication and fresh API credentials.
abstract interface class GoogleSessionRepository implements SessionRepository {
  Future<SessionAccount> signInWithGoogle();
  Future<String> freshCredential(SessionAccount account);
}

/// Provider lifecycle capability, separate from debug/test repositories.
abstract interface class ObservableGoogleSessionRepository implements GoogleSessionRepository {
  Stream<String?> get identityChanges;
  String? get currentIdentity;
}

final class GoogleSignInCancelled implements Exception {
  const GoogleSignInCancelled();
}

final class RegistrationRequired implements Exception {
  const RegistrationRequired(this.providerUid);
  final String providerUid;
}

/// A temporary transport or service failure during saved-session verification.
final class TransientSessionRestoreFailure implements Exception {
  const TransientSessionRestoreFailure();
}

/// The persisted logout fence could not be checked or cleared. No restore or
/// interactive sign-in may bypass cleanup.
final class PendingSessionLogoutRecovery implements Exception {
  const PendingSessionLogoutRecovery();
}

/// A definitive loss of provider credentials, not a transient network error.
final class SessionRevoked implements Exception {
  const SessionRevoked();
}

/// Release builds with missing provider configuration cannot restore debug credentials.
final class UnconfiguredSessionRepository implements SessionRepository {
  const UnconfiguredSessionRepository();
  @override
  Future<SessionAccount?> restore() async => null;
  @override
  Future<SessionAccount> authenticate(String credential) async => throw StateError('Sign-in unavailable');
  @override
  Future<void> signOut() async {}
}

/// Registration requires an already verified, eligible provider identity.
abstract interface class InvestorRegistrationRepository implements ObservableGoogleSessionRepository {
  Future<SessionAccount> registerInvestor({required String providerUid, required String firstName, required String displayName});
}
