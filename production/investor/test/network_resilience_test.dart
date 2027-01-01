import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/app.dart';
import 'package:shehnat_investor/widgets/investor_feedback.dart';

import 'participation_fixtures.dart';

/// IR-17.06: offline, slow network, repeated taps and first load on the main
/// read screens. No case may send a command.
const _routes = ['/home', '/shipments', '/portfolio', '/wallet',
  '/profile', '/profile/activity'];

const _identity = ['/api/v1/me', '/api/v1/me/party'];

/// Starts the app with `onData` answering every read except who is signed in,
/// so the first load of each screen meets the fault (nothing is cached yet).
Future<GoRouter> _open(
  WidgetTester tester,
  InvestorFixture fixture,
  String route,
  Future<http.Response?> Function(http.Request) onData,
) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  fixture.intercept = (r) async =>
      _identity.contains(r.url.path) ? null : await onData(r);
  await tester.pumpWidget(
    ShehnatInvestorApp(
      sessionRepository: FixtureSessionRepository(initialCredential: 'fixture'),
      createClient: (_) => fixture.client(),
      pendingStore: fixture.store,
    ),
  );
  await _settle(tester);
  final router = GoRouter.of(tester.element(find.byType(NavigationBar)));
  router.go(route);
  await _settle(tester);
  return router;
}

/// Loading indicators never settle, so advance a bounded time instead.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
}

void _expectNoCommands(InvestorFixture fixture) {
  expect(fixture.writes, 0);
  expect(fixture.postedKeys, isEmpty);
  expect(fixture.fundingPosts, 0);
  expect(fixture.addedBanks, isEmpty);
  expect(fixture.profilePatches, isEmpty);
}

/// Retry buttons on the tab in front, including ones scrolled out of view.
/// Hidden tabs stay built with their tickers off.
Finder get _retry => find.byElementPredicate(
  (e) =>
      e.widget is Text &&
      (e.widget as Text).data == 'Try again' &&
      TickerMode.valuesOf(e).enabled,
  skipOffstage: false,
);

Future<Never> _offline(http.Request r) async =>
    throw http.ClientException('offline', r.url);

void main() {
  for (final route in _routes) {
    testWidgets('$route: first load offline, then recovers', (tester) async {
      final fixture = InvestorFixture();
      var offline = true;
      await _open(
        tester,
        fixture,
        route,
        (r) async => offline ? await _offline(r) : null,
      );
      expect(tester.takeException(), isNull);
      expect(_retry, findsWidgets);

      offline = false;
      // Every failed panel offers its own retry; tap them all.
      for (var i = 0; i < 12 && _retry.evaluate().isNotEmpty; i++) {
        await tester.ensureVisible(_retry.first);
        await _settle(tester);
        await tester.tap(_retry.first);
        await _settle(tester);
      }
      expect(_retry, findsNothing);
      expect(tester.takeException(), isNull);
      _expectNoCommands(fixture);
    });

    testWidgets('$route: first load on a slow network', (tester) async {
      final fixture = InvestorFixture();
      final release = Completer<void>();
      await _open(tester, fixture, route, (_) async {
        await release.future;
        return null;
      });
      expect(tester.takeException(), isNull);
      expect(_retry, findsNothing);
      expect(find.byType(InvestorLoading), findsWidgets);
      // Navigation stays usable while reads are outstanding.
      expect(find.byType(NavigationBar), findsOneWidget);

      release.complete();
      await tester.pumpAndSettle();
      expect(find.byType(InvestorLoading), findsNothing);
      expect(_retry, findsNothing);
      _expectNoCommands(fixture);
    });
  }

  testWidgets('a request that never answers ends in a retry', (tester) async {
    final fixture = InvestorFixture();
    final never = Completer<http.Response?>();
    await _open(tester, fixture, '/portfolio', (_) => never.future);
    expect(_retry, findsNothing);
    await tester.pump(const Duration(seconds: 21));
    await _settle(tester);
    expect(_retry, findsWidgets);
    _expectNoCommands(fixture);
  });

  testWidgets('tapping retry repeatedly sends one read at a time', (
    tester,
  ) async {
    final fixture = InvestorFixture();
    var reads = 0;
    var offline = true;
    final release = Completer<void>();
    await _open(tester, fixture, '/portfolio', (r) async {
      if (r.url.path != '/api/v1/me/portfolio') return null;
      if (offline) await _offline(r);
      reads++;
      await release.future;
      return null;
    });
    offline = false;
    final retry = _retry.first;
    await tester.ensureVisible(retry);
    await _settle(tester);
    final spot = tester.getCenter(retry);
    for (var i = 0; i < 3; i++) {
      await tester.tapAt(spot);
      await tester.pump();
    }
    expect(reads, 1);
    release.complete();
    await tester.pumpAndSettle();
    expect(reads, 1);
    _expectNoCommands(fixture);
  });
}
