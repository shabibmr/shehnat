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
          children: [
            ShehnatTextField(label: 'Name'),
            ScreenButton(label: 'Continue', onPressed: null),
          ],
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('screen-VISUAL')), findsOneWidget);
      expect(find.byType(ShehnatPanel), findsOneWidget);
      final frame = tester.getSize(find.byKey(const ValueKey('investor-content-frame')));
      expect(frame.width, lessThanOrEqualTo(720));
      expect(frame.width, lessThan(width));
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
