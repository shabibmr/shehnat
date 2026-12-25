import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shehnat_investor/app.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/demo/demo_backend.dart';
import 'package:shehnat_investor/demo/demo_controls.dart';
import 'package:shehnat_investor/demo/demo_rules.dart';
import 'package:shehnat_investor/features/authentication/domain/repositories/session_repository.dart';
import 'package:shehnat_investor/demo/demo_app.dart';
import 'package:shehnat_investor/demo/demo_engine.dart';
import 'package:shehnat_investor/demo/demo_stores.dart';

import '../investor_states.dart';

class _UnverifiedRealFixture extends DemoBackend {
  _UnverifiedRealFixture(super.engine, {required super.clock});

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final response = await super.send(request);
    if (request.method != 'GET' || !request.url.path.endsWith('/me/party')) {
      return response;
    }
    final body = jsonDecode(
      await response.stream.bytesToString(),
    ) as Map<String, dynamic>;
    body.addAll(blockedPartyStates['draft']!);
    body['equity_eligible'] = false;
    return http.StreamedResponse(
      Stream.value(utf8.encode(jsonEncode(body))),
      response.statusCode,
      headers: response.headers,
    );
  }
}

/// A real account whose details differ from the demo's placeholders.
class _NamedRealFixture extends DemoBackend {
  _NamedRealFixture(super.engine, {required super.clock});

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final response = await super.send(request);
    final path = request.url.path;
    final own = path.endsWith('/me/party')
        ? {
            'first_name': 'Amina',
            'last_name': 'Khan',
            'display_name': 'Amina Khan',
          }
        : path.endsWith('/me/kyc/profile')
        ? {
            'firstName': 'Amina',
            'lastName': 'Khan',
            'dateOfBirth': null,
            'mobile': {'value': '+971501112233', 'verified': true},
          }
        : null;
    if (request.method != 'GET' || own == null) return response;
    final body = jsonDecode(
      await response.stream.bytesToString(),
    ) as Map<String, dynamic>;
    return http.StreamedResponse(
      Stream.value(utf8.encode(jsonEncode({...body, ...own}))),
      response.statusCode,
      headers: response.headers,
    );
  }
}

