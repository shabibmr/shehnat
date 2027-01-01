import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/screens/shell.dart';
import 'package:shehnat_investor/screens/scaffold_page.dart';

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
    final arts = <ShehnatArt>[];
    for (final destination in bar.destinations.cast<NavigationDestination>()) {
      expect(destination.icon, isA<ShehnatIllustration>());
      expect(destination.selectedIcon, isA<ShehnatIllustration>());
      arts.add((destination.icon as ShehnatIllustration).art);
    }
    expect(arts, [
      ShehnatArt.home,
      ShehnatArt.shipment,
      ShehnatArt.investments,
      ShehnatArt.wallet,
      ShehnatArt.profile,
    ]);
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

  testWidgets('illustrated purpose panel supports narrow large-text layout', (tester) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: shehnatTheme(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(2)),
        child: child!,
      ),
      home: const ScaffoldPage(screenId: 'TEST', title: 'Account',
        purpose: 'Review the recorded account information before continuing.',
        illustration: ShehnatArt.documents),
    ));
    expect(find.byType(ShehnatIllustration), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('illustrated confirmation keeps cancellation and summary intact', (tester) async {
    bool? result;
    await tester.pumpWidget(MaterialApp(theme: shehnatTheme(),
      home: Scaffold(body: Builder(builder: (context) => TextButton(
        onPressed: () async {
          result = await showShehnatConfirmation(context,
            title: 'Review request', summary: 'Approval is required.',
            cancelLabel: 'Back', confirmLabel: 'Confirm',
            illustration: ShehnatArt.withdraw);
        }, child: const Text('Open'),
      ))),
    ));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('Approval is required.'), findsOneWidget);
    expect(find.byType(ShehnatIllustration), findsOneWidget);
    await tester.tap(find.text('Back'));
    await tester.pumpAndSettle();
    expect(result, isFalse);
  });

  testWidgets('artwork contrasts on dark signature cards and primary actions', (tester) async {
    await tester.pumpWidget(MaterialApp(theme: shehnatTheme(),
      home: Scaffold(body: Column(children: [
        const ShehnatKpiCard(label: 'Wallet', value: '50000.00',
          currency: 'USD', asOf: 'Recorded', source: 'Internal ledger',
          signature: true, illustration: ShehnatArt.wallet),
        ShehnatButton(label: 'Fund', onPressed: () {},
          illustration: ShehnatArt.addFunds),
        const ShehnatIllustration(ShehnatArt.shipment),
      ])),
    ));
    final art = tester.widgetList<ShehnatIllustration>(
      find.byType(ShehnatIllustration)).toList();
    expect(art[0].onDark, isTrue);
    expect(art[1].onDark, isTrue);
    expect(art[2].onDark, isFalse);
    expect(find.text(r'$50000.00'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
