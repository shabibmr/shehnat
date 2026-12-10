import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_state.dart';

class Session {
  const Session({
    required this.token,
    required this.restoring,
    required this.equityPreview,
  });

  const Session.signedOut({this.restoring = false})
    : token = null,
      equityPreview = false;

  const Session.signedIn(this.token, {this.equityPreview = false})
    : restoring = false;

  final String? token;
  final bool restoring;
  final bool equityPreview;

  bool get signedIn => token != null && token!.isNotEmpty;
  bool get equityAccess => signedIn && equityPreview;
}

Session sessionFromAuth(AuthState value) => switch (value) {
    AuthAuthenticated(:final account, :final equityPreview)
        when account.credential.isNotEmpty =>
      Session.signedIn(account.credential, equityPreview: equityPreview),
    AuthInitial() || AuthLoading() => const Session.signedOut(restoring: true),
    _ => const Session.signedOut(),
  };
