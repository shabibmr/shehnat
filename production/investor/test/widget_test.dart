import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/participation/submission.dart';

import 'participation_fixtures.dart';
import 'participation_test.dart' show reveal;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_investor/app.dart';
import 'package:shehnat_investor/session/session.dart';
import 'package:shehnat_investor/session/token_store.dart';
import 'package:shehnat_investor/features/authentication/domain/repositories/session_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('login rejection stays on login with a safe error', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sessionRepositoryProvider.overrideWithValue(RejectingSessionRepository()),
        ],
        child: const ShehnatInvestorApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Login'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('dev-token')), 'bad-token');
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('login-auth-error')), findsOneWidget);
    expect(find.byKey(const Key('screen-DASH-01')), findsNothing);
    expect(find.text('Rejected'), findsNothing);
  });

  testWidgets('session restoration failure can be retried', (tester) async {
    final repo = RetrySessionRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [sessionRepositoryProvider.overrideWithValue(repo)],
        child: const ShehnatInvestorApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('welcome-auth-error')), findsOneWidget);
    await tester.tap(find.text('Retry session'));
    await tester.pumpAndSettle();
    expect(repo.attempts, 2);
    expect(find.byKey(const Key('welcome-auth-error')), findsNothing);
    expect(find.byKey(const Key('screen-AUTH-02')), findsOneWidget);
  });


  testWidgets('walks all 17 screens and returns to welcome', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final fixture = InvestorFixture();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          tokenStoreProvider.overrideWithValue(MemoryTokenStore()),
          sessionRepositoryProvider.overrideWithValue(FixtureSessionRepository()),
          apiClientProvider.overrideWithValue(fixture.client()),
          pendingStoreProvider.overrideWithValue(fixture.store),
        ],
        child: const ShehnatInvestorApp(),
      ),
    );
    await _finishRestore(tester);
    expect(find.byKey(const Key('screen-AUTH-02')), findsOneWidget);

    await tester.tap(find.text('Create account'));
    await _settle(tester);
    expect(find.byKey(const Key('screen-REG-01')), findsOneWidget);
    await tester.pageBack();
    await _settle(tester);

    await tester.tap(find.text('Login'));
    await _settle(tester);
    expect(find.byKey(const Key('screen-AUTH-03')), findsOneWidget);
    await tester.enterText(find.byKey(const Key('dev-token')), 'dev-token');
    await tester.tap(find.text('Continue'));
    await _settle(tester);
    expect(find.byKey(const Key('screen-DASH-01')), findsOneWidget);

    await _openTab(tester, 'Shipments');
    expect(find.byKey(const Key('screen-SHP-01')), findsOneWidget);
    await tester.tap(find.text('View opportunity'));
    await _settle(tester);
    expect(find.byKey(const Key('screen-SHP-03')), findsOneWidget);
    await reveal(tester, find.text('Review participation'));
    await tester.tap(find.text('Review participation'));
    await _settle(tester);
    expect(find.byKey(const Key('screen-SHP-11')), findsOneWidget);
    await tester.pageBack();
    await _settle(tester);
    await tester.pageBack();
    await _settle(tester);

    await _openTab(tester, 'Portfolio');
    expect(find.byKey(const Key('screen-INV-01')), findsOneWidget);
    await tester.tap(find.text('View contribution'));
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

    await _openTab(tester, 'Profile');
    expect(find.byKey(const Key('screen-PROF-01')), findsOneWidget);
    await tester.tap(find.text('KYC documents'));
    await _settle(tester);
    expect(find.byKey(const Key('screen-REG-04')), findsOneWidget);
    await tester.pageBack();
    await _settle(tester);
    await tester.tap(find.text('KYC status'));
    await _settle(tester);
    expect(find.byKey(const Key('screen-REG-12')), findsOneWidget);
    await tester.pageBack();
    await _settle(tester);

    await tester.tap(find.byType(Switch));
    await _settle(tester);
    await tester.scrollUntilVisible(find.text('Equity dashboard'), 200);
    await tester.tap(find.text('Equity dashboard'));
    await _settle(tester);
    expect(find.byKey(const Key('screen-EQ-01')), findsOneWidget);
    await tester.tap(find.text('Treasury profit'));
    await _settle(tester);
    expect(find.byKey(const Key('screen-EQ-07')), findsOneWidget);
    await tester.pageBack();
    await _settle(tester);
    await tester.pageBack();
    await _settle(tester);

    await tester.scrollUntilVisible(find.text('Sign out'), 200);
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
    matching: find.text(label),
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
    if (attempts == 1) throw StateError('Temporary failure');
    return null;
  }

  @override
  Future<SessionAccount> authenticate(String credential) async {
    throw StateError('Not supported by fixture');
  }

  @override
  Future<void> signOut() async {}
}
