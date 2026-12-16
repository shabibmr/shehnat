import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/screens/shell.dart';

void main() {
  testWidgets('all Dimensions artwork renders without raster assets', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: shehnatTheme(),
      home: Scaffold(body: Wrap(children: [
        for (final art in ShehnatArt.values)
          ShehnatIllustration(art, size: 48),
      ])),
    ));
    expect(find.byType(ShehnatIllustration), findsNWidgets(ShehnatArt.values.length));
    expect(find.byType(Image), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('illustrated action preserves disabled callback', (tester) async {
    var calls = 0;
    await tester.pumpWidget(MaterialApp(
      theme: shehnatTheme(),
      home: Scaffold(body: Column(children: [
        const ShehnatQuickAction(label: 'Unavailable', icon: Icons.add,
          illustration: ShehnatArt.addFunds, onPressed: null),
        ShehnatQuickAction(label: 'Open', icon: Icons.home,
          illustration: ShehnatArt.home, onPressed: () => calls++),
      ])),
    ));
    expect(tester.widget<ShehnatIllustration>(
      find.byType(ShehnatIllustration).first).enabled, isFalse);
    await tester.tap(find.text('Unavailable'));
    expect(calls, 0);
    await tester.tap(find.text('Open'));
    expect(calls, 1);
  });

  testWidgets('five navigation destinations use artwork and retain selection',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var selected = -1;
    await tester.pumpWidget(MaterialApp(
      theme: shehnatTheme(),
      home: AdaptiveInvestorShell(selectedIndex: 0,
        onSelected: (index) => selected = index,
        labels: const ['Home','Shipments','Portfolio','Wallet','Profile'],
        body: const SizedBox()),
    ));
    final bar = tester.widget<NavigationBar>(find.byType(NavigationBar));
    expect(bar.destinations.length, 5);
    for (final destination in bar.destinations.cast<NavigationDestination>()) {
      expect(destination.icon, isA<ShehnatIllustration>());
      expect(destination.selectedIcon, isA<ShehnatIllustration>());
    }
    await tester.tap(find.text('Wallet'));
    expect(selected, 3);
    expect(tester.takeException(), isNull);
  });

  testWidgets('illustrated standard button retains loading and disabled protection', (tester) async {
    var calls = 0;
    await tester.pumpWidget(MaterialApp(
      theme: shehnatTheme(),
      home: Scaffold(body: Column(children: [
        ShehnatButton(label: 'Submitting', illustration: ShehnatArt.documents,
          loading: true, onPressed: () => calls++),
        const ShehnatButton(label: 'Restricted', illustration: ShehnatArt.withdraw,
          onPressed: null),
        ShehnatButton(label: 'Review', illustration: ShehnatArt.portfolio,
          onPressed: () => calls++),
        const ShehnatEmptyState(title: 'No documents',
          illustration: ShehnatArt.documents),
      ])),
    ));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byType(ShehnatIllustration), findsNWidgets(3));
    await tester.tap(find.text('Submitting — loading'));
    await tester.tap(find.text('Restricted'));
    expect(calls, 0);
    await tester.tap(find.text('Review'));
    expect(calls, 1);
    expect(find.text('No documents'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
