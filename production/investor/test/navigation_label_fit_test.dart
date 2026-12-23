// Loads the shipped font, which would stay loaded for other files if the
// runner merged them into one process.
@Tags(['skip_very_good_optimization'])
library;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/screens/shell.dart';
import 'package:shehnat_investor/theme/shehnat_theme.dart';

void main() {
  // The default test font is not the shipped one, so widths would mean nothing.
  setUpAll(() async {
    final inter = FontLoader('packages/shehnat_ui/Inter')
      ..addFont(rootBundle.load('packages/shehnat_ui/assets/fonts/Inter.ttf'));
    await inter.load();
  });

  // The narrowest bottom menu that shows labels, and the narrow side menu.
  for (final size in const [Size(390, 844), Size(1024, 768)]) {
    testWidgets('each menu label stays on one line at ${size.width.round()} '
        'wide', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.reset);
      const copy = InvestorStrings();
      final labels = [
        copy.home,
        copy.navExplore,
        copy.navInvestments,
        copy.wallet,
        copy.navAccount,
      ];
      for (var selected = 0; selected < labels.length; selected++) {
        await tester.pumpWidget(
          MaterialApp(
            theme: investorTheme(),
            localizationsDelegates: const [InvestorStrings.delegate],
            home: AdaptiveInvestorShell(
              selectedIndex: selected,
              onSelected: (_) {},
              labels: labels,
              body: const SizedBox.shrink(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        for (final label in labels) {
          // The side menu draws only the selected label; the rest are tooltips.
          if (size.width >= 840 && label != labels[selected]) continue;
          final paragraph = tester.renderObject<RenderParagraph>(
            find.text(label),
          );
          final lines = paragraph
              .getBoxesForSelection(
                TextSelection(baseOffset: 0, extentOffset: label.length),
              )
              .map((box) => box.top.round())
              .toSet();
          expect(lines, hasLength(1), reason: '$label, tab $selected selected');
        }
      }
    });
  }
}
