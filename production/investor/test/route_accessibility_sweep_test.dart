import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'participation_fixtures.dart';
import 'participation_test.dart' show start;

/// B12-06/13/15/16: the main routes stay usable on a 320 px phone with 200%
/// text, keep tap targets and labels, and report no layout overflow.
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

void main() {
  for (final route in routes) {
    testWidgets('$route at 320 px and 200% text', (tester) async {
      final semantics = tester.ensureSemantics();
      try {
        final router = await start(tester, InvestorFixture());
        tester.view.physicalSize = const Size(320, 640);
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.platformDispatcher.clearAllTestValues);
        router.go(route);
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        expect(tester.takeException(), isNull, reason: 'overflow on $route');
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      } finally {
        semantics.dispose();
      }
    });
  }
}
