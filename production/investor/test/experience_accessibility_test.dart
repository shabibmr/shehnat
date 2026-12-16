import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/demo/demo_learning.dart';
import 'package:shehnat_investor/features/guide/domain/guide_catalog.dart';
import 'package:shehnat_investor/features/guide/presentation/guide_learning_panel.dart';
import 'package:shehnat_investor/widgets/investor_financial.dart';

void main() {
  test('both approved palettes maintain text and nontext status contrast', () {
    double contrast(Color a, Color b) {
      final x = a.computeLuminance(), y = b.computeLuminance();
      return x > y ? (x + .05) / (y + .05) : (y + .05) / (x + .05);
    }
    for (final t in [ShehnatTokens.light, ShehnatTokens.mint]) {
      for (final (fg, bg) in [(t.ink,t.surface),(t.inkMuted,t.bg),
        (t.onPrimary,t.primary),(t.signatureInk,t.signatureBg),
        (t.onSignatureAccent,t.signatureAccent)]) {
        expect(contrast(fg,bg), greaterThanOrEqualTo(4.5));
      }
      // Shared status chips and callouts use ink for text; colored icon/border
      // pairs are nontext contrast, not an alternate body-text color.
      for (final color in [t.statusPositive,t.statusAttention,t.statusNegative]) {
        expect(contrast(color,t.surface), greaterThanOrEqualTo(3));
      }
    }
  });

  for (final mint in [false,true]) {
    for (final width in [320.0,1024.0]) {
      testWidgets('local education at 200% RTL, mint=$mint width=$width', (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 760);
        addTearDown(tester.view.reset);
        final progress = GuideProgressCubit();
        addTearDown(progress.close);
        Widget host(Widget child) => MaterialApp(theme: shehnatTheme(mint: mint),
          home: Builder(builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(2)),
            child: Directionality(textDirection: TextDirection.rtl,
              child: Scaffold(body: SingleChildScrollView(
                padding: const EdgeInsets.all(16), child: child))),
          )));
        await tester.pumpWidget(host(GuideLearningPanel(
          catalog: GuideCatalog(guideEditorialDrafts), progress: progress,
          canOpen: (_) => false, onOpen: (_) {},
        )));
        await tester.pumpAndSettle();
        expect(find.text('No reviewed articles match this view.'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(host(const DemoLearningPanel(
          snapshot: DemoJourneySnapshot(contributed: false, funded: false,
            stages: [], posted: false),
        )));
        await tester.pumpAndSettle();
        final amount = find.text(r'$1050.00');
        expect(amount, findsOneWidget);
        final value = tester.widget<Text>(amount);
        expect(value.textDirection, TextDirection.ltr);
        expect(value.textAlign, TextAlign.right);
        expect(find.byType(InvestorMoneyText), findsNWidgets(2));
        expect(tester.takeException(), isNull);
      });
    }
  }
}
