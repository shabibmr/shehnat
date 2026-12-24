import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shehnat_investor/features/authentication/data/repositories/firebase_session_repository.dart';
import 'package:shehnat_investor/features/authentication/domain/repositories/session_repository.dart';

class _Info extends Fake implements UserInfo {
  _Info(this.providerId);
  @override
  final String providerId;
}

class _Token extends Fake implements IdTokenResult {
  @override
  String? get token => 'token';
  @override
  DateTime? get issuedAtTime => DateTime.now();
}

class _User extends Fake implements User {
  _User();

  @override
  bool emailVerified = false;
  bool confirmedAtProvider = false;
  int sent = 0;
  int forcedTokens = 0;
  FirebaseAuthException? sendFailure;
  @override
  String get uid => 'user-1';
  @override
  String? get email => 'ada@example.test';
  @override
  List<UserInfo> get providerData => [_Info('password')];
  @override
  Future<void> reload() async => emailVerified = confirmedAtProvider;
  @override
  Future<void> sendEmailVerification([ActionCodeSettings? settings]) async {
    sent++;
    if (sendFailure case final failure?) throw failure;
  }

  @override
  Future<IdTokenResult> getIdTokenResult([bool forceRefresh = false]) async {
    if (forceRefresh) forcedTokens++;
    return _Token();
  }
}

class _Credential extends Fake implements UserCredential {
  _Credential(this.user);
  @override
  final User? user;
}

class _Auth extends Fake implements FirebaseAuth {
  _Auth(this.user);
  final _User user;
  FirebaseAuthException? failure;
  String? resetEmail;
  @override
  User? currentUser;

  Future<UserCredential> _signIn() async {
    if (failure case final failure?) throw failure;
    currentUser = user;
    return _Credential(user);
  }

  @override
  Future<UserCredential> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) => _signIn();
  @override
  Future<UserCredential> createUserWithEmailAndPassword({
    required String email,
    required String password,
  }) => _signIn();
  @override
  Future<UserCredential> signInWithProvider(AuthProvider provider) => _signIn();
  @override
  Future<void> sendPasswordResetEmail({
    required String email,
    ActionCodeSettings? actionCodeSettings,
  }) async {
    resetEmail = email;
    if (failure case final failure?) throw failure;
  }

  @override
  Stream<User?> authStateChanges() => Stream.value(currentUser);
  @override
  Future<void> signOut() async => currentUser = null;
}

