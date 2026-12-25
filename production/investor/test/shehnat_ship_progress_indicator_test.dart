import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

Widget host(
  Widget child, {
  bool reduced = false,
  TextDirection direction = TextDirection.ltr,
  double width = 320,
}) => MaterialApp(
  home: MediaQuery(
    data: MediaQueryData(disableAnimations: reduced),
    child: Directionality(
      textDirection: direction,
      child: Scaffold(body: Center(child: SizedBox(width: width, child: child))),
    ),
  ),
);

void main() {
  testWidgets('determinate text is exact and does not advance', (tester) async {
    await tester.pumpWidget(host(const ShehnatShipProgressIndicator(
      basisPoints: 4105,
      label: 'Funding Progress',
      unavailableLabel: 'Unavailable',
    )));
    expect(find.text('41.05%'), findsOneWidget);
    await tester.pump(const Duration(seconds: 8));
    expect(find.text('41.05%'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    expect(tester.takeException(), isNull);
  });

  testWidgets('invalid and missing values are not rendered as progress',
      (tester) async {
    for (final points in <int?>[null, -1, 10001]) {
      await tester.pumpWidget(host(ShehnatShipProgressIndicator(
        basisPoints: points,
        label: 'Funding Progress',
        unavailableLabel: 'Unavailable',
      )));
      expect(find.text('Funding Progress: Unavailable'), findsOneWidget);
      expect(find.byType(ShehnatIllustration), findsNothing);
      expect(find.text('0%'), findsNothing);
    }
  });

  testWidgets('unknown duration never shows a numeric percentage',
      (tester) async {
    await tester.pumpWidget(host(
      const ShehnatShipProgressIndicator.indeterminate(label: 'Loading'),
    ));
    expect(find.text('Loading'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    expect(find.textContaining('%'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    expect(tester.takeException(), isNull);
  });

  testWidgets('reduced motion and narrow RTL layouts remain static',
      (tester) async {
    final indicator = const ShehnatShipProgressIndicator(
      basisPoints: 0,
      label: 'Funding Progress',
      unavailableLabel: 'Unavailable',
      showLabel: false,
    );
    await tester.pumpWidget(host(
      indicator, reduced: true, direction: TextDirection.rtl, width: 48,
    ));
    await tester.pumpAndSettle();
    expect(find.text('0%'), findsOneWidget);
    expect(tester.takeException(), isNull);
    final ship = find.byType(ShehnatIllustration);
    final right = tester.getCenter(ship).dx;
    await tester.pumpWidget(host(indicator, reduced: true, width: 48));
    await tester.pumpAndSettle();
    expect(tester.getCenter(ship).dx, lessThan(right));
    expect(tester.takeException(), isNull);
  });

  testWidgets('completion stops continuous animation', (tester) async {
    await tester.pumpWidget(host(const ShehnatShipProgressIndicator(
      basisPoints: 10000,
      label: 'Funding Progress',
      unavailableLabel: 'Unavailable',
    )));
    await tester.pumpAndSettle();
    expect(find.text('100%'), findsOneWidget);
  });

  testWidgets('native loading transition retains content and fences taps',
      (tester) async {
    var taps = 0;
    bool loading = true;
    final fieldKey = GlobalKey();
    final child = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(key: fieldKey),
        TextButton(onPressed: () => taps++, child: const Text('Continue')),
      ],
    );
    Widget view() => host(ShehnatShipLoading(
      loading: loading,
      label: 'Loading',
      child: child,
    ));
    await tester.pumpWidget(view());
    await tester.pump(const Duration(milliseconds: 200));
    final prior = fieldKey.currentState;
    expect(prior, isNotNull);
    loading = false;
    await tester.pumpWidget(view());
    await tester.pumpAndSettle();
    expect(fieldKey.currentState, same(prior));
    await tester.enterText(find.byType(TextField), 'Retained');
    await tester.tap(find.text('Continue'));
    expect(taps, 1);
    final buttonCenter = tester.getCenter(find.text('Continue'));
    loading = true;
    await tester.pumpWidget(view());
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tapAt(buttonCenter);
    expect(taps, 1);
    loading = false;
    await tester.pumpWidget(view());
    await tester.pumpAndSettle();
    expect(find.text('Retained'), findsOneWidget);
    expect(fieldKey.currentState, same(prior));
    expect(tester.takeException(), isNull);
  });
}
