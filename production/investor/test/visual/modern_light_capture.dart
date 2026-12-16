// Explicit candidate capture only. This file is not a default *_test.dart
// regression. Never use --update-goldens against an approved baseline.
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shehnat_investor/app.dart';
import 'package:shehnat_investor/demo/demo_app.dart';
import 'package:shehnat_investor/demo/demo_engine.dart';
import 'package:shehnat_investor/demo/demo_stores.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('capture Modern Light candidate screens in isolated demo', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.utc(2027, 1, 10, 9);
    const boundary = ValueKey('modern-light-candidate');
    Future<void> settle() async {
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }
    Future<void> capture(String name) async {
      expect(tester.takeException(), isNull, reason: name);
      await expectLater(
        find.byKey(boundary),
        matchesGoldenFile('candidates/$name.png'),
      );
    }
    await tester.pumpWidget(RepaintBoundary(
      key: boundary,
      child: DemoRoot(
        prefs: prefs,
        clock: () => now,
        real: (_) => const ShehnatInvestorApp(),
      ),
    ));
    await settle();
    await capture('01-welcome');
    await tester.ensureVisible(find.byKey(const Key('try-demo')));
    await tester.tap(find.byKey(const Key('try-demo')));
    await settle();
    expect(find.byKey(const Key('demo-banner')), findsOneWidget);
    final state = DemoEngine.restore(prefs.getString(demoStateKey))!;
    final id = state.deals.first['id'] as String;
    final screens = <String, String>{
      '02-home': '/home',
      '03-shipments': '/shipments',
      '04-shipment': '/shipments/$id',
      '05-participation': '/shipments/$id/invest',
      '06-portfolio': '/portfolio',
      '07-wallet': '/wallet',
      '08-top-up': '/wallet/add',
      '09-withdrawal': '/wallet/withdraw',
      '10-profile': '/profile',
      '11-bank-accounts': '/profile/bank-accounts',
      '12-documents': '/profile/documents',
      '13-notifications': '/profile/notifications',
      '14-kyc-status': '/kyc/status',
      '15-kyc': '/kyc',
      '16-equity': '/profile/equity',
      '17-capital': '/profile/equity/capital',
      '18-treasury': '/profile/equity/treasury',
    };
    for (final screen in screens.entries) {
      final router = GoRouter.of(tester.element(find.byType(Scaffold).last));
      router.go(screen.value);
      await settle();
      expect('${router.routeInformationProvider.value.uri}', screen.value);
      expect(find.byKey(const Key('demo-banner')), findsOneWidget);
      await capture(screen.key);
    }
    expect(await const FlutterSecureStorage().readAll(), isEmpty);
    await tester.pumpWidget(const SizedBox());
  });
}
