import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/app.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_state.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_event.dart';
import 'package:shehnat_investor/features/home/presentation/home_overview.dart';
import 'package:shehnat_investor/features/investor_data/presentation/financial_scope.dart';
import 'package:shehnat_investor/router/app_router.dart';
import 'package:shehnat_investor/router/screens.dart';
import 'package:shehnat_investor/session/session.dart';

import 'auth_session_widget_test.dart' show AppGoogleRepository;
import 'home_presentation_test.dart' show account;
import 'participation_fixtures.dart';
import 'participation_test.dart' show reveal;

void main() {
  const entry = {'/welcome', '/login', '/register'};
  final routes = [
    for (final route in [...investorScreens, ...equityScreens])
      route.path.replaceAll(':id', fixtureListingId),
  ];

  test('IR-03.06 session and registration decisions cover every live route', () {
    expect(routes.toSet(), hasLength(21));
    for (final path in routes) {
      for (final landing in ['/welcome', '/login']) {
        for (final session in [
          const Session.signedOut(),
          const Session.signedOut(restoring: true),
        ]) {
          expect(redirectFor(session, path, entryLocation: landing),
              entry.contains(path) ? null : landing,
              reason: '$path / $landing');
        }
      }
      expect(
        redirectFor(const Session.signedOut(registrationRequired: true), path),
        path == '/register' ? null : '/register',
        reason: path,
      );
      // Authenticated session routing preserves deep links. The separate access
      // redirect must still decide protected routes from authoritative access.
      expect(
        redirectFor(const Session.signedIn('synthetic'), path,
            serverAccess: true),
        entry.contains(path) ? '/home' : null,
        reason: path,
      );
    }
  });

  test('IR-03.06 protected routes fail closed unless access permits them', () {
    final denied = <AccessState>[
      const AccessLoading(),
      const AccessUnavailable(),
      account('pending', equity: true),
      account('approved', status: 'suspended', equity: true),
    ];
    for (final access in denied) {
      for (final path in routes.where((path) => !entry.contains(path))) {
        final expected = switch (path) {
          '/wallet/add' || '/wallet/withdraw' => '/kyc/status',
          '/profile/bank-accounts' => '/profile',
          _ when path.startsWith('/profile/equity') => '/profile',
          _ => null,
        };
        expect(accessRedirect(access, path), expected,
            reason: '${access.runtimeType}: $path');
      }
    }
    final verified = account('approved');
    final shareholder = account('approved', equity: true);
    for (final path in routes.where((path) => !entry.contains(path))) {
      expect(accessRedirect(verified, path),
          path.startsWith('/profile/equity') ? '/profile' : null,
          reason: path);
      expect(accessRedirect(shareholder, path), isNull, reason: path);
    }
  });

  testWidgets('KEEP-02 Home privacy retires with the authenticated scope',
      (tester) async {
    FlutterSecureStorage.setMockInitialValues({});
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repository = AppGoogleRepository();
    final fixture = InvestorFixture();
    const privacyKey = Key('home-wallet-privacy');
    const hiddenKey = Key('home-wallet-hidden');

    try {
      await tester.pumpWidget(ShehnatInvestorApp(
        sessionRepository: repository,
        createClient: (_) => fixture.client(),
        pendingStore: fixture.store,
      ));
      await tester.pumpAndSettle();
      final panel = find.byType(HomeWalletOverview);
      Finder visibleAmount(String value) =>
          find.descendant(of: panel, matching: find.text(value));
      final context = tester.element(panel);
      final auth = context.read<AuthBloc>();
      final oldScope = context.read<FinancialScope>();
      expect(visibleAmount(r'$1,000.00'), findsOneWidget);
      await reveal(tester, find.byKey(privacyKey));
      await tester.tap(find.byKey(privacyKey));
      await tester.pumpAndSettle();
      expect(find.byKey(hiddenKey), findsOneWidget);
      expect(visibleAmount(r'$1,000.00'), findsNothing);

      // Use the existing Google identity-change fixture; the returned UID/token
      // must still create a fresh scope rather than revive its private UI state.
      repository.uid = 'other';
      repository.changes.add('other');
      repository.uid = 'google-user';
      repository.changes.add(repository.uid);
      await tester.pumpAndSettle();
      expect(oldScope.isClosed, isTrue);
      expect(panel, findsNothing);
      expect(find.byKey(hiddenKey), findsNothing);

      fixture.participationWalletOverrides['walletBalanceCents'] = '123456';
      auth.add(const AuthGoogleRequested());
      await tester.pumpAndSettle();
      final newScope = tester.element(panel).read<FinancialScope>();
      expect(identical(oldScope, newScope), isFalse);
      expect(newScope.isClosed, isFalse);
      expect(find.byKey(hiddenKey), findsNothing);
      expect(visibleAmount(r'$1,234.56'), findsOneWidget);
      expect(visibleAmount(r'$1,000.00'), findsNothing);
      expect(fixture.postedKeys, isEmpty);
      expect(fixture.fundingPosts, 0);
      expect(tester.takeException(), isNull);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await repository.changes.close();
    }
  });
}
