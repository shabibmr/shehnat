import 'dart:async';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'participation_fixtures.dart';
import 'participation_test.dart' show reveal;

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/app.dart';
import 'package:shehnat_investor/features/authentication/domain/repositories/session_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  testWidgets('login rejection stays on login with a safe error', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ShehnatInvestorApp(sessionRepository: RejectingSessionRepository()),
    );
    await tester.pumpAndSettle();
    expect(find.text('Continue with Google'),findsNothing);
    await reveal(tester,find.text('Development sign-in'));
    await tester.tap(find.text('Development sign-in').hitTestable());
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('dev-token')), 'bad-token');
    await reveal(tester,find.text('Continue'));
    await tester.tap(find.text('Continue').hitTestable());
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('login-auth-error')), findsOneWidget);
    expect(find.byKey(const Key('screen-DASH-01')), findsNothing);
    expect(find.text('Rejected'), findsNothing);
  });

  testWidgets('temporary session restoration failure is retried automatically', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repo = RetrySessionRepository();
    await tester.pumpWidget(
      ShehnatInvestorApp(sessionRepository: repo),
    );
    await tester.pumpAndSettle();
    expect(repo.attempts, 2);
    expect(find.text('Retry session'), findsNothing);
    expect(find.byKey(const Key('welcome-auth-error')), findsNothing);
    expect(find.byKey(const Key('screen-AUTH-02')), findsOneWidget);
  });


  testWidgets('walks all 18 screens and returns to welcome', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final fixture = InvestorFixture(invested: false)..equityEligible = true;
    await tester.pumpWidget(
      ShehnatInvestorApp(sessionRepository: FixtureSessionRepository(),
        createClient: (_) => fixture.client(), pendingStore: fixture.store),
    );
    await _finishRestore(tester);
    expect(find.byKey(const Key('screen-AUTH-02')), findsOneWidget);

    expect(find.text('Create an account'),findsNothing);
    GoRouter.of(tester.element(find.byKey(const Key('screen-AUTH-02')))).push('/register');
    await _settle(tester);
    expect(find.byKey(const Key('screen-REG-01')),findsOneWidget);
    expect(find.text('Account creation is not available right now.'),findsOneWidget);
    expect(find.text('Create investor account'),findsNothing);
    await tester.pageBack();
    await _settle(tester);

    expect(find.text('Continue with Google'),findsNothing);
    await reveal(tester,find.text('Development sign-in'));
    await tester.tap(find.text('Development sign-in').hitTestable());
    await _settle(tester);
    expect(find.byKey(const Key('screen-AUTH-03')), findsOneWidget);
    await tester.enterText(find.byKey(const Key('dev-token')), 'dev-token');
    await reveal(tester,find.text('Continue'));
    await tester.tap(find.text('Continue').hitTestable());
    await _settle(tester);
    expect(find.byKey(const Key('screen-DASH-01')), findsOneWidget);

    await _openTab(tester, 'Opportunities');
    expect(find.byKey(const Key('screen-SHP-01')), findsOneWidget);
    final card = find.byKey(const ValueKey('home-listing-$fixtureListingId'));
    await Scrollable.ensureVisible(tester.element(card), alignment: .5);
    await tester.pumpAndSettle();
    await tester.tap(card);
    await _settle(tester);
    expect(find.byKey(const Key('screen-SHP-03')), findsOneWidget);
    await reveal(tester, find.text('Invest'));
    await tester.tap(find.text('Invest'));
    await _settle(tester);
    expect(find.byKey(const Key('screen-SHP-11')), findsOneWidget);
    await tester.pageBack();
    await _settle(tester);
    await tester.pageBack();
    await _settle(tester);

    await _openTab(tester, 'Shipments');
    expect(find.byKey(const Key('screen-INV-01')), findsOneWidget);
    // Explore above needed an opportunity not yet held; this part needs one held.
    fixture.invested = true;
    await tester.fling(
      find.byType(RefreshIndicator).hitTestable(),
      const Offset(0, 400),
      1000,
    );
    await _settle(tester);
    await reveal(tester, holdingRows());
    await tester.tap(holdingRows());
    await _settle(tester);
    expect(find.byKey(const Key('screen-INV-03')), findsOneWidget);
    await tester.pageBack();
    await _settle(tester);

    await _openTab(tester, 'Wallet');
    expect(find.byKey(const Key('screen-WAL-01')), findsOneWidget);
    await reveal(tester, find.text('Add funds'));
    await tester.tap(find.text('Add funds'));
    await _settle(tester);
    expect(find.byKey(const Key('screen-WAL-02')), findsOneWidget);
    await tester.pageBack();
    await _settle(tester);
    await reveal(tester, find.text('Withdraw'));
    await tester.tap(find.text('Withdraw'));
    await _settle(tester);
    expect(find.byKey(const Key('screen-WAL-05')), findsOneWidget);
    await tester.pageBack();
    await _settle(tester);

    await _openTab(tester, 'Account');
    expect(find.byKey(const Key('screen-PROF-01')), findsOneWidget);
    await reveal(tester, find.text('Bank accounts'));
    await tester.tap(find.text('Bank accounts'));
    await _settle(tester);
    expect(find.byKey(const Key('screen-WAL-04')), findsOneWidget);
    await tester.pageBack();
    await _settle(tester);
    await reveal(tester, find.text('KYC documents'));
    await tester.tap(find.text('KYC documents'));
    await _settle(tester);
    expect(find.byKey(const Key('screen-REG-04')), findsOneWidget);
    await tester.pageBack();
    await _settle(tester);
    final identity = find.textContaining('Identity verification:');
    await reveal(tester, identity);
    await tester.tap(identity);
    await _settle(tester);
    expect(find.byKey(const Key('screen-REG-12')), findsOneWidget);
    await tester.pageBack();
    await _settle(tester);

    expect(find.byType(Switch), findsNothing);
    // Equity has no Account row; the screen is still reachable by address.
    expect(find.text('Equity'), findsNothing);
    unawaited(
      GoRouter.of(
        tester.element(find.byKey(const Key('screen-PROF-01'))),
      ).push('/profile/equity'),
    );
    await _settle(tester);
    expect(find.byKey(const Key('screen-EQ-01')), findsOneWidget);
    expect(find.text('No posted shareholder distributions'), findsOneWidget);
    await reveal(tester, find.text('Capital balance and history'));
    await tester.tap(find.text('Capital balance and history'));
    await _settle(tester);
    expect(find.byKey(const Key('screen-EQ-04')), findsOneWidget);
    final capital = tester.widget<ShehnatSummaryCard>(find.byType(ShehnatSummaryCard));
    expect(capital.primary.label, 'Recorded capital balance');
    expect(capital.primary.value, r'$7,500.00');
    expect(find.text('-\$2,500.00'), findsOneWidget);
    await tester.pageBack();
    await _settle(tester);
    await reveal(tester, find.text('Posted treasury distributions'));
    await tester.tap(find.text('Posted treasury distributions'));
    await _settle(tester);
    expect(find.byKey(const Key('screen-EQ-07')), findsOneWidget);
    await tester.pageBack();
    await _settle(tester);
    await tester.pageBack();
    await _settle(tester);

    await reveal(tester, find.text('Sign out'));
    await tester.tap(find.text('Sign out'));
    await _settle(tester);
    expect(find.byKey(const Key('screen-AUTH-02')), findsOneWidget);
  });
}

Future<void> _finishRestore(WidgetTester tester) async {
  await tester.pump();
  await tester.pumpAndSettle();
}

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pumpAndSettle();
}

Future<void> _openTab(WidgetTester tester, String label) async {
  final target = find.descendant(
    of: find.byType(NavigationBar),
    matching: find.byWidgetPredicate((widget)=>widget is NavigationDestination&&widget.label==label),
  );
  await tester.tap(target);
  await _settle(tester);
}

class RejectingSessionRepository implements SessionRepository {
  @override
  Future<SessionAccount?> restore() async => null;

  @override
  Future<SessionAccount> authenticate(String credential) async {
    throw StateError('Rejected');
  }

  @override
  Future<void> signOut() async {}
}

class RetrySessionRepository implements SessionRepository {
  int attempts = 0;

  @override
  Future<SessionAccount?> restore() async {
    attempts++;
    if (attempts == 1) throw const TransientSessionRestoreFailure();
    return null;
  }

  @override
  Future<SessionAccount> authenticate(String credential) async {
    throw StateError('Not supported by fixture');
  }

  @override
  Future<void> signOut() async {}
}
