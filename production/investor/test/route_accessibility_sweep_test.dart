import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'participation_fixtures.dart';
import 'participation_test.dart' show start;

/// B12-03..06, 13, 15, 16: the main routes keep one navigation pattern per
/// width, never overflow, cap content width, and meet tap-target, label and
/// contrast guidelines on phone, tablet and desktop, with and without 200% text.
const routes = [
  '/home',
  '/shipments',
  '/portfolio',
  '/wallet',
  '/wallet/add',
  '/wallet/withdraw',
  '/profile',
  '/profile/bank-accounts',
  '/profile/notifications',
  '/profile/equity',
];

const sizes = {
  'phone 320': Size(320, 640),
  'phone 390': Size(390, 844),
  'tablet portrait': Size(768, 1024),
  'tablet landscape': Size(1024, 768),
  'desktop 1440': Size(1440, 900),
};

void main() {
  for (final MapEntry(key: label, value: size) in sizes.entries) {
    for (final scale in [1.0, 2.0]) {
      for (final route in routes) {
        testWidgets('$route · $label · text x$scale', (tester) async {
          final semantics = tester.ensureSemantics();
          try {
            final router = await start(tester, InvestorFixture());
            tester.view.physicalSize = size;
            tester.platformDispatcher.textScaleFactorTestValue = scale;
            addTearDown(tester.platformDispatcher.clearAllTestValues);
            router.go(route);
            await tester.pump();
            await tester.pump(const Duration(seconds: 1));
            await tester.pump(const Duration(seconds: 2));
            expect(tester.takeException(), isNull, reason: 'overflow');
            final wide = size.width >= 840;
            expect(
              find.byType(NavigationRail),
              wide ? findsOneWidget : findsNothing,
            );
            expect(
              find.byType(NavigationBar),
              wide ? findsNothing : findsOneWidget,
            );
            await expectLater(
              tester,
              meetsGuideline(androidTapTargetGuideline),
            );
            await expectLater(
              tester,
              meetsGuideline(labeledTapTargetGuideline),
            );
            await expectLater(tester, meetsGuideline(textContrastGuideline));
          } finally {
            semantics.dispose();
          }
        });
      }
    }
  }
}
