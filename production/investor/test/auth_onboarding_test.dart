import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:shehnat_investor/app.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/features/authentication/domain/repositories/session_repository.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_event.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_state.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/screens/auth_pages.dart';
import 'google_auth_bloc_test.dart' show FakeGoogleRepository;
import 'investor_registration_test.dart' show RegistrationRepo;
import 'widget_test.dart' show RejectingSessionRepository;

Widget frame(SessionRepository repo, AuthBloc bloc, Widget page, {bool mint = false, double scale = 1, TextDirection direction = TextDirection.ltr}) =>
  RepositoryProvider<SessionRepository>.value(value: repo,
    child: BlocProvider<AuthBloc>.value(value: bloc,
      child: MaterialApp(theme: shehnatTheme(mint: mint),
        localizationsDelegates: const [InvestorStrings.delegate],
        home: Builder(builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
          child: Directionality(textDirection: direction, child: page))))));

class FailingRestoreRegistrationRepo extends RegistrationRepo {
  @override
  Future<SessionAccount?> restore() async {
    restores++;
    throw const TransientSessionRestoreFailure();
  }
}

void main() {
  testWidgets('failed automatic restoration opens the actual app login without retry', (tester) async {
    final repo = FailingRestoreRegistrationRepo();
    addTearDown(repo.changes.close);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ShehnatInvestorApp(sessionRepository: repo));
    await tester.pumpAndSettle();
    expect(repo.restores, 2);
    final login = find.byKey(const Key('screen-AUTH-03'));
    expect(login, findsOneWidget);
    final context = tester.element(login);
    expect(context.read<AuthBloc>().state, isA<AuthSignedOut>());
    expect(GoRouter.of(context).routeInformationProvider.value.uri.path, '/login');
    expect(find.byKey(const Key('login-svg-logo')), findsOneWidget);
    expect(find.byKey(const Key('login-google')).hitTestable(), findsOneWidget);
    expect(find.byKey(const Key('login-create-account')).hitTestable(), findsOneWidget);
    expect(find.text(const InvestorStrings().retrySession), findsNothing);
    expect(find.text(const InvestorStrings().retrySignOut), findsNothing);
    expect(find.byKey(const Key('login-auth-error')), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('interactive sign-in errors retain a message but no retry session action', (tester) async {
    final repo = RegistrationRepo()..uid = null;
    final bloc = AuthBloc(repo)..add(const AuthRestoreRequested());
    addTearDown(repo.changes.close);
    addTearDown(bloc.close);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(frame(repo, bloc, const LoginPage()));
    await tester.pumpAndSettle();
    repo.failure = StateError('private provider error');
    await tester.tap(find.byKey(const Key('login-google')));
    await tester.pumpAndSettle();
    expect(bloc.state, isA<AuthFailure>());
    expect(find.byKey(const Key('login-auth-error')), findsOneWidget);
    expect(find.text('private provider error'), findsNothing);
    expect(find.text(const InvestorStrings().retrySession), findsNothing);
    expect(tester.widget<OutlinedButton>(find.byKey(const Key('login-google'))).onPressed, isNotNull);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  test('unconfigured and non-Google capabilities never advertise unsupported methods', () {
    final unconfigured = AuthEntryCapabilities.forRepository(
      const UnconfiguredSessionRepository(), allowDevelopment: true);
    expect(unconfigured.google, isFalse);
    expect(unconfigured.registration, isFalse);
    expect(unconfigured.development, isFalse);
    final dev = AuthEntryCapabilities.forRepository(RejectingSessionRepository(), allowDevelopment: true);
    expect(dev.development, isTrue);
    expect(dev.google, isFalse);
    expect(dev.registration, isFalse);
    expect(AuthEntryCapabilities.forRepository(RejectingSessionRepository(), allowDevelopment: false).development, isFalse);
  });

  testWidgets('unconfigured welcome retains risk and legal context without active provider entry', (tester) async {
    const repo = UnconfiguredSessionRepository();
    final bloc = AuthBloc(repo)..add(const AuthRestoreRequested());
    addTearDown(bloc.close);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    for (final size in [const Size(320,640), const Size(1440,900)]) {
      tester.view.physicalSize = size;
      await tester.pumpWidget(frame(repo,bloc,const WelcomePage(), mint: true, scale: 2));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('welcome-capital-risk')), findsOneWidget);
      expect(find.text(const InvestorStrings().welcomeTerms), findsOneWidget);
      expect(find.text('Continue with Google'), findsNothing);
      expect(find.text('Development sign-in'), findsNothing);
      expect(find.text('Create an account'), findsNothing);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('auth actions remain reachable on short RTL large-text layouts', (tester) async {
    final repo = FakeGoogleRepository()..uid = null;
    final bloc = AuthBloc(repo)..add(const AuthRestoreRequested());
    addTearDown(repo.changes.close);
    addTearDown(bloc.close);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.reset);
    for (final mint in [false, true]) {
      for (final page in [const WelcomePage(), const LoginPage()]) {
        await tester.pumpWidget(frame(repo, bloc, page, mint: mint, scale: 2,
          direction: TextDirection.rtl));
        await tester.pumpAndSettle();
        final google = find.text(
          page is LoginPage
              ? const InvestorStrings().signInWithGoogle
              : const InvestorStrings().continueWithGoogle,
        );
        await tester.ensureVisible(google);
        await tester.pumpAndSettle();
        expect(google.hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
        if (page is WelcomePage) {
          final terms = find.text(const InvestorStrings().welcomeTerms);
          await tester.ensureVisible(terms);
          await tester.pumpAndSettle();
          expect(terms.hitTestable(), findsOneWidget);
          expect(find.byKey(const Key('welcome-capital-risk')), findsOneWidget);
        } else {
          final back = find.text(const InvestorStrings().authReturnToWelcome);
          await tester.ensureVisible(back);
          await tester.pumpAndSettle();
          expect(back.hitTestable(), findsOneWidget);
        }
      }
    }
  });


  testWidgets('minimal login retains original logo and exactly two normal actions', (tester) async {
    final repo = RegistrationRepo()..uid = null;
    final bloc = AuthBloc(repo)..add(const AuthRestoreRequested());
    addTearDown(repo.changes.close);
    addTearDown(bloc.close);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final mint in [false, true]) {
      for (final size in [const Size(320, 640), const Size(390, 844), const Size(1440, 900)]) {
        tester.view.physicalSize = size;
        await tester.pumpWidget(frame(repo, bloc, const LoginPage(),
          mint: mint, scale: 2, direction: TextDirection.rtl));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('login-svg-logo')), findsOneWidget);
        expect(find.byType(ShehnatLogo), findsNothing);
        expect(find.byType(ShehnatIllustration), findsNothing);
        final ship = find.byKey(const Key('login-reference-ship'));
        final footer = find.byKey(const Key('login-reference-footer'));
        expect(ship, findsOneWidget);
        expect(footer, findsOneWidget);
        final image = tester.widget<Image>(ship);
        expect((image.image as AssetImage).assetName,
          'assets/brand/login-ship.webp');
        expect(find.text(const InvestorStrings().loginReferenceTitle),
          findsOneWidget);
        expect(find.text(const InvestorStrings().loginReferenceSubtitle),
          findsOneWidget);
        expect(find.byType(TextField), findsNothing);
        expect(find.text(const InvestorStrings().authReturnToWelcome), findsNothing);
        final google = find.byKey(const Key('login-google'));
        final create = find.byKey(const Key('login-create-account'));
        expect(google, findsOneWidget);
        expect(create, findsOneWidget);
        expect(tester.widget<OutlinedButton>(google).onPressed, isNotNull);
        expect(tester.widget<FilledButton>(create).onPressed, isNotNull);
        await tester.ensureVisible(google);
        await tester.pumpAndSettle();
        expect(google.hitTestable(), findsOneWidget);
        await tester.ensureVisible(create);
        await tester.pumpAndSettle();
        expect(create.hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    }
    await tester.pumpWidget(const SizedBox.shrink());
  });


  testWidgets('normal login fits portrait viewports before scrolling', (tester) async {
    final repo = RegistrationRepo()..uid = null;
    final bloc = AuthBloc(repo)..add(const AuthRestoreRequested());
    addTearDown(repo.changes.close);
    addTearDown(bloc.close);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final google = find.byKey(const Key('login-google'));
    final create = find.byKey(const Key('login-create-account'));
    final footer = find.byKey(const Key('login-reference-footer'));
    final scroll = find.byKey(const Key('login-reference-scroll'));
    final ship = find.byKey(const Key('login-reference-ship'));
    final heading = find.text(const InvestorStrings().loginReferenceTitle);
    final subtitle = find.text(const InvestorStrings().loginReferenceSubtitle);
    final logo = find.byKey(const Key('login-svg-logo'));
    for (final mint in [false, true]) {
      for (final size in [
        const Size(320, 568),
        const Size(360, 640),
        const Size(360, 800),
        const Size(390, 844),
        const Size(412, 915),
        const Size(430, 932),
        const Size(768, 1024),
        const Size(1280, 600),
        const Size(1366, 650),
        const Size(1920, 960),
      ]) {
        final bottom = size.height < 700 ? 16.0 : 34.0;
        final insets = FakeViewPadding(top: 24, bottom: bottom);
        tester.view.physicalSize = size;
        tester.view.padding = insets;
        tester.view.viewPadding = insets;
        await tester.pumpWidget(frame(repo, bloc, const LoginPage(), mint: mint));
        await tester.pumpAndSettle();
        final position = tester.state<ScrollableState>(
          find.descendant(of: scroll, matching: find.byType(Scrollable)),
        ).position;
        expect(position.pixels, closeTo(0, 0.01), reason: '$size mint=$mint');
        expect(position.maxScrollExtent, closeTo(0, 0.01),
          reason: 'entire login must fit $size mint=$mint');
        for (final item in [logo, ship, heading, subtitle, google, create, footer]) {
          final rect = tester.getRect(item);
          expect(rect.top, greaterThanOrEqualTo(23.99), reason: '$item at $size');
          expect(rect.bottom, lessThanOrEqualTo(size.height + 0.01),
            reason: '$item at $size');
          expect(rect.left, greaterThanOrEqualTo(-0.01));
          expect(rect.right, lessThanOrEqualTo(size.width + 0.01));
          expect(rect.height, greaterThan(0));
        }
        expect(google.hitTestable(), findsOneWidget);
        expect(create.hitTestable(), findsOneWidget);
        expect(tester.getSize(google).height, greaterThanOrEqualTo(56));
        expect(tester.getSize(create).height, greaterThanOrEqualTo(56));
        expect(tester.getRect(logo).bottom, lessThanOrEqualTo(tester.getRect(ship).top + 0.01));
        expect(tester.getRect(ship).bottom, lessThanOrEqualTo(tester.getRect(heading).top + 0.01));
        expect(tester.getRect(heading).bottom, lessThanOrEqualTo(tester.getRect(subtitle).top + 0.01));
        expect(tester.getRect(subtitle).bottom, lessThanOrEqualTo(tester.getRect(google).top + 0.01));
        expect(tester.getRect(google).bottom, lessThanOrEqualTo(tester.getRect(create).top + 0.01));
        expect(tester.getRect(create).bottom, lessThanOrEqualTo(size.height - bottom));
        expect(tester.getRect(create).bottom, lessThanOrEqualTo(tester.getRect(footer).top + 0.01));
        expect(tester.getRect(footer).bottom, closeTo(size.height, 0.01));
        expect(tester.takeException(), isNull);
      }
    }
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('login keeps natural scrolling for large text and short landscape', (tester) async {
    final repo = RegistrationRepo()..uid = null;
    final bloc = AuthBloc(repo)..add(const AuthRestoreRequested());
    addTearDown(repo.changes.close);
    addTearDown(bloc.close);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final scroll = find.byKey(const Key('login-reference-scroll'));
    final google = find.byKey(const Key('login-google'));
    final create = find.byKey(const Key('login-create-account'));
    final footer = find.byKey(const Key('login-reference-footer'));
    for (final (size, scale) in [
      (const Size(320, 568), 2.0),
      (const Size(640, 320), 1.0),
    ]) {
      await tester.pumpWidget(const SizedBox.shrink());
      tester.view.physicalSize = size;
      await tester.pumpWidget(frame(repo, bloc, const LoginPage(),
        scale: scale, direction: TextDirection.rtl));
      await tester.pumpAndSettle();
      final position = tester.state<ScrollableState>(
        find.descendant(of: scroll, matching: find.byType(Scrollable)),
      ).position;
      expect(position.maxScrollExtent, greaterThan(0));
      for (final button in [google, create]) {
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        expect(button.hitTestable(), findsOneWidget);
        expect(tester.getSize(button).height, greaterThanOrEqualTo(56));
      }
      await tester.ensureVisible(footer);
      await tester.pumpAndSettle();
      expect(tester.getRect(footer).bottom, lessThanOrEqualTo(size.height + 0.01));
      expect(tester.takeException(), isNull);
    }
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('minimal login Google action keeps cancellation safe and create account opens registration', (tester) async {
    final repo = RegistrationRepo()..uid = null;
    final bloc = AuthBloc(repo)..add(const AuthRestoreRequested());
    addTearDown(repo.changes.close);
    addTearDown(bloc.close);
    final router = GoRouter(initialLocation: '/login', routes: [
      GoRoute(path: '/login', builder: (_, _) => const LoginPage()),
      GoRoute(path: '/register', builder: (_, _) => const RegisterPage()),
    ]);
    addTearDown(router.dispose);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(RepositoryProvider<SessionRepository>.value(
      value: repo,
      child: BlocProvider<AuthBloc>.value(
        value: bloc,
        child: MaterialApp.router(
          theme: shehnatTheme(),
          localizationsDelegates: const [InvestorStrings.delegate],
          routerConfig: router,
        ),
      ),
    ));
    await tester.pumpAndSettle();
    repo.failure = const GoogleSignInCancelled();
    await tester.tap(find.byKey(const Key('login-google')));
    await tester.pumpAndSettle();
    expect(bloc.state, isA<AuthSignedOut>());
    expect(find.byKey(const Key('login-auth-error')), findsNothing);
    expect(router.routeInformationProvider.value.uri.path, '/login');
    await tester.tap(find.byKey(const Key('login-create-account')));
    await tester.pumpAndSettle();
    // push() intentionally preserves the previous browser location and back stack.
    expect(router.routerDelegate.currentConfiguration.last.matchedLocation, '/register');
    expect(find.byType(RegisterPage), findsOneWidget);
    expect(router.canPop(), isTrue);
    expect(repo.calls, 0);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Google cancellation returns to safe welcome without raw provider error', (tester) async {
    final repo = FakeGoogleRepository()..uid = null;
    final bloc = AuthBloc(repo)..add(const AuthRestoreRequested());
    addTearDown(repo.changes.close);
    addTearDown(bloc.close);
    await tester.pumpWidget(frame(repo,bloc,const WelcomePage()));
    await tester.pumpAndSettle();
    repo.failure = const GoogleSignInCancelled();
    await tester.ensureVisible(find.text('Continue with Google'));
    await tester.tap(find.text('Continue with Google'));
    await tester.pumpAndSettle();
    expect(bloc.state, isA<AuthSignedOut>());
    expect(find.byKey(const Key('welcome-auth-error')), findsNothing);
    expect(find.text('Create an account'), findsNothing);
  });

  testWidgets('eligible registration validates names before sending any command', (tester) async {
    final repo = RegistrationRepo()..failure = const RegistrationRequired('google-user');
    final bloc = AuthBloc(repo)..add(const AuthGoogleRequested());
    addTearDown(repo.changes.close);
    addTearDown(bloc.close);
    await tester.pumpWidget(frame(repo,bloc,const RegisterPage()));
    await tester.pumpAndSettle();
    final create = find.text('Create investor account');
    await Scrollable.ensureVisible(tester.element(create),alignment:.5);
    await tester.pumpAndSettle();
    expect(create.hitTestable(),findsOneWidget);
    await tester.tap(create.hitTestable());
    await tester.pumpAndSettle();
    expect(repo.calls, 0);
    expect(find.text('Enter your first name'), findsOneWidget);
    expect(find.text('Enter your display name'), findsOneWidget);
    expect(find.text(const InvestorStrings().registrationLegalContext), findsOneWidget);
    repo.uid = 'other';
    repo.changes.add('other');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('registration-first-name')), findsNothing);
    expect(find.byKey(const Key('registration-display-name')), findsNothing);
  });
}
