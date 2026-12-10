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

/// Local debug preview only; never grants backend permissions.
final class AuthEquityPreviewChanged extends AuthEvent {
  const AuthEquityPreviewChanged(this.enabled);
  final bool enabled;
}

final class AuthGoogleRequested extends AuthEvent {
  const AuthGoogleRequested();
}

final class AuthIdentityChanged extends AuthEvent {
  const AuthIdentityChanged(this.uid);
  final String? uid;
}
