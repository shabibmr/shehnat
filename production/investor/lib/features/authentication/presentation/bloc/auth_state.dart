import '../../domain/repositories/session_repository.dart';

sealed class AuthState {
  const AuthState();
}

final class AuthInitial extends AuthState {
  const AuthInitial();
}

final class AuthLoading extends AuthState {
  const AuthLoading();
}

final class AuthSignedOut extends AuthState {
  const AuthSignedOut();
}

final class AuthAuthenticated extends AuthState {
  const AuthAuthenticated(this.account, {this.equityPreview = false});
  final SessionAccount account;
  final bool equityPreview;
}

final class AuthFailure extends AuthState {
  const AuthFailure(this.message, {this.logoutPending = false});
  final String message;
  final bool logoutPending;
}

final class AuthRegistrationRequired extends AuthState {
  const AuthRegistrationRequired(this.providerUid, {this.error, this.submitting = false});
  final String? error;
  final bool submitting;
  final String providerUid;
}
