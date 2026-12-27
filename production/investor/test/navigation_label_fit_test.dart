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
import 'package:shehnat_ui/shehnat_ui.dart';

void main() {
  // The default test font is not the shipped one, so widths would mean nothing.
  setUpAll(() async {
    final inter = FontLoader('packages/shehnat_ui/Inter')
      ..addFont(rootBundle.load('packages/shehnat_ui/assets/fonts/Inter.ttf'));
    await inter.load();
    final arabic = FontLoader('packages/shehnat_ui/IBM Plex Sans Arabic')
      ..addFont(
        rootBundle.load(
          'packages/shehnat_ui/assets/fonts/IBMPlexSansArabic-Regular.ttf',
        ),
      );
    await arabic.load();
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

  // The previous width-only test missed the 390-wide menu's 1.15–1.3x
  // wrapping regression. The fallback must keep all five targets visible and
  // the current destination readable at the requested (not clamped) scale.
  testWidgets('compact labels use measured fit and preserve tap targets', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const copy = InvestorStrings();
    final labels = [
      copy.home,
      copy.navExplore,
      copy.navInvestments,
      copy.wallet,
      copy.navAccount,
    ];
    final semantics = tester.ensureSemantics();
    try {
      for (final (width, scale, safeInsets, expectCaption) in [
      (390.0, 1.15, EdgeInsets.zero, true),
      (390.0, 1.3, EdgeInsets.zero, true),
      (600.0, 1.3, EdgeInsets.zero, false),
      (390.0, 1.0, const EdgeInsets.symmetric(horizontal: 44), true),
      (768.0, 2.0, EdgeInsets.zero, true),
    ]) {
      tester.view.physicalSize = Size(width, 844);
      var selected = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: investorTheme(),
          localizationsDelegates: const [InvestorStrings.delegate],
          home: StatefulBuilder(
            builder: (context, setState) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(scale),
                padding: safeInsets,
                viewPadding: safeInsets,
              ),
              child: AdaptiveInvestorShell(
                selectedIndex: selected,
                onSelected: (index) => setState(() => selected = index),
                labels: labels,
                body: const SizedBox.shrink(),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final caption = find.byKey(const Key('compact-current-destination'));
      final bar = tester.widget<NavigationBar>(find.byType(NavigationBar));
      expect(
        bar.labelBehavior,
        expectCaption
            ? NavigationDestinationLabelBehavior.alwaysHide
            : NavigationDestinationLabelBehavior.alwaysShow,
        reason: '$width wide at scale $scale and insets $safeInsets',
      );
      for (var i = 0; i < labels.length; i++) {
        final target = find.byKey(ValueKey('investor-destination-$i'));
        expect(target, findsOneWidget);
        await tester.tap(target);
        await tester.pumpAndSettle();
        expect(selected, i);
        if (expectCaption) {
          expect(caption, findsOneWidget);
          expect(tester.widget<Text>(caption).data, labels[i]);
          expect(
            MediaQuery.textScalerOf(tester.element(caption)).scale(14),
            closeTo(14 * scale, .01),
          );
        } else {
          expect(caption, findsNothing);
          for (final label in labels) {
            final paragraph = tester.renderObject<RenderParagraph>(
              find.text(label),
            );
            final lines = paragraph
                .getBoxesForSelection(
                  TextSelection(baseOffset: 0, extentOffset: label.length),
                )
                .map((box) => box.top.round())
                .toSet();
            expect(lines, hasLength(1), reason: label);
          }
        }
        expect(tester.takeException(), isNull);
      }
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      }
    } finally {
      semantics.dispose();
    }
  });

  // The side menu once had a fixed width, so enlarged labels broke mid-word.
  for (final (size, inset) in const [
    (Size(840, 480), 0.0),
    (Size(1024, 768), 0.0),
    (Size(1200, 800), 0.0),
    (Size(844, 500), 44.0),
  ]) {
    testWidgets('side menu never breaks a word at ${size.width.round()} wide '
        'with ${inset.round()} inset', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.reset);
      const english = ['Home', 'Opportunities', 'Shipments', 'Wallet', 'Account'];
      const arabic = [
        'الرئيسية',
        'استكشاف',
        'الاستثمارات',
        'المحفظة',
        'الحساب',
      ];
      for (final (labels, theme) in [
        (english, investorTheme()),
        (arabic, shehnatTheme(arabic: true)),
      ]) {
        for (final scale in [1.0, 1.15, 1.5, 2.0]) {
          for (var selected = 0; selected < labels.length; selected++) {
            await tester.pumpWidget(const SizedBox());
            await tester.pumpWidget(
              MaterialApp(
                theme: theme,
                localizationsDelegates: const [InvestorStrings.delegate],
                home: Builder(
                  builder: (context) => MediaQuery(
                    data: MediaQuery.of(context).copyWith(
                      textScaler: TextScaler.linear(scale),
                      padding: EdgeInsets.symmetric(horizontal: inset),
                    ),
                    child: AdaptiveInvestorShell(
                      selectedIndex: selected,
                      onSelected: (_) {},
                      labels: labels,
                      body: const SizedBox.shrink(),
                    ),
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();
            // Only the selected label is drawn unless the menu is extended.
            final extended = tester
                .widget<NavigationRail>(find.byType(NavigationRail))
                .extended;
            for (final label in extended ? labels : [labels[selected]]) {
              final paragraph = tester.renderObject<RenderParagraph>(
                find.text(label).first,
              );
              final lines = paragraph
                  .getBoxesForSelection(
                    TextSelection(baseOffset: 0, extentOffset: label.length),
                  )
                  .map((box) => box.top.round())
                  .toSet();
              expect(lines, hasLength(1), reason: '$label at scale $scale');
            }
          }
        }
      }
    });
  }

  testWidgets('Arabic RTL fixture keeps readable selected caption', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    const labels = [
      'الرئيسية',
      'استكشاف الشحنات',
      'الاستثمارات',
      'المحفظة',
      'الحساب',
    ];
    var selected = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: shehnatTheme(arabic: true, mint: true),
        localizationsDelegates: const [InvestorStrings.delegate],
        home: StatefulBuilder(
          builder: (context, setState) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.6)),
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: AdaptiveInvestorShell(
                selectedIndex: selected,
                onSelected: (index) => setState(() => selected = index),
                labels: labels,
                body: const SizedBox.shrink(),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (var i = 0; i < labels.length; i++) {
      await tester.tap(find.byKey(ValueKey('investor-destination-$i')));
      await tester.pumpAndSettle();
      final caption = find.byKey(const Key('compact-current-destination'));
      expect(tester.widget<Text>(caption).data, labels[i]);
      expect(Directionality.of(tester.element(caption)), TextDirection.rtl);
      expect(tester.takeException(), isNull);
    }
  });
}