Matcher failsWith(SignInFailureReason reason) => throwsA(
  isA<SignInFailure>().having((failure) => failure.reason, 'reason', reason),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _User user;
  late _Auth auth;
  late List<String> requests;
  late Map<String, http.Response> replies;

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    user = _User();
    auth = _Auth(user);
    requests = [];
    replies = {
      '/api/v1/me': http.Response(
        jsonEncode({
          'id': 'account-1',
          'accountType': 'customer',
          'partyId': 'party-1',
          'permissions': <String>[],
        }),
        200,
      ),
    };
  });

  FirebaseSessionRepository repository() => FirebaseSessionRepository(
    auth,
    'https://example.test',
    httpClient: MockClient((request) async {
      requests.add(request.url.path);
      return replies[request.url.path] ?? http.Response('{}', 404);
    }),
  );
  http.Response refused(String code) =>
      http.Response(jsonEncode({'code': code}), 403);
  Future<SessionAccount> signIn(FirebaseSessionRepository repo) =>
      repo.signInWithEmail(email: 'ada@example.test', password: 'secret');

  test('register, confirm the email and sign in', () async {
    final repo = repository();
    await expectLater(
      repo.registerWithEmail(email: 'ada@example.test', password: 'secret'),
      throwsA(
        isA<EmailConfirmationRequired>()
            .having((e) => e.email, 'email', 'ada@example.test')
            .having((e) => e.sendFailed, 'sendFailed', isFalse),
      ),
    );
    expect(user.sent, 1);
    await expectLater(
      repo.checkEmailConfirmation('user-1'),
      throwsA(isA<EmailConfirmationRequired>()),
    );
    expect(requests, isEmpty, reason: 'no session before confirmation');

    user.confirmedAtProvider = true;
    final account = await repo.checkEmailConfirmation('user-1');
    expect(account.accountId, 'account-1');
    expect(user.forcedTokens, 1, reason: 'the old token still says unverified');
    expect((await signIn(repo)).providerUid, 'user-1');
  });

  test('a failed confirmation email is reported and can be sent again', () async {
    final repo = repository();
    user.sendFailure = FirebaseAuthException(code: 'too-many-requests');
    await expectLater(
      repo.registerWithEmail(email: 'ada@example.test', password: 'secret'),
      throwsA(
        isA<EmailConfirmationRequired>().having(
          (e) => e.sendFailed,
          'sendFailed',
          isTrue,
        ),
      ),
    );
    await expectLater(
      repo.resendEmailConfirmation('user-1'),
      failsWith(SignInFailureReason.tooManyAttempts),
    );
    user.sendFailure = null;
    await repo.resendEmailConfirmation('user-1');
    expect(user.sent, 3);
  });

  test('an unconfirmed password login never reaches the backend, even on restore', () async {
    final repo = repository();
    await expectLater(signIn(repo), throwsA(isA<EmailConfirmationRequired>()));
    await expectLater(repo.restore(), throwsA(isA<EmailConfirmationRequired>()));
    expect(requests, isEmpty);
  });

  test('a confirmed address without a profile continues to registration', () async {
    user.confirmedAtProvider = true;
    replies['/api/v1/me'] = refused('account_not_active');
    replies['/api/v1/auth/registration-eligibility'] = http.Response(
      '{"eligible":true}',
      200,
    );
    await expectLater(
      signIn(repository()),
      throwsA(isA<RegistrationRequired>()),
    );
  });

  test('a disabled account is named after either sign-in method', () async {
    user.confirmedAtProvider = true;
    replies['/api/v1/me'] = refused('account_not_active');
    replies['/api/v1/auth/registration-eligibility'] = http.Response(
      '{"eligible":false}',
      200,
    );
    await expectLater(
      signIn(repository()),
      failsWith(SignInFailureReason.accountDisabled),
    );
    await expectLater(
      repository().signInWithGoogle(),
      failsWith(SignInFailureReason.accountDisabled),
    );
  });

  test('a staff login is refused by name', () async {
    user.confirmedAtProvider = true;
    replies['/api/v1/me'] = http.Response(
      '{"id":"s","accountType":"staff","permissions":[]}',
      200,
    );
    await expectLater(
      signIn(repository()),
      failsWith(SignInFailureReason.notInvestorAccount),
    );
  });

  for (final MapEntry(key: code, value: reason) in {
    'user-not-found': SignInFailureReason.wrongCredentials,
    'wrong-password': SignInFailureReason.wrongCredentials,
    'invalid-credential': SignInFailureReason.wrongCredentials,
    'invalid-email': SignInFailureReason.invalidEmail,
    'weak-password': SignInFailureReason.weakPassword,
    'email-already-in-use': SignInFailureReason.emailNotAccepted,
    'user-disabled': SignInFailureReason.accountDisabled,
    'account-exists-with-different-credential': SignInFailureReason.otherMethod,
    'operation-not-allowed': SignInFailureReason.methodUnavailable,
    'too-many-requests': SignInFailureReason.tooManyAttempts,
    'network-request-failed': SignInFailureReason.connection,
  }.entries) {
    test('provider refusal $code becomes ${reason.name}', () async {
      auth.failure = FirebaseAuthException(code: code);
      final repo = repository();
      await expectLater(signIn(repo), failsWith(reason));
      await expectLater(repo.signInWithGoogle(), failsWith(reason));
      await expectLater(
        repo.registerWithEmail(email: 'ada@example.test', password: 'secret'),
        failsWith(reason),
      );
      expect(requests, isEmpty);
    });
  }

  test('password reset ends the same way for known and unknown addresses', () async {
    final repo = repository();
    await repo.sendPasswordReset('ada@example.test');
    for (final code in ['user-not-found', 'user-disabled']) {
      auth.failure = FirebaseAuthException(code: code);
      await repo.sendPasswordReset('nobody@example.test');
    }
    expect(auth.resetEmail, 'nobody@example.test');
    auth.failure = FirebaseAuthException(code: 'network-request-failed');
    await expectLater(
      repo.sendPasswordReset('ada@example.test'),
      failsWith(SignInFailureReason.connection),
    );
  });

  test('a different signed-in person cannot use an old confirmation', () async {
    auth.currentUser = user;
    final repo = repository();
    await expectLater(
      () async => repo.resendEmailConfirmation('someone-else'),
      throwsA(isA<SessionRevoked>()),
    );
    await expectLater(
      () async => repo.checkEmailConfirmation('someone-else'),
      throwsA(isA<SessionRevoked>()),
    );
    expect(user.sent, 0);
  });
}
