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
