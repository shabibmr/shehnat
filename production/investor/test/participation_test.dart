import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/app.dart';
import 'package:shehnat_investor/participation/submission.dart';
import 'package:shehnat_investor/router/app_router.dart';
import 'package:shehnat_investor/session/session.dart';
import 'package:shehnat_investor/session/token_store.dart';

import 'participation_fixtures.dart';

bool _captureFontsLoaded = false;

Future<ProviderContainer> start(
  WidgetTester tester,
  InvestorFixture fixture,
) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final tokens = MemoryTokenStore();
  await tokens.write('fixture');
  final container = ProviderContainer(
    overrides: [
      tokenStoreProvider.overrideWithValue(tokens),
      sessionRepositoryProvider.overrideWithValue(FixtureSessionRepository(initialCredential: 'fixture')),
      apiClientProvider.overrideWithValue(fixture.client()),
      pendingStoreProvider.overrideWithValue(fixture.store),
    ],
  );
  addTearDown(container.dispose);
  if (const String.fromEnvironment('CAPTURE_DIR').isNotEmpty &&
      !_captureFontsLoaded) {
    for (final item in [('Inter', 'Inter.ttf'), ('Manrope', 'Manrope.ttf')]) {
      await (FontLoader('packages/shehnat_ui/${item.$1}')..addFont(
            rootBundle.load('packages/shehnat_ui/assets/fonts/${item.$2}'),
          ))
          .load();
    }
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
    _captureFontsLoaded = true;
  }
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: const RepaintBoundary(
        key: ValueKey('participation-capture'),
        child: ShehnatInvestorApp(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return container;
}

Future<void> capture(WidgetTester tester, String name) async {
  const directory = String.fromEnvironment('CAPTURE_DIR');
  if (directory.isEmpty) {
    return;
  }
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const ValueKey('participation-capture')),
  );
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File('$directory/$name.png');
    await file.parent.create(recursive: true);
    await file.writeAsBytes(data!.buffer.asUint8List());
    image.dispose();
  });
}

Future<void> reveal(WidgetTester tester, Finder target) async {
  for (var i = 0; i < 20 && target.hitTestable().evaluate().isEmpty; i++) {
    await tester.drag(find.byType(ListView).last, const Offset(0, -350));
    await tester.pumpAndSettle();
  }
  expect(target.hitTestable(), findsOneWidget);
}

Future<void> click(WidgetTester tester, String text) async {
  final target = find.text(text);
  await reveal(tester, target);
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> review(WidgetTester tester, GoRouter router) async {
  router.go('/shipments/$fixtureListingId/invest');
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextFormField), '50.00');
  await click(tester, 'Review contribution');
  await reveal(tester, find.byType(Checkbox));
  await tester.tap(find.byType(Checkbox));
  await tester.pumpAndSettle();
}

