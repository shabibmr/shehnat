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
import 'package:shehnat_investor/demo/demo_backend.dart';
import 'package:shehnat_investor/demo/demo_controls.dart';
import 'package:shehnat_investor/demo/demo_stores.dart';
import 'package:shehnat_investor/features/home/presentation/home_overview.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_state.dart';
import 'package:shehnat_investor/features/investor_data/presentation/financial_scope.dart';
import 'package:shehnat_investor/l10n/information_strings.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/models/records.dart';
import 'package:shehnat_investor/money.dart';

import 'demo/demo_support.dart';
import 'investor_states.dart';
import 'participation_fixtures.dart';

enum _HomeCase { empty, active, partial, failed, restricted, loading }

const _wallet = '/api/v1/me/wallet';
const _portfolio = '/api/v1/me/portfolio';
const _party = '/api/v1/me/party';
const _copy = InvestorStrings();

/// Both transports are in-process. Only the read projection under test is
/// overridden; Demo still answers from its real synthetic engine/backend.
class _Projection {
  _Projection(this.scenario);

  final _HomeCase scenario;
  final walletRelease = Completer<void>();
  final walletStarted = Completer<void>();
  final commands = <String>[];

  Future<void> before(http.BaseRequest request) async {
    if (request.method != 'GET' &&
        request.url.path != '/api/v1/listings/quantities') {
      commands.add('${request.method} ${request.url.path}');
    }
    if (request.method == 'GET' &&
        request.url.path == _wallet &&
        scenario == _HomeCase.loading) {
      if (!walletStarted.isCompleted) walletStarted.complete();
      await walletRelease.future;
    }
  }

  void release() {
    if (!walletRelease.isCompleted) walletRelease.complete();
  }

  http.Response? normalOverride(http.Request request) {
    if (request.method != 'GET') return null;
    final path = request.url.path;
    if (path == _wallet && scenario == _HomeCase.failed) {
      return http.Response('{"code":"unavailable"}', 503);
    }
    if (path == _portfolio && scenario == _HomeCase.empty) {
      return http.Response('{"items":[],"hasMore":false}', 200);
    }
    if (path == _party && scenario == _HomeCase.restricted) {
      return http.Response(jsonEncode({
        'id': 'party-1',
        'display_name': 'Amina',
        'first_name': 'Amina',
        ...blockedPartyStates['restricted account']!,
        'kyc_status': 'approved',
        'version': 1,
        'equity_eligible': false,
      }), 200);
    }
    return null;
  }
}

class _ProjectionDemoBackend extends DemoBackend {
  _ProjectionDemoBackend(DemoHarness harness, this.projection)
    : super(() => harness.engine, clock: () => harness.now);

  final _Projection projection;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    await projection.before(request);
    final result = await super.send(request);
    if (request.method != 'GET' || result.statusCode != 200) return result;
    final path = request.url.path;
    final scenario = projection.scenario;
    if (path == _wallet && scenario == _HomeCase.failed) {
      await result.stream.drain<void>();
      return http.StreamedResponse(
        Stream.value(utf8.encode('{"code":"unavailable"}')),
        503,
        headers: result.headers,
      );
    }
    if ((path == _portfolio && scenario == _HomeCase.partial) ||
        (path == _party && scenario == _HomeCase.restricted)) {
      final body = jsonDecode(
        await result.stream.bytesToString(),
      ) as Map<String, dynamic>;
      if (path == _portfolio) {
        // A loaded page with unknown aggregate counts, not a complete record.
        body.remove('summary');
        body['hasMore'] = true;
      } else {
        body['status'] = 'suspended';
        body['equity_eligible'] = false;
      }
      return http.StreamedResponse(
        Stream.value(utf8.encode(jsonEncode(body))),
        200,
        headers: result.headers,
      );
    }
    return result;
  }
}

