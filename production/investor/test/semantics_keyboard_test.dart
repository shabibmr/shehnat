import 'package:flutter/services.dart';
import 'package:shehnat_investor/widgets/investor_art_panel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/screens/shell.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

const labels = ['Home', 'Shipments', 'Portfolio', 'Wallet', 'Profile'];

Widget shell(Set<int> chosen) => MaterialApp(
  theme: shehnatTheme(),
  home: AdaptiveInvestorShell(
    selectedIndex: 0,
    onSelected: chosen.add,
    labels: labels,
    body: const SizedBox(),
  ),
);

void main() {
  testWidgets(
    'every navigation destination is reachable and activated by keyboard '
    'on phone and desktop',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      for (final size in [const Size(390, 844), const Size(1440, 900)]) {
        tester.view.physicalSize = size;
        final chosen = <int>{};
        await tester.pumpWidget(shell(chosen));
        for (var i = 0; i < 14; i++) {
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump();
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await tester.pump();
        }
        expect(chosen, {0, 1, 2, 3, 4}, reason: 'at $size');
      }
    },
  );

  testWidgets('restored panel headings and keyboard actions retain semantics', (tester) async {
    final semantics = tester.ensureSemantics();
    var presses = 0;
    try {
      await tester.pumpWidget(MaterialApp(theme: shehnatTheme(mint: true),
        home: Scaffold(body: Directionality(textDirection: TextDirection.rtl,
          child: SingleChildScrollView(child: Column(children: [
            const InvestorArtPanel(title: 'Wallet overview', illustration: ShehnatArt.wallet,
              child: InvestorDisclosureList(items: ['Recorded balance is not external custody.'])),
            InvestorCompactPanel(title: 'Recorded transaction',
              child: ShehnatButton(label: 'Review record', onPressed: () => presses++)),
          ])),
        ))));
      await tester.pumpAndSettle();
      for (final title in ['Wallet overview', 'Recorded transaction']) {
        expect(tester.getSemantics(find.text(title)), matchesSemantics(label: title, isHeader: true));
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(presses, 1);
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      expect(tester.takeException(), isNull);
    } finally {
      semantics.dispose();
    }
  });

  testWidgets('panel titles and section headings are exposed as headings', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    try {
      await tester.pumpWidget(
        MaterialApp(
          theme: shehnatTheme(),
          home: const Scaffold(
            body: Column(
              children: [
                ShehnatPanel(title: 'Wallet balances', child: Text('body')),
                ShehnatHeading('Review your application'),
              ],
            ),
          ),
        ),
      );
      for (final title in ['Wallet balances', 'Review your application']) {
        expect(
          tester.getSemantics(find.text(title)),
          matchesSemantics(label: title, isHeader: true),
        );
      }
    } finally {
      handle.dispose();
    }
  });
}
