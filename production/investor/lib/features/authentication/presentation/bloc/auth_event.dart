sealed class AuthEvent {
  const AuthEvent();
}

final class AuthRestoreRequested extends AuthEvent {
  const AuthRestoreRequested();
}

final class AuthCredentialSubmitted extends AuthEvent {
  const AuthCredentialSubmitted(this.credential);
  final String credential;
}

final class AuthSignOutRequested extends AuthEvent {
  const AuthSignOutRequested();
}
