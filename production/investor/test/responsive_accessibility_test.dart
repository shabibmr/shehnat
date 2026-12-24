import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/screens/shell.dart';
import 'package:shehnat_investor/screens/scaffold_page.dart';
import 'package:shehnat_investor/widgets/shared.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';

void main() {
  testWidgets('adaptive navigation and narrow financial rows remain usable with large text and RTL', (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final semantics = tester.ensureSemantics();
    try {
    for (final size in [const Size(320, 700), const Size(768, 900), const Size(1024, 768), const Size(1440, 900)]) {
      tester.view.physicalSize = size;
      await tester.pumpWidget(MaterialApp(
        theme: shehnatTheme(),
        localizationsDelegates: const [InvestorStrings.delegate],
        home: Builder(builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(2)),
          child: Directionality(textDirection: TextDirection.rtl,
            child: AdaptiveInvestorShell(
              selectedIndex: 0, onSelected: (_) {},
              labels: const ['Home', 'Shipments', 'Portfolio', 'Wallet', 'Profile'],
              body: const ScaffoldPage(screenId: 'TEST', title: 'Wallet', purpose: 'Available balance', children: [
                FigureRow(label: 'Available wallet balance', cents: '9007199254740993'),
                StatusLine(label: 'Verification pending'),
              ]),
            ),
          ),
        )),
      ));
      await tester.pumpAndSettle();
      expect(find.byType(NavigationRail), size.width >= 840 ? findsOneWidget : findsNothing);
      expect(find.byType(NavigationBar), size.width < 840 ? findsOneWidget : findsNothing);
      expect(find.text(r'$90,071,992,547,409.93'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
    } finally {
      semantics.dispose();
    }
  });

  testWidgets('screen button can be reached and activated using keyboard', (tester) async {
    var presses = 0;
    await tester.pumpWidget(MaterialApp(
      theme: shehnatTheme(),
      home: ScaffoldPage(screenId: 'TEST', title: 'Review', purpose: 'Review request',
        children: [ScreenButton(label: 'Review', onPressed: () => presses++)]),
    ));
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(presses, 1);
    expect(tester.getSize(find.byType(FilledButton)).height, greaterThanOrEqualTo(48));
  });

  test('core light theme foreground contrast meets 4.5:1', () {
    double contrast(Color a, Color b) {
      final x = a.computeLuminance(), y = b.computeLuminance();
      return x > y ? (x + .05) / (y + .05) : (y + .05) / (x + .05);
    }
    final t = ShehnatTokens.light;
    for (final (fg, bg) in [(t.ink,t.surface),(t.inkMuted,t.bg),(t.onPrimary,t.primary),(t.signatureInk,t.signatureBg),(t.onSignatureAccent,t.signatureAccent)]) {
      expect(contrast(fg,bg), greaterThanOrEqualTo(4.5));
    }
  });
}
