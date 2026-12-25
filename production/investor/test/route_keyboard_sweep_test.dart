import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'participation_fixtures.dart';
import 'participation_test.dart' show start;

/// IR-16.06, keyboard part: on every main route each enabled control can be
/// reached with Tab. Screen readers on real devices are checked by hand.
const _routes = [
  '/home',
  '/shipments',
  '/shipments/$fixtureListingId',
  '/shipments/$fixtureListingId/details',
  '/shipments/$fixtureListingId/invest',
  '/portfolio',
  '/portfolio/$fixtureListingId',
  '/wallet',
  '/wallet/add',
  '/wallet/withdraw',
  '/profile',
  '/profile/bank-accounts',
  '/profile/documents',
  '/profile/activity',
  '/profile/notifications',
  '/kyc/status',
];

bool _enabled(Widget widget) => switch (widget) {
  ButtonStyleButton() => widget.enabled,
  IconButton() => widget.onPressed != null,
  ListTile() => widget.enabled && widget.onTap != null,
  // Shipment rows are plain tappable rows.
  InkWell(key: ValueKey<String>(:final value)) =>
    value.startsWith('holding-') && widget.onTap != null,
  _ => false,
};

void main() {
  for (final size in [const Size(390, 844), const Size(1440, 900)]) {
    for (final route in _routes) {
      testWidgets('$route · ${size.width.toInt()}: Tab reaches every control', (
        tester,
      ) async {
        FlutterSecureStorage.setMockInitialValues({});
        final router = await start(
          tester,
          // Someone invested is sent on from an opportunity to its tracking.
          InvestorFixture(invested: !route.startsWith('/shipments/')),
        );
        tester.view.physicalSize = size;
        router.go(route);
        await tester.pumpAndSettle();
        expect(router.routeInformationProvider.value.uri.path, route);

        final reached = <Element>{};
        for (var i = 0; i < 150; i++) {
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pumpAndSettle();
          final context = FocusManager.instance.primaryFocus?.context;
          if (context == null) continue;
          reached.add(context as Element);
          context.visitAncestorElements((ancestor) {
            reached.add(ancestor);
            return true;
          });
        }

        final controls = find
            .byElementPredicate(
              (e) => _enabled(e.widget) && TickerMode.valuesOf(e).enabled,
              skipOffstage: false,
            )
            .evaluate();
        expect(controls, isNotEmpty);
        final missed = [
          for (final control in controls)
            if (!reached.contains(control)) control.widget.toStringShort(),
        ];
        expect(missed, isEmpty);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
