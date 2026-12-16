import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_state.dart';

class Session {
  const Session({
    required this.token,
    required this.restoring,
    required this.equityPreview,
    this.registrationRequired = false,
  });

  const Session.signedOut({this.restoring = false, this.registrationRequired = false})
    : token = null,
      equityPreview = false;

  const Session.signedIn(this.token, {this.equityPreview = false})
    : restoring = false, registrationRequired = false;

  final String? token;
  final bool restoring;
  final bool equityPreview;
  final bool registrationRequired;

  bool get signedIn => token != null && token!.isNotEmpty;
  bool get equityAccess => signedIn && equityPreview;
}

Session sessionFromAuth(AuthState value) => switch (value) {
    AuthAuthenticated(:final account, :final equityPreview)
        when account.credential.isNotEmpty =>
      Session.signedIn(account.credential, equityPreview: equityPreview),
    AuthRegistrationRequired() => const Session.signedOut(registrationRequired: true),
    AuthInitial() || AuthLoading() => const Session.signedOut(restoring: true),
    _ => const Session.signedOut(),
  };
