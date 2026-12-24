import 'package:firebase_auth/firebase_auth.dart';
import 'package:shehnat_investor/api/api_client.dart';

import '../domain/repositories/session_repository.dart';
import 'restore_failure.dart';

/// Null means the cause is unknown and must stay a generic failure.
SignInFailure? signInFailureFor(Object error) {
  final reason = switch (error) {
    FirebaseAuthException(:final code) => switch (code) {
      'invalid-credential' ||
      'invalid-login-credentials' ||
      'wrong-password' ||
      'user-not-found' => SignInFailureReason.wrongCredentials,
      'invalid-email' => SignInFailureReason.invalidEmail,
      'weak-password' ||
      'password-does-not-meet-requirements' => SignInFailureReason.weakPassword,
      'email-already-in-use' => SignInFailureReason.emailNotAccepted,
      'user-disabled' => SignInFailureReason.accountDisabled,
      'account-exists-with-different-credential' =>
        SignInFailureReason.otherMethod,
      'operation-not-allowed' => SignInFailureReason.methodUnavailable,
      'popup-blocked' => SignInFailureReason.popupBlocked,
      'too-many-requests' => SignInFailureReason.tooManyAttempts,
      'network-request-failed' => SignInFailureReason.connection,
      _ => null,
    },
    ApiException(status: 403, code: 'account_not_active') =>
      SignInFailureReason.accountDisabled,
    ApiException(status: 403, code: 'verified_email_required') =>
      SignInFailureReason.emailUnconfirmed,
    ApiException(status: 403, code: 'customer_required') =>
      SignInFailureReason.notInvestorAccount,
    _ when isTransientRestoreTransportFailure(error) =>
      SignInFailureReason.connection,
    _ => null,
  };
  return reason == null ? null : SignInFailure(reason);
}