void main() {
  test('Home demo invitation persists until KYC approval after first use', () {
    final first = DemoEntry(() async {}, showInvitation: true);
    final returning = DemoEntry(() async {}, showInvitation: false);
    expect(first.showOnHome(knownUnverified: false), isTrue);
    expect(returning.showOnHome(knownUnverified: true), isTrue);
    expect(returning.showOnHome(knownUnverified: false), isFalse);
  });

  late DateTime now;
  late SharedPreferences prefs;

  setUp(() async {
    now = DateTime.utc(2027, 1, 10, 9);
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  Widget root({Key? key}) => DemoRoot(
    key: key,
    prefs: prefs,
    clock: () => now,
    real: (_) => ShehnatInvestorApp(
      sessionRepository: const DemoSessionRepository(),
      createClient: (token) => ApiClient(
        baseUrl: 'https://demo.invalid',
        token: token,
        httpClient: DemoBackend(() => DemoEngine.fresh(now), clock: () => now),
      ),
    ),
  );

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> tall(WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 6000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Future<void> go(WidgetTester tester, String location) async {
    GoRouter.of(tester.element(find.byType(Scaffold).last)).go(location);
    await settle(tester);
  }

  Future<void> enter(WidgetTester tester) async {
    await tester.pumpWidget(root());
    await settle(tester);
    await tester.tap(find.byKey(const Key('try-demo')));
    await settle(tester);
  }

  testWidgets('the demo shows the signed-in user, not a sample person', (
    tester,
  ) async {
    await tall(tester);
    await tester.pumpWidget(
      DemoRoot(
        prefs: prefs,
        clock: () => now,
        real: (_) => ShehnatInvestorApp(
          sessionRepository: const DemoSessionRepository(),
          createClient: (token) => ApiClient(
            baseUrl: 'https://demo.invalid',
            token: token,
            httpClient: _NamedRealFixture(
              () => DemoEngine.fresh(now),
              clock: () => now,
            ),
          ),
        ),
      ),
    );
    await settle(tester);
    await tester.tap(find.byKey(const Key('try-demo')));
    await settle(tester);
    final saved = DemoEngine.restore(
      prefs.getString('${demoPrefixFor(demoAccountId)}state'),
    )!;
    expect(saved.state['displayName'], 'Amina Khan');
    expect(saved.list('banks').first['holder'], 'Amina Khan');
    await go(tester, '/profile');
    await tester.tap(find.text('Personal details'));
    await settle(tester);
    expect(find.text('+971501112233'), findsOneWidget);
    expect(find.textContaining('Sara'), findsNothing);
    expect(find.textContaining('1990-04-12'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('saved demo flags never bypass authentication', (tester) async {
    await tall(tester);
    await prefs.setBool(demoActiveKey, true);
    await prefs.setBool('${demoPrefixFor(demoAccountId)}active', true);
    await tester.pumpWidget(
      DemoRoot(
        prefs: prefs,
        clock: () => now,
        real: (_) => const ShehnatInvestorApp(
          sessionRepository: UnconfiguredSessionRepository(),
        ),
      ),
    );
    await settle(tester);
    expect(find.byKey(const Key('try-demo')), findsNothing);
    expect(find.byKey(const Key('demo-banner')), findsNothing);
    expect(find.byKey(const Key('screen-AUTH-02')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'returning non-KYC account can enter demo again from Home and Profile',
    (tester) async {
      await tall(tester);
      await prefs.setBool('${demoPrefixFor(demoAccountId)}invited', true);
      await tester.pumpWidget(
        DemoRoot(
          prefs: prefs,
          clock: () => now,
          real: (_) => ShehnatInvestorApp(
            sessionRepository: const DemoSessionRepository(),
            createClient: (token) => ApiClient(
              baseUrl: 'https://demo.invalid',
              token: token,
              httpClient: _UnverifiedRealFixture(
                () => DemoEngine.fresh(now),
                clock: () => now,
              ),
            ),
          ),
        ),
      );
      await settle(tester);
      expect(find.byKey(const Key('try-demo')), findsOneWidget);
      await tester.tap(find.byKey(const Key('try-demo')));
      await settle(tester);
      expect(find.byKey(const Key('demo-banner')), findsOneWidget);
      await go(tester, '/profile');
      await tester.tap(find.byKey(const Key('demo-mode-switch')));
      await settle(tester);
      expect(find.byKey(const Key('demo-banner')), findsNothing);
      expect(find.byKey(const Key('try-demo')), findsOneWidget);
      await go(tester, '/profile');
      final toggle = find.byKey(const Key('demo-mode-switch'));
      expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
      await tester.tap(toggle);
      await settle(tester);
      expect(find.byKey(const Key('demo-banner')), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('enter, survive a refresh, exit, then reset', (tester) async {
    await tall(tester);
    await enter(tester);
    expect(find.byKey(const Key('demo-banner')), findsOneWidget);
    expect(find.byKey(const Key('screen-AUTH-02')), findsNothing);
    final saved = DemoEngine.restore(
      prefs.getString('${demoPrefixFor(demoAccountId)}state'),
    )!;

    // A rebuild from storage, as after a page refresh.
    await tester.pumpWidget(root(key: UniqueKey()));
    await settle(tester);
    expect(find.byKey(const Key('demo-banner')), findsOneWidget);
    expect(
      DemoEngine.restore(
        prefs.getString('${demoPrefixFor(demoAccountId)}state'),
      )!.state['rng'],
      saved.state['rng'],
    );

    await go(tester, '/profile');
    await tester.tap(find.byKey(const Key('demo-mode-switch')));
    await settle(tester);
    expect(find.byKey(const Key('demo-banner')), findsNothing);
    expect(find.byKey(const Key('screen-DASH-01')), findsOneWidget);
    expect(prefs.getString('${demoPrefixFor(demoAccountId)}state'), isNotNull);

    await go(tester, '/profile');
    await tester.tap(find.byKey(const Key('demo-mode-switch')));
    await settle(tester);
    await go(tester, '/profile');
    now = now.add(const Duration(minutes: 2));
    await settle(tester);
    await tester.pump(const Duration(seconds: 1));
    final grown = DemoEngine.restore(
      prefs.getString('${demoPrefixFor(demoAccountId)}state'),
    )!.deals.length;
    expect(grown, greaterThan(4));
    await tester.tap(find.text('Reset demo'));
    await settle(tester);
    await tester.tap(find.text('Reset demo').last);
    await settle(tester);
    expect(
      DemoEngine.restore(
        prefs.getString('${demoPrefixFor(demoAccountId)}state'),
      )!.deals,
      hasLength(4),
    );
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('every screen loads from the demo', (tester) async {
    await tall(tester);
    await enter(tester);
    final state = DemoEngine.restore(
      prefs.getString('${demoPrefixFor(demoAccountId)}state'),
    )!;
    final id = state.deals.first['id'] as String;
    for (final location in [
      '/home',
      '/shipments',
      '/shipments/$id',
      '/shipments/$id/invest',
      '/portfolio',
      '/wallet',
      '/wallet/add',
      '/wallet/withdraw',
      '/profile',
      '/profile/bank-accounts',
      '/profile/documents',
      '/profile/notifications',
      '/profile/equity',
      '/profile/equity/capital',
      '/profile/equity/treasury',
      '/kyc/status',
      '/kyc',
    ]) {
      await go(tester, location);
      expect(tester.takeException(), isNull, reason: location);
      expect(
        find.byKey(const Key('demo-banner')),
        findsOneWidget,
        reason: location,
      );
      expect(
        find.text('Simulated records only. No real-money transactions.'),
        findsNothing,
        reason: location,
      );
      expect(find.textContaining('Unable to'), findsNothing, reason: location);
      final router = GoRouter.of(tester.element(find.byType(Scaffold).last));
      expect('${router.routeInformationProvider.value.uri}', location);
      expect(
        find.byType(CircularProgressIndicator),
        findsNothing,
        reason: location,
      );
      final failures = [
        for (final text in tester.widgetList<Text>(find.byType(Text)))
          if (RegExp(
            r'unable|could not|cannot|unavailable|not available|failed|disabled|required',
            caseSensitive: false,
          ).hasMatch(text.data ?? ''))
            text.data,
      ];
      // Standing disclosure copy matches too; a failed load would add more.
      expect(
        failures.length,
        lessThanOrEqualTo(location.contains("/shipments/") ? 5 : 1),
        reason: "$location: $failures",
      );
    }
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('invest on screen, watch it pay out, no secure storage', (
    tester,
  ) async {
    await tall(tester);
    await enter(tester);
    final id =
        DemoEngine.restore(
              prefs.getString('${demoPrefixFor(demoAccountId)}state'),
            )!.deals.first['id']
            as String;
    await go(tester, '/shipments/$id/invest');
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('participation-amount')),
        matching: find.byType(EditableText),
      ),
      '1000',
    );
    await tester.tap(find.text('Review investment'));
    await settle(tester);
    await tester.tap(find.byType(Checkbox));
    await settle(tester);
    await tester.tap(find.text('Confirm investment'));
    await settle(tester);
    expect(
      DemoEngine.restore(
        prefs.getString('${demoPrefixFor(demoAccountId)}state'),
      )!.wallet,
      4900000,
    );

    await go(tester, '/portfolio/$id');
    now = now.add(const Duration(minutes: 5));
    await tester.pump(const Duration(seconds: 1));
    await settle(tester);
    expect(tester.takeException(), isNull);
    final done = DemoEngine.restore(
      prefs.getString('${demoPrefixFor(demoAccountId)}state'),
    )!;
    expect(done.deal(id)['status'], 'completed');
    expect(done.wallet, greaterThan(5000000));
    expect(await const FlutterSecureStorage().readAll(), isEmpty);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('deposit proof uploads in the demo, twice in a row', (
    tester,
  ) async {
    await tall(tester);
    await enter(tester);
    DemoEngine saved() => DemoEngine.restore(
      prefs.getString('${demoPrefixFor(demoAccountId)}state'),
    )!;
    final before = saved().wallet;
    await go(tester, '/wallet/add');
    for (var turn = 1; turn <= 2; turn++) {
      await tester.enterText(find.byType(TextField), '250');
      await tester.tap(find.text('Get transfer reference'));
      await settle(tester);
      expect(saved().list('topups'), hasLength(turn));
      expect(saved().list('topups').last['status'], 'pending');
      await tester.tap(find.text('Upload transfer proof'));
      await settle(tester);
      // Proof received is not money received.
      expect(saved().list('topups').last['status'], 'review');
      expect(saved().wallet, before + (turn - 1) * 25000);
      expect(find.textContaining('Proof received.'), findsOneWidget);
      expect(find.text('We are checking your proof.'), findsWidgets);
      expect(find.text('Upload transfer proof'), findsNothing);
      now = now.add(const Duration(minutes: 5));
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text('Refresh history'));
      await settle(tester);
      expect(saved().wallet, greaterThanOrEqualTo(before + turn * 25000));
      expect(find.text('Added to your wallet.'), findsNWidgets(turn));
      expect(find.textContaining('Proof received.'), findsNothing);
    }
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a demo withdrawal shows its recorded amount and hold', (
    tester,
  ) async {
    await tall(tester);
    await enter(tester);
    DemoEngine saved() => DemoEngine.restore(
      prefs.getString('${demoPrefixFor(demoAccountId)}state'),
    )!;
    final before = saved().wallet;
    await go(tester, '/wallet/withdraw');
    await tester.enterText(find.byType(TextField), '100');
    await tester.tap(find.text('Review request'));
    await settle(tester);
    await tester.tap(find.text('Confirm request'));
    await settle(tester);
    expect(saved().wallet, before - 10000);
    expect(find.text('Request recorded'), findsOneWidget);
    expect(find.textContaining('hold:'), findsWidgets);
    expect(await const FlutterSecureStorage().readAll(), isEmpty);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a live change does not flash a loading state', (tester) async {
    await tall(tester);
    await enter(tester);
    final id =
        DemoEngine.restore(
              prefs.getString('${demoPrefixFor(demoAccountId)}state'),
            )!.deals.first['id']
            as String;
    await go(tester, '/shipments/$id');
    now = now.add(const Duration(seconds: 12));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(CircularProgressIndicator), findsNothing);
    // A determinate funding bar is not a loading flash.
    expect(
      tester
          .widgetList<LinearProgressIndicator>(
            find.byType(LinearProgressIndicator),
          )
          .where((indicator) => indicator.value == null),
      isEmpty,
    );
    await tester.pumpWidget(const SizedBox());
  });
}
