// Home screen review captures, not approved goldens. From production/investor:
//   flutter test --update-goldens test/visual/home_review_capture.dart
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/app.dart';
import 'package:shehnat_investor/demo/demo_app.dart';
import 'package:shehnat_investor/demo/demo_backend.dart';
import 'package:shehnat_investor/demo/demo_controls.dart';
import 'package:shehnat_investor/demo/demo_engine.dart';
import 'package:shehnat_investor/demo/demo_stores.dart';
import 'package:shehnat_investor/widgets/investor_hero_art.dart';

import '../participation_fixtures.dart';

const _out = 'candidates/home-review';
const _root = ValueKey('home-review');
final _now = DateTime.utc(2027, 1, 10, 9);
const _sizes = {
  'phone': Size(390, 844),
  'phone-full': Size(390, 2400),
  'tablet': Size(834, 1600),
  'desktop': Size(1440, 1500),
};

Future<void> _loadFonts() async {
  Future<void> load(String family, String asset) =>
      (FontLoader(family)..addFont(rootBundle.load(asset))).load();
  const package = 'packages/shehnat_ui';
  for (final family in ['Inter', 'Manrope']) {
    await load('$package/$family', '$package/assets/fonts/$family.ttf');
  }
  await load('MaterialIcons', 'fonts/MaterialIcons-Regular.otf');
  await load('Roboto', '$package/assets/fonts/Inter.ttf');
}

Widget _fixtureApp(InvestorFixture fixture) => ShehnatInvestorApp(
  sessionRepository: FixtureSessionRepository(initialCredential: 'fixture'),
  createClient: (_) => fixture.client(),
  pendingStore: fixture.store,
);

void main() {
  setUpAll(_loadFonts);

  Future<void> shoot(WidgetTester tester, String state, Widget app) async {
    for (final size in _sizes.entries) {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size.value;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(RepaintBoundary(key: _root, child: app));
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        final context = tester.element(find.byType(Scaffold).first);
        for (final art in InvestorIllustration.values) {
          await precacheImage(
            AssetImage(InvestorHeroArt.assetPath(art)),
            context,
          );
        }
      });
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: '$state ${size.key}');
      await expectLater(
        find.byKey(_root),
        matchesGoldenFile('$_out/$state-${size.key}.png'),
      );
    }
  }

  testWidgets('populated', (tester) async {
    await shoot(
      tester,
      'normal',
      ShehnatInvestorApp(
        sessionRepository: const DemoSessionRepository(),
        createClient: (token) => ApiClient(
          baseUrl: 'https://demo.invalid',
          token: token,
          httpClient: DemoBackend(
            () => DemoEngine.fresh(_now, seed: 7),
            clock: () => _now,
          ),
        ),
      ),
    );
  });

  testWidgets('demo', (tester) async {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await shoot(
      tester,
      'demo',
      DemoApp(
        prefs: prefs,
        clock: () => _now,
        controls: DemoControls(exit: () async {}, reset: () async {}),
      ),
    );
  });

  testWidgets('large text and very large amounts', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final fixture = InvestorFixture()
      ..intercept = (request) async => request.url.path == '/api/v1/me/wallet'
          ? http.Response(
              jsonEncode({
                'currency': 'USD',
                'walletBalanceCents': '98765432109876543',
                'withdrawalHoldCents': '12345678901234',
                'complianceHoldCents': '500',
                'withdrawalRestricted': false,
                'financialExecutionEnabled': true,
              }),
              200,
            )
          : null;
    await shoot(tester, 'large', _fixtureApp(fixture));
  });

  testWidgets('no listings', (tester) async {
    await shoot(
      tester,
      'no-listings',
      _fixtureApp(InvestorFixture(empty: true)),
    );
  });

  testWidgets('listings unavailable', (tester) async {
    final fixture = InvestorFixture()..listingsFailure = true;
    await shoot(tester, 'error', _fixtureApp(fixture));
  });
}