void main() {
  test('USD entry remains exact and rejects invalid representations', () {
    expect(centsFromUsd('50.01'), '5001');
    expect(centsFromUsd('0.10'), '10');
    expect(centsFromUsd('99999999.99'), '9999999999');
    for (final input in [
      '0',
      '-1',
      '1.001',
      '1e3',
      'NaN',
      '1,000.00',
      '00.50',
    ]) {
      expect(() => centsFromUsd(input), throwsFormatException);
    }
    expect(validateContribution('500', '1000', '500', '1000'), isNull);
    expect(validateContribution('501', '1000', '1000', '1000'), isNotNull);
    expect(validateContribution('1001', '1000', '2000', '1000'), isNotNull);
  });
  testWidgets(
    'discover, review, confirm, then load the persisted holding and wallet',
    (tester) async {
      final f = InvestorFixture();
      final container = await start(tester, f);
      await capture(tester, "overview");
      container.read(routerProvider).go('/shipments');
      await tester.pumpAndSettle();
      await click(tester, 'View opportunity');
      await capture(tester, 'opportunity');
      await click(tester, 'Review participation');
      await tester.enterText(find.byType(TextFormField), '50.00');
      await click(tester, 'Review contribution');
      expect(f.postedKeys, isEmpty); // Reviewing is never a money command.
      await reveal(tester, find.byType(Checkbox));
      await tester.tap(find.byType(Checkbox));
      await tester.pumpAndSettle();
      await capture(tester, 'review');
      await click(tester, 'Confirm contribution');
      await capture(tester, 'receipt');
      expect(find.text('Contribution confirmed'), findsOneWidget);
      expect(f.writes, 1);
      expect(f.postedAmounts, ['5000']);
      expect(f.store.entries, isEmpty);
      await click(tester, 'View in portfolio');
      expect(
        find.text('Contribution: contribution-1', findRichText: true),
        findsOneWidget,
      );
      container.read(routerProvider).go('/wallet');
      await tester.pumpAndSettle();
      expect(find.text('950.00'), findsOneWidget);
    },
  );
  testWidgets(
    'execution gate permits review but never dispatches a contribution',
    (tester) async {
      final f = InvestorFixture(enabled: false);
      final c = await start(tester, f);
      await review(tester, c.read(routerProvider));
      expect(find.text('Participation is not available yet'), findsOneWidget);
      await reveal(tester, find.text('Confirm contribution'));
      await tester.tap(find.text('Confirm contribution'));
      await tester.pump();
      expect(f.postedKeys, isEmpty);
    },
  );
  testWidgets(
    'lost response survives navigation and retries the same amount and key',
    (tester) async {
      final f = InvestorFixture(failFirst: true);
      final c = await start(tester, f);
      await review(tester, c.read(routerProvider));
      await click(tester, 'Confirm contribution');
      expect(find.text('Unconfirmed submission'), findsOneWidget);
      expect(f.store.entries.length, 1);
      final saved = f.postedKeys.single;
      c.read(routerProvider).go('/wallet');
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      final resumed = await start(tester, f);
      resumed.read(routerProvider).go('/shipments/$fixtureListingId/invest');
      await tester.pumpAndSettle();
      expect(find.byType(TextFormField), findsNothing);
      await reveal(tester, find.byType(Checkbox));
      await tester.tap(find.byType(Checkbox));
      await tester.pumpAndSettle();
      await click(tester, 'Retry same contribution');
      expect(f.postedKeys, [saved, saved]);
      expect(f.writes, 1);
      expect(f.postedAmounts, ['5000', '5000']);
      expect(
        find.text(
          'The existing contribution was recovered. It was not posted again.',
        ),
        findsOneWidget,
      );
    },
  );
  testWidgets('server rejection never becomes a success receipt', (
    tester,
  ) async {
    final f = InvestorFixture(reject: true);
    final c = await start(tester, f);
    await review(tester, c.read(routerProvider));
    await click(tester, 'Confirm contribution');
    expect(find.text('Contribution confirmed'), findsNothing);
    expect(find.text('Not confirmed'), findsOneWidget);
    expect(f.store.entries, isEmpty);
  });
  testWidgets('unapproved investor cannot review or send a contribution', (
    tester,
  ) async {
    final f = InvestorFixture(verified: false);
    final c = await start(tester, f);
    c.read(routerProvider).go('/shipments/$fixtureListingId/invest');
    await tester.pumpAndSettle();
    expect(find.text('Verification required'), findsOneWidget);
    await click(tester, 'Review contribution');
    expect(find.text('Review your contribution'), findsNothing);
    expect(f.postedKeys, isEmpty);
  });
  testWidgets('empty discovery is explicit and has no sample listings', (
    tester,
  ) async {
    final f = InvestorFixture(empty: true);
    final c = await start(tester, f);
    c.read(routerProvider).go('/shipments');
    await tester.pumpAndSettle();
    expect(find.text('No opportunities available'), findsOneWidget);
    expect(find.text('Open a sample shipment'), findsNothing);
  });
}
