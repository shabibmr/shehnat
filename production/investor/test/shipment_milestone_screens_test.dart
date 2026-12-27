import 'dart:async';
import 'dart:convert';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/app.dart';
import 'package:shehnat_investor/demo/demo_app.dart';
import 'package:shehnat_investor/demo/demo_backend.dart';
import 'package:shehnat_investor/demo/demo_engine.dart';
import 'package:shehnat_investor/demo/demo_rules.dart';
import 'package:shehnat_investor/demo/demo_stores.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_event.dart';
import 'package:shehnat_investor/participation/shipment_timeline.dart';
import 'package:shehnat_investor/widgets/investor_feedback.dart';

import 'participation_fixtures.dart';
import 'participation_test.dart' show start;

const _detail = '/shipments/$fixtureListingId';
const _holding = '/portfolio/$fixtureListingId';
const _pinned = '$_holding?versionId=version-1';
const _progressPath = '/api/v1/listings/$fixtureListingId/progress';

Map<String, dynamic> _shipment(
  int number,
  String name, {
  int stage = 2,
  List<int> stages = const [1, 2],
}) => {
  'number': number,
  'name': name,
  'plannedStartDays': (number - 1) * 7,
  'stage': stage,
  'milestones': [
    for (final s in stages)
      {'stage': s, 'recordedAt': '2026-12-0${number + s}T10:00:00Z'},
  ],
};

http.Response _progress(
  List<Map<String, dynamic>> shipments, {
  String version = 'version-1',
  int stage = 2,
}) => http.Response(
  jsonEncode({
    'listingId': fixtureListingId,
    'listingVersionId': version,
    'stage': stage,
    'expectedCostCents': '100000',
    'expectedSaleCents': '120000',
    'paidExpenseCents': '1000',
    'receivedSaleCents': '0',
    'shipments': shipments,
  }),
  200,
);

final _two = [
  _shipment(1, 'First consignment'),
  _shipment(2, 'Second consignment', stage: 1, stages: [1]),
];

http.Response _refused(int status, String code) =>
    http.Response(jsonEncode({'code': code}), status);

/// A fixture whose progress route is scripted; every request is recorded.
class _Progress {
  _Progress([this.answer]) {
    fixture.intercept = (request) async {
      // Home stays mounted behind the other tabs and holds reads for the
      // listings it shows, so it shows none of the one under test.
      if (request.method == 'GET' && request.url.path == '/api/v1/listings') {
        return http.Response(
          jsonEncode({'items': <Object>[], 'hasMore': false}),
          200,
        );
      }
      if (request.url.path == '/api/v1/me/portfolio') {
        return http.Response(
          jsonEncode({
            'items': [
              {...holdingFixture(), 'status': 'completed'},
            ],
            'hasMore': false,
          }),
          200,
        );
      }
      if (request.url.path != _progressPath) return null;
      requests.add(request);
      return await (answer?.call(request) ?? _progress(_two));
    };
  }
  final fixture = InvestorFixture();
  final requests = <http.Request>[];
  FutureOr<http.Response> Function(http.Request)? answer;
  List<String?> get versions => [
    for (final r in requests) r.url.queryParameters['versionId'],
  ];
}

/// Tall enough that lazy lists build every panel.
Future<GoRouter> _start(WidgetTester tester, InvestorFixture fixture) async {
  final router = await start(tester, fixture);
  tester.view.physicalSize = const Size(800, 6000);
  await tester.pumpAndSettle();
  return router;
}

Future<void> _go(WidgetTester tester, GoRouter router, String location) async {
  router.go(location);
  await tester.pumpAndSettle();
}

/// Progress spinners animate forever, so pending states are pumped by hand.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

List<int> _timelineNumbers(WidgetTester tester) => [
  for (final timeline in tester.widgetList<ShipmentMilestoneTimeline>(
    find.byType(ShipmentMilestoneTimeline),
  ))
    timeline.shipment.number,
];

Finder get _retry => find.text('Try again');

