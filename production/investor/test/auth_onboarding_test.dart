import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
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

void main() {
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
        final google = find.text(const InvestorStrings().continueWithGoogle);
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
