import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_investor/app.dart';
import 'package:shehnat_investor/session/session.dart';
import 'package:shehnat_investor/session/token_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('walks all 17 screens and returns to welcome', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [tokenStoreProvider.overrideWithValue(MemoryTokenStore())],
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
    await tester.tap(find.text('Open a sample shipment'));
    await _settle(tester);
    expect(find.byKey(const Key('screen-SHP-03')), findsOneWidget);
    await tester.tap(find.text('Invest'));
    await _settle(tester);
    expect(find.byKey(const Key('screen-SHP-11')), findsOneWidget);
    await tester.pageBack();
    await _settle(tester);
    await tester.pageBack();
    await _settle(tester);

    await _openTab(tester, 'Portfolio');
    expect(find.byKey(const Key('screen-INV-01')), findsOneWidget);
    await tester.tap(find.text('Open a sample investment'));
    await _settle(tester);
    expect(find.byKey(const Key('screen-INV-03')), findsOneWidget);
    await tester.pageBack();
    await _settle(tester);

    await _openTab(tester, 'Wallet');
    expect(find.byKey(const Key('screen-WAL-01')), findsOneWidget);
    await tester.tap(find.text('Add funds'));
    await _settle(tester);
    expect(find.byKey(const Key('screen-WAL-02')), findsOneWidget);
    await tester.pageBack();
    await _settle(tester);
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
  await tester.pump(const Duration(milliseconds: 50));
}

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

Future<void> _openTab(WidgetTester tester, String label) async {
  final target = find.descendant(
    of: find.byType(NavigationBar),
    matching: find.text(label),
  );
  await tester.tap(target);
  await _settle(tester);
}
