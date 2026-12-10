/// Session persistence and server validation boundary.
/// Implementations must validate a credential before returning an account.
abstract interface class SessionRepository {
  Future<SessionAccount?> restore();
  Future<SessionAccount> authenticate(String credential);
  Future<void> signOut();
}

final class SessionAccount {
  const SessionAccount({required this.accountId});
  final String accountId;
}
