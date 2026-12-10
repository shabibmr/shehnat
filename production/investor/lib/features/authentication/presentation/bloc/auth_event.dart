import '../../domain/repositories/session_repository.dart';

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

/// Only invalidates the exact session that produced the definitive failure.
final class AuthSessionRevoked extends AuthEvent {
  const AuthSessionRevoked(this.account);
  final SessionAccount account;
}

final class AuthRegistrationSubmitted extends AuthEvent {
  const AuthRegistrationSubmitted({required this.firstName, required this.displayName});
  final String firstName;
  final String displayName;
}
