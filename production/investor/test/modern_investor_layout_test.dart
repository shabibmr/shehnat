import 'package:shehnat_investor/widgets/investor_art_panel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/screens/scaffold_page.dart';
import 'package:shehnat_investor/screens/shell.dart';
import 'package:shehnat_investor/widgets/investor_funding_progress.dart';
import 'package:shehnat_investor/widgets/investor_layout.dart';

void main() {
  test('funding ratio uses integer cents and rejects invalid values', () {
    expect(fundingBasisPoints('6425', '10000'), 6425);
    expect(fundingBasisPoints('1', '3'), 3333);
    expect(fundingBasisPoints('9007199254740993', '9007199254740993'), 10000);
    expect(fundingBasisPoints('0', '100'), 0);
    for (final pair in [('1','0'), ('-1','100'), ('101','100'), ('bad','100')]) {
      expect(fundingBasisPoints(pair.$1, pair.$2), isNull);
    }
  });

  testWidgets('common form frame renders at compact and desktop widths',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    for (final width in [320.0, 390.0, 768.0, 1440.0]) {
      tester.view.physicalSize = Size(width, 900);
      await tester.pumpWidget(MaterialApp(
        theme: shehnatTheme(),
        home: const ScaffoldPage(
          screenId: 'VISUAL',
          title: 'Verification',
          purpose: 'Review your details.',
          illustration: ShehnatArt.verification,
          children: [
            ShehnatTextField(label: 'Name'),
            ScreenButton(label: 'Continue', onPressed: null),
          ],
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('screen-VISUAL')), findsOneWidget);
      expect(find.byKey(const Key('investor-page-introduction')), findsOneWidget);
      expect(find.text('Review your details.'), findsOneWidget);
      expect(find.byType(ShehnatIllustration), findsOneWidget);
      expect(find.text('Name'), findsOneWidget);
      expect(find.text('Continue').hitTestable(), findsOneWidget);
      final introduction = tester.getRect(find.byKey(const Key('investor-page-introduction')));
      final art = tester.getRect(find.byType(ShehnatIllustration));
      expect(introduction.contains(art.center), isTrue);
      final frame = tester.getSize(find.byKey(const ValueKey('investor-content-frame')));
      expect(frame.width, lessThanOrEqualTo(720));
      expect(frame.width, lessThan(width));
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('transparent panel art crosses only its own surface edge', (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final width in [320.0, 390.0, 768.0]) {
      tester.view.physicalSize = Size(width, 900);
      for (final scale in [1.0, 2.0]) {
        await tester.pumpWidget(MaterialApp(theme: shehnatTheme(),
          home: Builder(builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
            child: const Scaffold(body: SingleChildScrollView(child: InvestorArtPanel(
              title: 'Funding overview', illustration: ShehnatArt.wallet,
              child: Text('Exact amount: 90071992547412.93'),
            ))),
          ))));
        await tester.pumpAndSettle();
        final art = tester.getRect(find.byType(ShehnatIllustration));
        final heading = tester.getRect(find.text('Funding overview'));
        final body = tester.getRect(find.text('Exact amount: 90071992547412.93'));
        expect(art.overlaps(heading), isFalse);
        expect(art.overlaps(body), isFalse);
        expect(art.top, lessThan(heading.bottom));
        expect(tester.takeException(), isNull);
      }
    }
  });

  testWidgets('compact records retain full values and accessible actions', (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var pressed = false;
    for (final width in [320.0, 390.0, 1440.0]) {
      tester.view.physicalSize = Size(width, 900);
      await tester.pumpWidget(MaterialApp(theme: shehnatTheme(),
        home: Builder(builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(2)),
          child: Scaffold(body: SingleChildScrollView(child: InvestorCompactPanel(
            title: 'Recorded transaction',
            child: Column(children: [
              const ShehnatMetricGroup(minimumCellWidth: 136, items: [
                ShehnatDisplayValue('Exact amount', r'$90071992547412.93', numeric: true),
                ShehnatDisplayValue('Recorded date', '2026-12-16T13:44:00Z'),
              ]),
              const SelectableText('reference-00000000-0000-0000-0000-000000000001'),
              TextButton(onPressed: () => pressed = true, child: const Text('Review record')),
            ]),
          ))),
        ))));
      await tester.pumpAndSettle();
      expect(find.text(r'$90071992547412.93'), findsOneWidget);
      expect(find.text('2026-12-16T13:44:00Z'), findsOneWidget);
      expect(find.text('reference-00000000-0000-0000-0000-000000000001'), findsOneWidget);
      await tester.ensureVisible(find.text('Review record'));
      await tester.tap(find.text('Review record').hitTestable());
      await tester.pumpAndSettle();
      expect(pressed, isTrue);
      pressed = false;
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('adaptive shell preserves the selected body across width changes',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    tester.view.physicalSize = const Size(390, 844);
    await tester.pumpWidget(MaterialApp(
      theme: shehnatTheme(),
      home: AdaptiveInvestorShell(
        selectedIndex: 0,
        onSelected: (_) {},
        labels: const ['Home','Shipments','Portfolio','Wallet','Profile'],
        body: const InvestorContent(child: Text('Retained body')),
      ),
    ));
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Retained body'), findsOneWidget);
    tester.view.physicalSize = const Size(1440, 900);
    await tester.pumpAndSettle();
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.text('Retained body'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
