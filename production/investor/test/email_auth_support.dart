import 'dart:async';

import 'package:shehnat_investor/features/authentication/domain/repositories/session_repository.dart';

import 'investor_registration_test.dart' show RegistrationRepo;

const emailAccount = SessionAccount(
  accountId: 'customer',
  credential: 'token',
  providerUid: 'google-user',
);

/// Provider fake with both sign-in methods. `null` outcomes succeed.
class FakeEmailRepository extends RegistrationRepo
    implements EmailSessionRepository {
  Object? emailFailure;
  Object? checkFailure;
  Object? resendFailure;
  Object? resetFailure;
  Completer<SessionAccount>? pendingEmail;
  String? email;
  String? password;
  int signIns = 0;
  int registrations = 0;
  int resends = 0;
  int resets = 0;

  @override
  Future<SessionAccount> signInWithEmail({
    required String email,
    required String password,
  }) async {
    signIns++;
    this.email = email;
    this.password = password;
    if (emailFailure case final failure?) throw failure;
    if (pendingEmail case final pending?) return pending.future;
    uid = 'google-user';
    return emailAccount;
  }

  @override
  Future<void> registerWithEmail({
    required String email,
    required String password,
  }) async {
    registrations++;
    this.email = email;
    this.password = password;
    if (emailFailure case final failure?) throw failure;
    uid = 'google-user';
    throw EmailConfirmationRequired('google-user', email);
  }

  @override
  Future<void> resendEmailConfirmation(String providerUid) async {
    resends++;
    if (resendFailure case final failure?) throw failure;
  }

  @override
  Future<SessionAccount> checkEmailConfirmation(String providerUid) async {
    if (checkFailure case final failure?) throw failure;
    return emailAccount;
  }

  @override
  Future<void> sendPasswordReset(String email) async {
    resets++;
    this.email = email;
    if (resetFailure case final failure?) throw failure;
  }
}
