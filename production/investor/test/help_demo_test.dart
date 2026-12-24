import 'dart:convert';
import 'dart:io';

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
import 'package:shehnat_investor/l10n/investor_strings.dart';

import 'demo/demo_support.dart';
import 'investor_states.dart';
import 'participation_fixtures.dart';
import 'participation_test.dart' show start, reveal;

/// The signed-in real account, in one of the unverified states.
class _BlockedAccount extends DemoBackend {
  _BlockedAccount(super.engine, this.party, this.writes, {required super.clock});
  final Map<String, Object> party;
  final List<String> writes;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    // Quantities is a read sent as POST.
    if (request.method != 'GET' &&
        !request.url.path.endsWith('/listings/quantities')) {
      writes.add(request.url.path);
    }
    final response = await super.send(request);
    if (!request.url.path.endsWith('/me/party')) return response;
    final body = jsonDecode(
      await response.stream.bytesToString(),
    ) as Map<String, dynamic>;
    return http.StreamedResponse(
      Stream.value(
        utf8.encode(
          jsonEncode({...body, 'equity_eligible': false, ...party}),
        ),
      ),
      response.statusCode,
      headers: response.headers,
    );
  }
}

void main() {
  late SharedPreferences prefs;
  final now = DateTime.utc(2027, 1, 10, 9);
  final writes = <String>[];

  setUp(() async {
    writes.clear();
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  Widget root(Map<String, Object> party) => DemoRoot(
    prefs: prefs,
    clock: () => now,
    real: (_) => ShehnatInvestorApp(
      sessionRepository: const DemoSessionRepository(),
      createClient: (token) => ApiClient(
        baseUrl: 'https://demo.invalid',
        token: token,
        httpClient: _BlockedAccount(
          () => DemoEngine.fresh(now),
          party,
          writes,
          clock: () => now,
        ),
      ),
    ),
  );

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  GoRouter router(WidgetTester tester) =>
      GoRouter.of(tester.element(find.byType(Scaffold).last));

  Future<void> go(WidgetTester tester, String location) async {
    router(tester).go(location);
    await settle(tester);
  }

  for (final MapEntry(key: name, value: party) in blockedPartyStates.entries) {
    testWidgets('demo use leaves a $name account unable to command', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(800, 6000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(root(party));
      await settle(tester);
      await tester.tap(find.byKey(const Key('try-demo')));
      await settle(tester);
      await go(tester, '/profile');
      await tester.tap(find.byKey(const Key('demo-mode-switch')));
      await settle(tester);
      for (final path in ['/wallet/add', '/wallet/withdraw']) {
        await go(tester, path);
        expect(
          router(tester).routeInformationProvider.value.uri.path,
          '/kyc/status',
          reason: path,
        );
      }
      expect(writes, isEmpty);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('another account does not inherit demo mode', (tester) async {
    tester.view.physicalSize = const Size(800, 6000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final other = demoPrefixFor('another-account');
    await prefs.setBool('${other}active', true);
    await prefs.setString('${other}state', 'untouched');
    await tester.pumpWidget(root(const {}));
    await settle(tester);
    await go(tester, '/profile');
    final toggle = find.byKey(const Key('demo-mode-switch'));
    expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
    expect(prefs.getString('${demoPrefixFor(demoAccountId)}state'), isNull);
    expect(prefs.getString('${other}state'), 'untouched');
    await tester.pumpWidget(const SizedBox());
  });

  test('the demo refuses registration and identity commands', () async {
    final demo = DemoHarness();
    for (final path in ['/api/v1/auth/register', '/api/v1/me/applications']) {
      final reply = await demo.post(path, {}, 'key');
      expect(reply['http'], anyOf(404, 409), reason: path);
    }
  });

  testWidgets('help stays closed, opens with no data and is not on Home', (
    tester,
  ) async {
    final fixture = InvestorFixture();
    final app = await start(tester, fixture);
    final copy = const InvestorStrings();
    expect(find.text(copy.helpAvailableTitle), findsNothing);
    app.go('/wallet');
    await tester.pumpAndSettle();
    final title = find.text(copy.helpAvailableTitle);
    await reveal(tester, title);
    expect(find.text(copy.helpAvailableBody), findsNothing);
    // The text ships with the app, so a dead network changes nothing.
    fixture.intercept = (_) async => http.Response('{}', 503);
    await tester.tap(title);
    await tester.pumpAndSettle();
    expect(find.text(copy.helpAvailableBody), findsOneWidget);
  });

  test('capital-risk disclosures are complete', () {
    const copy = InvestorStrings();
    expect(copy.welcomeRisk, contains('may be lost'));
    expect(copy.opportunityCapitalAtRisk, contains('at risk'));
    expect(copy.calculatorDisclaimer, contains('not guaranteed'));
    final register = File(
      'docs/redesign/HELP_TEXT_REGISTER.md',
    ).readAsStringSync();
    for (final key in [
      'welcomeRisk',
      'opportunityCapitalAtRisk',
      'calculatorDisclaimer',
      'helpAvailableBody',
      'helpParticipationBody',
      'helpShipmentBody',
      'helpRealisedBody',
    ]) {
      expect(register, contains(key));
    }
  });
}
