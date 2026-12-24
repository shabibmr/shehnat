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

/// Email and password sign-in through the same provider session (POL-01).
/// The provider refuses every call until its Email/Password method is enabled.
abstract interface class EmailSessionRepository implements ObservableGoogleSessionRepository {
  Future<SessionAccount> signInWithEmail({required String email, required String password});

  /// Creates the login and sends the confirmation email. Always ends in
  /// [EmailConfirmationRequired] or [SignInFailure]; it never opens a session.
  Future<void> registerWithEmail({required String email, required String password});

  Future<void> resendEmailConfirmation(String providerUid);

  /// Re-reads the provider's own record; throws [EmailConfirmationRequired]
  /// while the address is still unconfirmed.
  Future<SessionAccount> checkEmailConfirmation(String providerUid);

  /// Completes the same way whether or not an account uses [email].
  Future<void> sendPasswordReset(String email);
}

final class EmailConfirmationRequired implements Exception {
  const EmailConfirmationRequired(this.providerUid, this.email, {this.sendFailed = false});
  final String providerUid;
  final String email;
  final bool sendFailed;
}

/// Reasons a person can act on. Anything else stays a generic failure.
enum SignInFailureReason {
  wrongCredentials,
  invalidEmail,
  weakPassword,
  emailNotAccepted,
  emailUnconfirmed,
  accountDisabled,
  notInvestorAccount,
  otherMethod,
  methodUnavailable,
  popupBlocked,
  tooManyAttempts,
  connection,
}

final class SignInFailure implements Exception {
  const SignInFailure(this.reason);
  final SignInFailureReason reason;
}
