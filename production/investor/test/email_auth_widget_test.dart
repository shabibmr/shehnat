import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/features/authentication/domain/repositories/session_repository.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_event.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_state.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/screens/auth_pages.dart';

import 'auth_onboarding_test.dart' show frame;
import 'email_auth_support.dart';

void main() {
  const copy = InvestorStrings();
  late FakeEmailRepository repo;
  late AuthBloc bloc;

  Future<void> open(
    WidgetTester tester,
    Widget page, {
    Size size = const Size(390, 844),
    double scale = 1,
    bool mint = false,
  }) async {
    repo = FakeEmailRepository()..uid = null;
    bloc = AuthBloc(repo)..add(const AuthRestoreRequested());
    addTearDown(repo.changes.close);
    addTearDown(bloc.close);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(frame(repo, bloc, page, scale: scale, mint: mint));
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String label) async {
    final target = find.text(label).last;
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  Future<void> enter(WidgetTester tester, String key, String value) async {
    final field = find.byKey(Key(key));
    await tester.ensureVisible(field);
    await tester.enterText(field, value);
    await tester.pump();
  }

  testWidgets('both methods are offered and no phone code, PIN or biometrics', (
    tester,
  ) async {
    for (final page in [
      const WelcomePage(),
      const LoginPage(),
      const RegisterPage(),
    ]) {
      await open(tester, page);
      expect(
        find.textContaining(RegExp('with Google')),
        findsWidgets,
        reason: '$page',
      );
      expect(
        find.textContaining(RegExp('with email')),
        page is LoginPage ? findsNothing : findsWidgets,
        reason: '$page',
      );
      expect(
        find.textContaining(
          RegExp(r'\b(phone|sms|otp|pin|passcode|biometric|face id|fingerprint)\b',
              caseSensitive: false),
        ),
        findsNothing,
      );
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets('invalid entries never reach the provider', (tester) async {
    await open(tester, const WelcomePage());
    await tap(tester, copy.signInWithEmail);
    await tap(tester, copy.signIn);
    expect(find.text(copy.enterYourEmail), findsOneWidget);
    expect(find.text(copy.enterYourPassword), findsOneWidget);
    expect(repo.signIns, 0);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a wrong password keeps the address, clears the password and can be retried', (
    tester,
  ) async {
    await open(tester, const WelcomePage());
    await tap(tester, copy.signInWithEmail);
    await enter(tester, 'sign-in-email', 'ada@example.test');
    // The keyboard must not rebuild the form and lose what was typed.
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    await enter(tester, 'sign-in-password', 'wrong');
    tester.view.resetViewInsets();
    await tester.pumpAndSettle();
    repo.emailFailure = const SignInFailure(
      SignInFailureReason.wrongCredentials,
    );
    await tap(tester, copy.signIn);
    expect(repo.password, 'wrong');
    expect(find.text(copy.signInFailure('wrongCredentials')), findsOneWidget);
    expect(find.text('ada@example.test'), findsOneWidget);
    expect(find.text('wrong'), findsNothing);
    repo.emailFailure = null;
    await enter(tester, 'sign-in-password', 'right');
    await tap(tester, copy.signIn);
    expect(bloc.state, isA<AuthAuthenticated>());
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('every control is locked while a sign-in is running', (
    tester,
  ) async {
    await open(tester, const WelcomePage());
    await tap(tester, copy.signInWithEmail);
    await enter(tester, 'sign-in-email', 'ada@example.test');
    await enter(tester, 'sign-in-password', 'secret');
    repo.pendingEmail = Completer();
    final submit = find.text(copy.signIn);
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.tap(submit);
    await tester.pump();
    await tester.pump();
    expect(repo.signIns, 1);
    for (final field in tester.widgetList<TextField>(find.byType(TextField))) {
      expect(field.enabled, isFalse);
    }
    repo.uid = 'google-user';
    repo.pendingEmail!.complete(emailAccount);
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('register, confirm the email and continue', (tester) async {
    await open(tester, const RegisterPage());
    await enter(tester, 'register-email', 'ada@example.test');
    await enter(tester, 'register-password', 'one');
    await enter(tester, 'register-password-confirmation', 'two');
    await tap(tester, copy.createAccountWithEmail);
    expect(find.text(copy.passwordsDoNotMatch), findsOneWidget);
    expect(repo.registrations, 0);
    await enter(tester, 'register-password-confirmation', 'one');
    await tap(tester, copy.createAccountWithEmail);
    expect(
      find.text(copy.confirmYourEmailBody('ada@example.test')),
      findsOneWidget,
    );
    repo.checkFailure = const EmailConfirmationRequired(
      'google-user',
      'ada@example.test',
    );
    await tap(tester, copy.iConfirmedMyEmail);
    expect(find.text(copy.emailStillUnconfirmed), findsOneWidget);
    await tap(tester, copy.resendConfirmation);
    expect(find.text(copy.confirmationSentAgain), findsOneWidget);
    repo.checkFailure = const RegistrationRequired('google-user');
    await tap(tester, copy.iConfirmedMyEmail);
    expect(find.byKey(const Key('registration-first-name')), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('reset shows one message that does not reveal an account', (
    tester,
  ) async {
    await open(tester, const WelcomePage());
    await tap(tester, copy.signInWithEmail);
    await enter(tester, 'sign-in-email', 'ada@example.test');
    await tap(tester, copy.forgotPassword);
    expect(find.text('ada@example.test'), findsOneWidget);
    await tap(tester, copy.sendResetLink);
    expect(repo.resets, 1);
    expect(find.text(copy.resetLinkSent), findsOneWidget);
    repo.resetFailure = const SignInFailure(SignInFailureReason.connection);
    await tap(tester, copy.sendResetLink);
    expect(find.text(copy.resetLinkSent), findsNothing);
    expect(find.text(copy.signInFailure('connection')), findsOneWidget);
    await tap(tester, copy.backToSignIn);
    expect(find.byKey(const Key('sign-in-password')), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('another account can be used from the confirmation screen', (
    tester,
  ) async {
    await open(tester, const WelcomePage());
    await tap(tester, copy.signInWithEmail);
    await enter(tester, 'sign-in-email', 'ada@example.test');
    await enter(tester, 'sign-in-password', 'secret');
    repo
      ..uid = 'google-user'
      ..emailFailure = const EmailConfirmationRequired(
        'google-user',
        'ada@example.test',
      );
    await tap(tester, copy.signIn);
    expect(find.text(copy.confirmYourEmail), findsOneWidget);
    await tap(tester, copy.useAnotherAccount);
    expect(repo.logouts, 1);
    expect(find.text(copy.confirmYourEmail), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  for (final width in [320.0, 390.0, 768.0, 1200.0]) {
    testWidgets('email screens fit ${width.toInt()} px with 200% text', (
      tester,
    ) async {
      for (final mint in [false, true]) {
        final semantics = tester.ensureSemantics();
        await open(
          tester,
          const WelcomePage(),
          size: Size(width, 800),
          scale: 2,
          mint: mint,
        );
        expect(tester.takeException(), isNull);
        await tap(tester, copy.signInWithEmail);
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await tap(tester, copy.forgotPassword);
        await tap(tester, copy.sendResetLink);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
        await open(
          tester,
          const RegisterPage(),
          size: Size(width, 800),
          scale: 2,
          mint: mint,
        );
        await enter(tester, 'register-email', 'ada@example.test');
        await enter(tester, 'register-password', 'one');
        await enter(tester, 'register-password-confirmation', 'one');
        await tap(tester, copy.createAccountWithEmail);
        expect(find.text(copy.confirmYourEmail), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
        semantics.dispose();
      }
    });
  }
}