/// The opportunity page keeps the record behind its row; a holding shows it.
Future<void> _open(WidgetTester tester) async {
  final trackingTab = find.byKey(const Key('holding-tab-tracking'));
  if (trackingTab.evaluate().isNotEmpty) {
    await tester.tap(trackingTab);
    await tester.pumpAndSettle();
    return;
  }
  final stagesTab = find.byKey(const Key('opportunity-tab-stages'));
  if (stagesTab.evaluate().isNotEmpty) {
    await tester.tap(stagesTab);
    await tester.pumpAndSettle();
  }
  final row = find.text('Shipment tracking').hitTestable();
  if (row.evaluate().isEmpty ||
      find.byType(ShipmentMilestoneTimeline).evaluate().isNotEmpty) {
    return;
  }
  await tester.tap(row);
  await tester.pumpAndSettle();
}

/// Pull to refresh on the opportunity page, the button on a holding.
Future<void> _refresh(WidgetTester tester) async {
  final pull = find.byType(RefreshIndicator).hitTestable();
  if (pull.evaluate().isEmpty) {
    await tester.tap(find.byIcon(Icons.refresh).hitTestable());
  } else {
    unawaited(tester.state<RefreshIndicatorState>(pull).show());
  }
}

void main() {
  // Leaving means returning to the tab root: tabs keep their open pages.
  for (final (screen, location, root, version) in [
    ('opportunity', _detail, '/shipments', null),
    ('holding', _pinned, '/portfolio', 'version-1'),
  ]) {
    group('$screen page', () {
      testWidgets('shows each shipment once with its own milestones', (
        tester,
      ) async {
        final p = _Progress();
        await _go(tester, await _start(tester, p.fixture), location);
        await _open(tester);
        expect(_timelineNumbers(tester), [1, 2]);
        expect(find.text('First consignment'), findsOneWidget);
        expect(find.text('Second consignment'), findsOneWidget);
        expect(
          find.text('Loaded\n${shown(tester, '2026-12-03T10:00:00Z')}'),
          findsOneWidget,
        );
        expect(
          find.text(
            'Goods purchased\n${shown(tester, '2026-12-03T10:00:00Z')}',
          ),
          findsOneWidget,
        );
        expect(p.versions, [version]);
      });

      testWidgets('shows loading, then the empty states', (tester) async {
        final response = Completer<http.Response>();
        final p = _Progress((_) => response.future);
        final router = await _start(tester, p.fixture);
        router.go(location);
        await _settle(tester);
        final tab = find.byKey(const Key('holding-tab-tracking'));
        if (tab.evaluate().isNotEmpty) {
          await tester.tap(tab);
          await _settle(tester);
        }
        expect(find.byType(InvestorLoading), findsWidgets);
        expect(find.byType(ShipmentMilestoneTimeline), findsNothing);
        response.complete(_progress([]));
        await tester.pumpAndSettle();
        await _open(tester);
        expect(find.byType(InvestorLoading), findsNothing);
        expect(
          find.text(
            location == _detail
                ? 'No shipment milestones returned.'
                : 'No shipment progress recorded',
          ),
          findsOneWidget,
        );
      });

      testWidgets('does not invent milestones for a new shipment', (
        tester,
      ) async {
        final p = _Progress(
          (_) => _progress([_shipment(1, 'Unstarted', stages: [])]),
        );
        await _go(tester, await _start(tester, p.fixture), location);
        await _open(tester);
        expect(
          find.text(
            location == _detail
                ? 'No recorded milestones for this shipment.'
                : 'No milestones recorded for this shipment.',
          ),
          findsOneWidget,
        );
        expect(find.textContaining('Goods purchased\n'), findsNothing);
      });

      for (final (failure, fail) in <(String, http.Response Function())>[
        ('a server error', () => _refused(503, 'unavailable')),
        ('a dropped connection', () => throw http.ClientException('reset')),
        ('a refusal', () => _refused(403, 'forbidden')),
      ]) {
        testWidgets('$failure shows one retry that reads again', (
          tester,
        ) async {
          var failing = true;
          final p = _Progress((_) => failing ? fail() : _progress(_two));
          await _go(tester, await _start(tester, p.fixture), location);
        await _open(tester);
          expect(find.byType(ShipmentMilestoneTimeline), findsNothing);
          expect(find.text('First consignment'), findsNothing);
          expect(_retry, findsOneWidget);
          failing = false;
          await tester.tap(_retry);
          await tester.pumpAndSettle();
          await _open(tester);
          expect(_timelineNumbers(tester), [1, 2]);
          expect(p.versions, [version, version]);
        });
      }

      testWidgets('a response after leaving is ignored and re-read', (
        tester,
      ) async {
        final late = Completer<http.Response>();
        var calls = 0;
        final p = _Progress(
          (_) => ++calls == 1 ? late.future : _progress(_two),
        );
        final router = await _start(tester, p.fixture);
        router.go(location);
        await _settle(tester);
        final firstTab = find.byKey(const Key('holding-tab-tracking'));
        if (firstTab.evaluate().isNotEmpty) {
          await tester.tap(firstTab);
          await _settle(tester);
        }
        await _go(tester, router, root);
        late.complete(_progress([_shipment(1, 'Stale consignment')]));
        await tester.pumpAndSettle();
        await _go(tester, router, location);
        await _open(tester);
        expect(find.text('Stale consignment'), findsNothing);
        expect(_timelineNumbers(tester), [1, 2]);
        expect(p.requests, hasLength(2));
      });

      testWidgets('reads once per visit and once per refresh', (tester) async {
        final p = _Progress();
        final router = await _start(tester, p.fixture);
        await _go(tester, router, location);
        await _open(tester);
        unawaited(router.push('/shipments/$fixtureListingId'));
        await tester.pumpAndSettle();
        await _open(tester);
        router.pop();
        await tester.pumpAndSettle();
        // The pushed opportunity page reads the current revision: the same
        // read on the opportunity page, a second one above a pinned holding.
        expect(p.versions, [version, if (version != null) null]);
        p.requests.clear();
        await _refresh(tester);
        await tester.pumpAndSettle();
        expect(p.versions, [version]);
        p.requests.clear();
        await _go(tester, router, root);
        await _go(tester, router, location);
        await _open(tester);
        expect(p.versions, [version]);
      });

      testWidgets('sign out drops the history and ignores late data', (
        tester,
      ) async {
        final late = Completer<http.Response>();
        var calls = 0;
        final p = _Progress(
          (_) => ++calls == 1 ? _progress(_two) : late.future,
        );
        await _go(tester, await _start(tester, p.fixture), location);
        await _open(tester);
        expect(_timelineNumbers(tester), [1, 2]);
        await _refresh(tester);
        await _settle(tester);
        tester
            .element(find.byType(Scaffold).last)
            .read<AuthBloc>()
            .add(const AuthSignOutRequested());
        await _settle(tester);
        late.complete(_progress(_two));
        await tester.pumpAndSettle();
        expect(find.byType(ShipmentMilestoneTimeline), findsNothing);
        expect(find.text('First consignment'), findsNothing);
        expect(tester.takeException(), isNull);
      });
    });
  }

  testWidgets('another account never sees the previous history', (
    tester,
  ) async {
    var owner = 'first';
    final p = _Progress((_) => _progress([_shipment(1, 'Seen by $owner')]));
    await _go(tester, await _start(tester, p.fixture), _pinned);
    await _open(tester);
    expect(find.text('Seen by first'), findsOneWidget);
    final auth = tester.element(find.byType(Scaffold).last).read<AuthBloc>();
    owner = 'signed out';
    auth.add(const AuthSignOutRequested());
    await tester.pumpAndSettle();
    owner = 'second';
    auth.add(const AuthCredentialSubmitted('second'));
    await tester.pumpAndSettle();
    await _go(
      tester,
      GoRouter.of(tester.element(find.byType(Scaffold).last)),
      _pinned,
    );
    await _open(tester);
    expect(find.text('Seen by second'), findsOneWidget);
    expect(find.text('Seen by first'), findsNothing);
  });

  testWidgets('a pinned holding never shows another revision', (tester) async {
    final p = _Progress((_) => _progress(_two, version: 'version-2'));
    await _go(tester, await _start(tester, p.fixture), _pinned);
    await _open(tester);
    expect(p.versions, ['version-1']);
    expect(find.byType(ShipmentMilestoneTimeline), findsNothing);
    expect(find.text('First consignment'), findsNothing);
    expect(_retry, findsOneWidget);
  });

  testWidgets('an unpinned holding reads the revision it shows', (
    tester,
  ) async {
    final holding = Completer<void>();
    final p = _Progress(
      (r) => r.url.queryParameters['versionId'] == 'version-1'
          ? _progress([_shipment(1, 'Held revision')])
          : _progress([_shipment(1, 'Newer revision')], version: 'version-2'),
    );
    final progress = p.fixture.intercept!;
    p.fixture.intercept = (r) async {
      if (r.url.path == '/api/v1/me/portfolio/$fixtureListingId') {
        await holding.future;
      }
      return progress(r);
    };
    final router = await _start(tester, p.fixture);
    router.go(_holding);
    await _settle(tester);
    expect(p.requests, isEmpty);
    await tester.tap(find.byIcon(Icons.refresh).hitTestable());
    await _settle(tester);
    expect(p.requests, isEmpty);
    holding.complete();
    await tester.pumpAndSettle();
    await _open(tester);
    expect(p.versions, ['version-1']);
    expect(find.text('Held revision'), findsOneWidget);
    expect(find.text('Newer revision'), findsNothing);
  });

  testWidgets('both pages name stages instead of numbering them', (
    tester,
  ) async {
    final p = _Progress();
    final router = await _start(tester, p.fixture);
    await _go(tester, router, _detail);
    await _open(tester);
    expect(find.text('Loaded'), findsOneWidget);
    expect(find.text('Shipment 2 · Goods purchased'), findsOneWidget);
    await _go(tester, router, '/portfolio');
    await _go(tester, router, _pinned);
    await _open(tester);
    expect(
      find.text('Current approved listing stage · Loaded'),
      findsOneWidget,
    );
    expect(find.text('Shipment 2 · Goods purchased'), findsOneWidget);
    expect(find.textContaining(RegExp(r'[Ss]tage( ·)? \d')), findsNothing);
  });

  for (final (name, all, label) in [
    ('a written-off holding is not presented as a sale', true, 'Written off'),
    ('a partly written-off holding says so', false, 'Partly written off'),
  ]) {
    testWidgets(name, (tester) async {
      Map<String, dynamic> ended(int number, {required bool writtenOff}) => {
        ..._shipment(number, 'Consignment $number', stage: 5, stages: [1, 5]),
        if (writtenOff)
          'collection': {
            'collectionStatus': 'written_off',
            'collectionClosed': true,
            'receivedCents': '0',
          },
      };
      final p = _Progress(
        (_) => _progress([
          ended(1, writtenOff: true),
          ended(2, writtenOff: all),
        ], stage: 5),
      );
      final progress = p.fixture.intercept!;
      final holding = {...holdingFixture(), 'stage': 5, 'status': 'completed'};
      p.fixture.intercept = (r) async => switch (r.url.path) {
        '/api/v1/me/portfolio' => http.Response(
          jsonEncode({
            'items': [holding],
            'hasMore': false,
          }),
          200,
        ),
        '/api/v1/me/portfolio/$fixtureListingId' => http.Response(
          jsonEncode(holding),
          200,
        ),
        _ => await progress(r),
      };
      // Every shipment line that was sold keeps saying so.
      final sold = all ? findsNothing : findsWidgets;
      final router = await _start(tester, p.fixture);
      await _go(tester, router, '/portfolio?group=completed');
      expect(find.text('Sold or written off'), findsOneWidget);
      expect(find.textContaining('Goods sold'), findsNothing);
      expect(p.requests, isEmpty, reason: 'a card reads no progress');
      await _go(tester, router, _pinned);
      await _open(tester);
      expect(find.text('Shipment stage · $label'), findsOneWidget);
      expect(
        find.text('Current approved listing stage · $label'),
        findsOneWidget,
      );
      expect(find.text('Shipment 1 · Written off'), findsOneWidget);
      expect(find.textContaining('Goods sold'), sold);
      await _go(tester, router, _detail);
      await _open(tester);
      expect(find.text(label), findsOneWidget);
      expect(find.text('Shipment 1 · Written off'), findsOneWidget);
      expect(find.textContaining('Goods sold'), sold);
    });
  }

  testWidgets('a holding that fails to load leaves no progress heading', (
    tester,
  ) async {
    final p = _Progress();
    final progress = p.fixture.intercept!;
    var failing = true;
    p.fixture.intercept = (r) async =>
        failing && r.url.path == '/api/v1/me/portfolio/$fixtureListingId'
        ? _refused(503, 'unavailable')
        : progress(r);
    await _go(tester, await _start(tester, p.fixture), _holding);
    expect(find.text('Shipment progress'), findsNothing);
    failing = false;
    await tester.tap(_retry);
    await tester.pumpAndSettle();
    await _open(tester);
    expect(find.text('Shipment progress'), findsOneWidget);
    expect(_timelineNumbers(tester), [1, 2]);
  });

  testWidgets('Demo milestones reach both pages without real writes', (
    tester,
  ) async {
    var now = DateTime.utc(2027, 1, 10, 9);
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final engine = DemoEngine.fresh(now, seed: 42);
    final deal = engine.deals.first;
    final id = deal['id'] as String;
    engine.contribute(id, 1000000, 'seed');
    while ((deal['stage'] as int) < 2) {
      now = now.add(const Duration(seconds: 1));
      engine.advance(now);
    }
    await prefs.setString(
      '${demoPrefixFor(demoAccountId)}state',
      engine.encode(),
    );
    var realWrites = 0;
    tester.view.physicalSize = const Size(800, 6000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      DemoRoot(
        prefs: prefs,
        clock: () => now,
        real: (_) => ShehnatInvestorApp(
          sessionRepository: const DemoSessionRepository(),
          createClient: (token) => ApiClient(
            baseUrl: 'https://demo.invalid',
            token: token,
            httpClient: _CountingWrites(
              () => DemoEngine.fresh(now),
              clock: () => now,
              onWrite: () => realWrites++,
            ),
          ),
        ),
      ),
    );
    await _settle(tester);
    await tester.tap(find.byKey(const Key('try-demo')));
    await _settle(tester);
    final recorded = [
      for (final m in deal['milestones'] as List)
        DemoEngine.iso((m as Map)['at'] as int),
    ];
    for (final location in [
      '/shipments/$id',
      '/portfolio/$id?versionId=${deal['versionId']}',
    ]) {
      GoRouter.of(tester.element(find.byType(Scaffold).last)).go(location);
      await _settle(tester);
      if (location.startsWith('/shipments/')) {
        await tester.tap(find.text('Shipment tracking').hitTestable());
        await _settle(tester);
      } else {
        await _open(tester);
      }
      expect(_timelineNumbers(tester), [1], reason: location);
      expect(
        find.text('Goods purchased\n${shown(tester, recorded[0])}'),
        findsOneWidget,
        reason: location,
      );
      expect(
        find.text('Loaded\n${shown(tester, recorded[1])}'),
        findsOneWidget,
        reason: location,
      );
    }
    expect(realWrites, 0);
    await tester.pumpWidget(const SizedBox());
  });
}

class _CountingWrites extends DemoBackend {
  _CountingWrites(super.engine, {required super.clock, required this.onWrite});
  final void Function() onWrite;
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    // The quantity summary is a read that is sent as POST.
    if (request.method != 'GET' &&
        !request.url.path.endsWith('/listings/quantities')) {
      onWrite();
    }
    return super.send(request);
  }
}