void main() {
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
  });

  for (final demo in [false, true]) {
    for (final scenario in _HomeCase.values) {
      testWidgets(
        'IR-06.06 Home ${scenario.name} · ${demo ? 'Demo' : 'Normal'}',
        (tester) async {
          tester.view.physicalSize = const Size(390, 844);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          final projection = _Projection(scenario);
          final fixture = InvestorFixture()
            ..portfolioHasMore = scenario == _HomeCase.partial
            ..intercept = (request) async {
              await projection.before(request);
              return projection.normalOverride(request);
            };
          final harness = DemoHarness();
          final holding = harness.engine.deals.first;
          final activeDemo = scenario == _HomeCase.active ||
              scenario == _HomeCase.partial;
          if (activeDemo) {
            harness.engine.contribute(
              holding['id'] as String,
              holding['minimum'] as int,
              'batch-c-seed',
            );
          }
          final backend = _ProjectionDemoBackend(harness, projection);
          final prefs = await SharedPreferences.getInstance();
          final expectedAmount = demo
              ? usdFromCents(harness.engine.wallet.toString())
              : r'$1,000.00';

          final app = ShehnatInvestorApp(
            sessionRepository: demo
              ? const DemoSessionRepository()
              : FixtureSessionRepository(initialCredential: 'fixture'),
            createClient: demo
              ? (token) => ApiClient(
                  baseUrl: 'https://demo.invalid',
                  token: token,
                  httpClient: backend,
                )
              : (_) => fixture.client(),
            pendingStore: demo ? DemoPendingStore(prefs) : fixture.store,
            withdrawalStore: demo ? DemoWithdrawalStore(prefs) : null,
            demo: demo
              ? DemoControls(exit: () async {}, reset: () async {})
              : null,
          );
          try {
            await tester.pumpWidget(app);
            final panel = find.byType(HomeWalletOverview);
            Finder inWallet(String text) =>
                find.descendant(of: panel, matching: find.text(text));
            if (scenario == _HomeCase.loading) {
              // A settling loop would wait forever on the deliberate delay.
              for (var frame = 0; frame < 30 &&
                  (!projection.walletStarted.isCompleted ||
                      panel.evaluate().isEmpty); frame++) {
                await tester.pump(const Duration(milliseconds: 50));
              }
              expect(projection.walletStarted.isCompleted, isTrue);
              await tester.pump();
              expect(panel, findsOneWidget);
              final scope = tester.element(panel).read<FinancialScope>();
              expect(scope.wallet.state, isA<ReadLoading<WalletSnapshot>>());
              expect(inWallet(expectedAmount), findsNothing);
              expect(inWallet(_copy.addFunds), findsNothing);
              expect(inWallet(_copy.withdraw), findsNothing);
              projection.release();
            }
            await tester.pumpAndSettle();
            expect(panel, findsOneWidget);
            // No banner by design; the scoped controls are what mark Demo Mode.
            expect(tester.element(panel).read<DemoControls?>(),
                demo ? isNotNull : isNull);
            if (scenario == _HomeCase.failed) {
              expect(inWallet(_copy.homeBalanceUnknown), findsOneWidget);
              expect(inWallet(expectedAmount), findsNothing);
              expect(inWallet(_copy.addFunds), findsNothing);
              expect(inWallet(_copy.withdraw), findsNothing);
            } else {
              expect(inWallet(expectedAmount), findsOneWidget);
              if (scenario == _HomeCase.restricted) {
                expect(inWallet(_copy.addFunds), findsNothing);
                expect(inWallet(_copy.withdraw), findsNothing);
                final router = GoRouter.of(tester.element(panel));
                for (final path in ['/wallet/add', '/wallet/withdraw']) {
                  router.go(path);
                  await tester.pumpAndSettle();
                  expect(router.routeInformationProvider.value.uri.path,
                      '/kyc/status', reason: path);
                }
              } else {
                expect(inWallet(_copy.addFunds), findsOneWidget);
                expect(inWallet(_copy.withdraw), findsOneWidget);
              }
            }
            if (scenario == _HomeCase.empty) {
              expect(find.text(_copy.yourShipments), findsNothing);
              expect(find.text(_copy.homeShowAllShipments), findsNothing);
              expect(find.text(_copy.infoContributions), findsNothing);
            }
            if (scenario == _HomeCase.active ||
                scenario == _HomeCase.partial) {
              final id = demo ? holding['id'] : fixtureListingId;
              expect(find.byWidgetPredicate((w) => w.key is ValueKey<String> &&
                  (w.key! as ValueKey<String>).value.startsWith('holding-$id-')),
                  findsOneWidget);
              expect(find.text(_copy.homeShowAllShipments), findsOneWidget);
            }
            if (scenario == _HomeCase.partial) {
              expect(find.text(_copy.partialSummaryMoreHoldingsAre),
                  findsOneWidget);
              expect(inWallet(_copy.homeHoldingsPartial), findsOneWidget);
            }
            if (scenario == _HomeCase.active) {
              // The same real route stays usable through a compact/wide change
              // in both modes, and the Home inbox link can return to Home.
              for (final width in [320.0, 1024.0]) {
                tester.view.physicalSize = Size(width, 844);
                await tester.pumpAndSettle();
                expect(inWallet(expectedAmount), findsOneWidget);
                expect(find.byType(NavigationRail),
                    width >= 840 ? findsOneWidget : findsNothing);
                expect(find.byType(NavigationBar),
                    width >= 840 ? findsNothing : findsOneWidget);
                expect(tester.takeException(), isNull);
              }
              tester.view.physicalSize = const Size(390, 844);
              await tester.pumpAndSettle();
              final router = GoRouter.of(tester.element(panel));
              await tester.tap(find.byKey(const Key('home-notifications')));
              await tester.pumpAndSettle();
              // A pushed page keeps the browser URL, so read the matched route.
              expect(router.state.uri.path, '/profile/notifications');
              expect(find.byKey(const Key('screen-PROF-NOTIF')), findsOneWidget);
              router.pop();
              await tester.pumpAndSettle();
              expect(router.state.uri.path, '/home');
              expect(find.byKey(const Key('screen-PROF-NOTIF')), findsNothing);
              expect(inWallet(expectedAmount), findsOneWidget);
              // Existing eligibility and financial command implementations,
              // not the new navigation controls, remain the authority.
              router.go('/wallet/add');
              await tester.pumpAndSettle();
              expect(router.routeInformationProvider.value.uri.path,
                  '/wallet/add');
              router.go('/home');
              await tester.pumpAndSettle();
            }
            expect(projection.commands, isEmpty);
            expect(fixture.postedKeys, isEmpty);
            expect(fixture.fundingPosts, 0);
            expect(tester.takeException(), isNull);
            expect(await const FlutterSecureStorage().readAll(), isEmpty);
          } finally {
            projection.release();
            await tester.pumpWidget(const SizedBox.shrink());
            await tester.pumpAndSettle();
          }
        },
      );
    }
  }
}
