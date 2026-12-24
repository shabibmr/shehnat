import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_investor/features/authentication/domain/repositories/session_repository.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_event.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_state.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/session/session.dart';

import 'email_auth_support.dart';
import 'google_auth_bloc_test.dart' show FakeGoogleRepository;

const signIn = AuthEmailSignInRequested(
  email: ' ada@example.test ',
  password: ' secret ',
);
const register = AuthEmailRegistrationRequested(
  email: 'ada@example.test',
  password: 'secret',
);

void main() {
  const copy = InvestorStrings();
  late FakeEmailRepository repo;
  late AuthBloc bloc;

  setUp(() {
    repo = FakeEmailRepository()..uid = null;
    bloc = AuthBloc(repo);
  });
  tearDown(() async {
    await bloc.close();
    await repo.changes.close();
  });

  Future<T> after<T extends AuthState>(AuthEvent event) async {
    final state = bloc.stream.firstWhere((state) => state is T);
    bloc.add(event);
    return await state as T;
  }

  test('email sign-in trims the address only and opens one verified session', () async {
    await after<AuthAuthenticated>(signIn);
    expect(repo.email, 'ada@example.test');
    expect(repo.password, ' secret ');
    expect(bloc.isCurrentSession(emailAccount), isTrue);
  });

  test('every named refusal has its own message for both methods', () async {
    final messages = <String>{};
    for (final reason in SignInFailureReason.values) {
      repo
        ..emailFailure = SignInFailure(reason)
        ..failure = SignInFailure(reason);
      final email = await after<AuthFailure>(signIn);
      final google = await after<AuthFailure>(const AuthGoogleRequested());
      expect(google.message, email.message);
      expect(email.message, isNot(copy.unableToCompleteTheSession));
      messages.add(email.message);
    }
    expect(messages, hasLength(SignInFailureReason.values.length));
    repo.emailFailure = StateError('private provider detail');
    expect(
      (await after<AuthFailure>(signIn)).message,
      copy.unableToCompleteTheSession,
    );
  });

  test('repeated taps start one command, whichever method they use', () async {
    repo.pendingEmail = Completer();
    final done = bloc.stream.firstWhere((state) => state is AuthAuthenticated);
    bloc
      ..add(signIn)
      ..add(signIn)
      ..add(register)
      ..add(const AuthGoogleRequested());
    await pumpEventQueue();
    repo.uid = 'google-user';
    repo.pendingEmail!.complete(emailAccount);
    await done;
    await pumpEventQueue();
    expect(repo.signIns, 1);
    expect(repo.registrations, 0);
  });

  test('a late reply after an account switch never opens the old session', () async {
    repo.pendingEmail = Completer();
    bloc.add(signIn);
    await pumpEventQueue();
    repo.uid = 'different';
    repo.changes.add('different');
    await pumpEventQueue();
    repo.pendingEmail!.complete(emailAccount);
    await pumpEventQueue();
    expect(bloc.state, isNot(isA<AuthAuthenticated>()));
    expect(sessionFromAuth(bloc.state).signedIn, isFalse);
  });

  test('a late reply after sign-out never opens a session', () async {
    repo.pendingEmail = Completer();
    bloc.add(signIn);
    await pumpEventQueue();
    bloc.add(const AuthSignOutRequested());
    repo.pendingEmail!.complete(emailAccount);
    await pumpEventQueue();
    expect(bloc.state, isA<AuthSignedOut>());
    expect(repo.logouts, greaterThan(0));
  });

  test('a login revoked during a tap is explained', () async {
    repo
      ..emailFailure = const SessionRevoked()
      ..failure = const SessionRevoked();
    expect((await after<AuthFailure>(signIn)).message, copy.signInEnded);
    expect(
      (await after<AuthFailure>(const AuthGoogleRequested())).message,
      copy.signInEnded,
    );
  });

  test('registration waits for confirmation, resends, then continues', () async {
    final waiting = await after<AuthEmailConfirmationRequired>(register);
    expect(waiting.email, 'ada@example.test');
    expect(sessionFromAuth(waiting).signedIn, isFalse);

    repo.checkFailure = const EmailConfirmationRequired(
      'google-user',
      'ada@example.test',
    );
    bloc.add(const AuthEmailConfirmationChecked());
    await pumpEventQueue();
    expect(
      (bloc.state as AuthEmailConfirmationRequired).error,
      copy.emailStillUnconfirmed,
    );

    bloc
      ..add(const AuthEmailConfirmationResent())
      ..add(const AuthEmailConfirmationResent());
    await pumpEventQueue();
    expect(repo.resends, 1);
    expect(
      (bloc.state as AuthEmailConfirmationRequired).notice,
      copy.confirmationSentAgain,
    );

    repo.resendFailure = const SignInFailure(
      SignInFailureReason.tooManyAttempts,
    );
    bloc.add(const AuthEmailConfirmationResent());
    await pumpEventQueue();
    expect(
      (bloc.state as AuthEmailConfirmationRequired).error,
      copy.signInFailure('tooManyAttempts'),
    );

    repo.checkFailure = const RegistrationRequired('google-user');
    await after<AuthRegistrationRequired>(const AuthEmailConfirmationChecked());
  });

  test('a confirmed address with a profile signs in', () async {
    await after<AuthEmailConfirmationRequired>(register);
    await after<AuthAuthenticated>(const AuthEmailConfirmationChecked());
  });

  test('an account switch closes the confirmation screen', () async {
    await after<AuthEmailConfirmationRequired>(register);
    repo.uid = 'different';
    repo.changes.add('different');
    await pumpEventQueue();
    expect(bloc.state, isNot(isA<AuthEmailConfirmationRequired>()));
    bloc.add(const AuthEmailConfirmationChecked());
    await pumpEventQueue();
    expect(sessionFromAuth(bloc.state).signedIn, isFalse);
  });

  test('password reset settles without a session', () async {
    await after<AuthPasswordResetSent>(
      const AuthPasswordResetRequested(' ada@example.test '),
    );
    expect(repo.email, 'ada@example.test');
    expect(sessionFromAuth(bloc.state).signedIn, isFalse);
    expect(sessionFromAuth(bloc.state).restoring, isFalse);
  });

  test('a repository without email fails closed', () async {
    final google = FakeGoogleRepository()..uid = null;
    final other = AuthBloc(google);
    final failed = other.stream.firstWhere((state) => state is AuthFailure);
    other.add(signIn);
    expect(
      ((await failed) as AuthFailure).message,
      copy.signInFailure('methodUnavailable'),
    );
    await other.close();
    await google.changes.close();
  });
}
