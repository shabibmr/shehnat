// IR-02.11 gallery checks. These do not replace the owner's visual review.
// Loads the shipped fonts, which would stay loaded for other files if the
// runner merged them into one process.
@Tags(['skip_very_good_optimization'])
library;

import 'dart:math' as math;
import 'dart:ui' show Tristate;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/widgets/investor_hero_art.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

import '../tool/component_gallery.dart';

const _sizes = [
  Size(320, 640),
  Size(640, 320),
  Size(390, 844),
  Size(844, 390),
  Size(768, 1024),
  Size(1024, 768),
  Size(1200, 800),
  Size(800, 1200),
];
const _scales = [1.0, 1.15, 1.5, 2.0];
const _languages = [
  (arabic: false, rtl: false),
  (arabic: false, rtl: true),
  (arabic: true, rtl: true),
];

/// Amount text in these shared-package widgets still breaks mid-number at
/// narrow widths or large text. `shehnat_ui` owns the fix; remove the entries
/// when it lands.
const _knownAmountSplits = [ShehnatKpiCard, ShehnatMoneyRow];

Future<void> _loadFonts() async {
  Future<void> load(String family, String asset) =>
      (FontLoader(family)..addFont(rootBundle.load(asset))).load();
  const package = 'packages/shehnat_ui';
  for (final family in ['Inter', 'Manrope']) {
    await load('$package/$family', '$package/assets/fonts/$family.ttf');
  }
  await load(
    '$package/IBM Plex Sans Arabic',
    '$package/assets/fonts/IBMPlexSansArabic-Regular.ttf',
  );
  await load('MaterialIcons', 'fonts/MaterialIcons-Regular.otf');
  await load('Roboto', '$package/assets/fonts/Inter.ttf');
}

Future<GalleryCubit> _open(WidgetTester tester, Size size) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(const InvestorComponentGallery());
  return tester.element(find.byType(MaterialApp)).read<GalleryCubit>();
}

/// Never pumpAndSettle: the loading state animates for ever.
Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
  await tester.pump(const Duration(seconds: 1));
}

List<GalleryState> _statesFor(GallerySection section) => [
  GalleryState.ready,
  if (section
      case GallerySection.buttons ||
          GallerySection.inputs ||
          GallerySection.shipment ||
          GallerySection.feedback) ...[
    GalleryState.loading,
    GalleryState.empty,
    GalleryState.error,
    GalleryState.restricted,
    GalleryState.disabled,
    GalleryState.success,
  ],
];

/// Visible preview text that is truncated or broken inside a word.
List<String> _textFaults(WidgetTester tester) {
  final faults = <String>[];
  void visit(RenderObject object) {
    if (object is RenderOffstage && object.offstage) return;
    if (object is RenderOpacity && object.opacity == 0) return;
    if (object is RenderAnimatedOpacity && object.opacity.value == 0) return;
    if (object.runtimeType.toString() == '_RenderVisibility') return;
    if (object is RenderParagraph) {
      final text = object.text.toPlainText();
      if (object.didExceedMaxLines) faults.add('truncated "$text"');
      for (final word in RegExp(r'[^\s\-/]+').allMatches(text)) {
        final lines = object
            .getBoxesForSelection(
              TextSelection(baseOffset: word.start, extentOffset: word.end),
            )
            .map((box) => box.top.round())
            .toSet();
        final element = (object.debugCreator! as DebugCreator).element;
        final knownAmount =
            word[0]!.startsWith(r'$') &&
            element.debugGetDiagnosticChain().any(
              (e) => _knownAmountSplits.contains(e.widget.runtimeType),
            );
        if (lines.length > 1 && !knownAmount) faults.add('split "${word[0]}"');
      }
    }
    object.visitChildren(visit);
  }

  visit(tester.renderObject(find.byKey(const Key('gallery-preview'))));
  return faults;
}

/// The gallery's own control chips, found by their `gallery-` keys.
Finder _controlChips() => find.byWidgetPredicate((widget) {
  final key = widget.key;
  return (widget is ChoiceChip || widget is FilterChip) &&
      key is ValueKey<String> &&
      key.value.startsWith('gallery-');
});

double _ratio(Color a, Color b) {
  final (x, y) = (a.computeLuminance(), b.computeLuminance());
  return (math.max(x, y) + .05) / (math.min(x, y) + .05);
}

/// Checks the label, helper and typed text of every enabled text field by
/// their real colours, on the field's fill and on the page behind it (the
/// floating label sits on the outline and the helper sits below the box).
/// Returns the labels it checked.
Set<String> _checkFieldColours(WidgetTester tester, String reason) {
  final checked = <String>{};
  for (final element in find.byType(TextField).evaluate()) {
    final field = element.widget as TextField;
    if (field.enabled == false) continue;
    final of = find.byElementPredicate((e) => e == element);
    final decoration = tester
        .widget<InputDecorator>(
          find.descendant(of: of, matching: find.byType(InputDecorator)),
        )
        .decoration;
    if (!decoration.enabled) continue;
    final page = Theme.of(element).scaffoldBackgroundColor;
    final fill = decoration.filled == true && decoration.fillColor != null
        ? Color.alphaBlend(decoration.fillColor!, page)
        : page;
    final name = decoration.labelText ?? '';
    void check(Color colour, String what) {
      for (final behind in {fill, page}) {
        expect(
          _ratio(Color.alphaBlend(colour, behind), behind),
          greaterThanOrEqualTo(4.5),
          reason: '$name field $what, $reason',
        );
      }
    }

    final texts = find.descendant(of: of, matching: find.byType(RichText));
    for (final text in texts.evaluate()) {
      final paragraph = text.renderObject! as RenderParagraph;
      final words = paragraph.text.toPlainText().trim();
      // Icon glyphs are not text.
      if (words.isEmpty || words.startsWith(RegExp('[\uE000-\uF8FF]'))) {
        continue;
      }
      check(paragraph.text.style!.color!, '"$words"');
    }
    final editable = tester.widget<EditableText>(
      find.descendant(of: of, matching: find.byType(EditableText)),
    );
    check(editable.style.color!, 'typed text');
    checked.add(name);
  }
  return checked;
}

/// Selectable record references are long-press only and as tall as their text.
/// They come from `shehnat_ui`; every other undersized target fails.
Future<void> _expectGuidelines(WidgetTester tester, String reason) async {
  // The sampler can read anti-aliased pixels as the text colour on very short
  // words (the hosted Linux runner does so on the control chips). Artwork
  // captions and control chips are checked by their real colours instead.
  final contrast = await textContrastGuideline.evaluate(tester);
  final captions = {
    for (final art in InvestorIllustration.values) art.name,
    for (final art in ShehnatArt.values) art.name,
    // The gallery's own preview heading: thin Arabic strokes sample low.
    'Preview (limited to available width)',
    'معاينة حسب العرض المتاح',
  };
  final chips = <String>{};
  for (final element in _controlChips().evaluate()) {
    final text = find.descendant(
      of: find.byElementPredicate((e) => e == element),
      matching: find.byType(RichText),
    );
    final label = tester
        .widgetList<RichText>(text)
        .map((t) => t.text)
        .singleWhere(
          (t) => !t.toPlainText().startsWith(RegExp('[\uE000-\uF8FF]')),
        );
    final theme = Theme.of(element).chipTheme;
    final selected = (element.widget as SelectableChipAttributes).selected;
    final fill = selected ? theme.selectedColor! : theme.backgroundColor!;
    final name = label.toPlainText();
    expect(
      _ratio(label.style!.color!, fill),
      greaterThanOrEqualTo(4.5),
      reason: '$name chip, $reason',
    );
    chips.add(name);
  }
  final fields = _checkFieldColours(tester, reason);
  final low = (contrast.reason ?? '')
      .split(RegExp(r'(?=SemanticsNode#)'))
      .where((block) => block.contains('contrast ratio'))
      .where((block) {
        final label = RegExp('label: "([^"]*)"').firstMatch(block)?[1];
        // Only a chip is selectable, so preview text with the same words
        // is still sampled.
        final chip =
            block.contains('hasSelectedState') && chips.contains(label);
        // A text field's node covers its whole box, so on an empty field the
        // sampler compares the outline with the fill. Its text was checked by
        // real colours above.
        final field = block.contains('isTextField') && fields.contains(label);
        return !captions.contains(label) && !chip && !field;
      });
  expect(low, isEmpty, reason: reason);
  for (final name in captions) {
    for (final element in find.text(name).evaluate()) {
      final paragraph = element.renderObject! as RenderParagraph;
      expect(
        _ratio(
          paragraph.text.style!.color!,
          Theme.of(element).scaffoldBackgroundColor,
        ),
        greaterThanOrEqualTo(4.5),
        reason: name,
      );
    }
  }
  await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
  final targets = await androidTapTargetGuideline.evaluate(tester);
  final undersized = (targets.reason ?? '')
      .split('\n')
      .where((line) => line.contains('expected tap target size'))
      .where((line) => !line.contains('isReadOnly'));
  expect(undersized, isEmpty, reason: reason);
}

void main() {
  setUpAll(_loadFonts);

  for (final size in _sizes) {
    testWidgets('layout matrix ${size.width.round()}x${size.height.round()}', (
      tester,
    ) async {
      final cubit = await _open(tester, size);
      final faults = <String>{};
      for (final dark in [false, true]) {
        for (final language in _languages) {
          for (final scale in _scales) {
            for (final section in GallerySection.values) {
              for (final state in _statesFor(section)) {
                cubit.change(
                  width: 1200,
                  dark: dark,
                  arabic: language.arabic,
                  rtl: language.rtl,
                  scale: scale,
                  section: section,
                  sampleState: state,
                  reduced: true,
                );
                await tester.pump();
                await tester.pump(const Duration(milliseconds: 250));
                final where =
                    '${section.name}/${state.name} at $scale '
                    '${language.arabic ? 'ar' : 'en'} '
                    '${language.rtl ? 'rtl' : 'ltr'} '
                    '${dark ? 'mint' : 'light'}';
                expect(tester.takeException(), isNull, reason: where);
                faults.addAll(_textFaults(tester).map((f) => '$f: $where'));
              }
            }
          }
        }
      }
      expect(faults, isEmpty);
    });
  }

  for (final dark in [false, true]) {
    testWidgets('contrast, targets and labels ${dark ? 'mint' : 'light'}', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      // Tall enough that every control of a section is on screen.
      final cubit = await _open(tester, const Size(390, 3600));
      for (final language in _languages) {
        for (final scale in _scales) {
          for (final section in GallerySection.values) {
            for (final state in _statesFor(section)) {
              cubit.change(
                dark: dark,
                arabic: language.arabic,
                rtl: language.rtl,
                scale: scale,
                section: section,
                sampleState: state,
                reduced: true,
              );
              await _settle(tester);
              printOnFailure('${section.name}/${state.name} $scale $language');
              await _expectGuidelines(
                tester,
                '${section.name}/${state.name} $scale ${language.rtl}',
              );
            }
          }
        }
      }
      semantics.dispose();
    });
  }

  for (final size in const [Size(320, 640), Size(640, 320)]) {
    testWidgets('confirmation dialog follows gallery settings at '
        '${size.width.round()}x${size.height.round()}', (tester) async {
      final semantics = tester.ensureSemantics();
      final cubit = await _open(tester, size);
      for (final dark in [false, true]) {
        for (final language in _languages) {
          for (final scale in _scales) {
            cubit.change(
              dark: dark,
              arabic: language.arabic,
              rtl: language.rtl,
              scale: scale,
              section: GallerySection.financial,
              reduced: true,
            );
            await tester.pumpAndSettle();
            final review = find.byKey(const Key('gallery-review-dialog'));
            await tester.ensureVisible(review);
            await tester.tap(review);
            await tester.pumpAndSettle();
            final dialog = tester.element(find.byType(AlertDialog));
            expect(MediaQuery.textScalerOf(dialog).scale(10), scale * 10);
            expect(
              Directionality.of(dialog),
              language.rtl ? TextDirection.rtl : TextDirection.ltr,
            );
            expect(tester.takeException(), isNull);
            await _expectGuidelines(tester, 'dialog $scale $dark');
            await tester.sendKeyEvent(LogicalKeyboardKey.escape);
            await tester.pumpAndSettle();
            expect(find.byType(AlertDialog), findsNothing);
          }
        }
      }
      semantics.dispose();
    });
  }

  testWidgets('every tappable control takes keyboard focus', (tester) async {
    final semantics = tester.ensureSemantics();
    final cubit = await _open(tester, const Size(900, 3600));
    for (final section in GallerySection.values) {
      for (final state in [GalleryState.ready, GalleryState.restricted]) {
        cubit.change(section: section, sampleState: state, reduced: true);
        await _settle(tester);
        final unreachable = <String>[];
        void walk(SemanticsNode node) {
          final data = node.getSemanticsData();
          if (data.hasAction(SemanticsAction.tap) &&
              data.flagsCollection.isEnabled != Tristate.isFalse &&
              data.flagsCollection.isFocused == Tristate.none) {
            unreachable.add('${data.label} ${data.tooltip}');
          }
          node.visitChildren((child) {
            walk(child);
            return true;
          });
        }

        walk(tester.getSemantics(find.byType(MaterialApp)));
        expect(unreachable, isEmpty, reason: '${section.name}/${state.name}');
      }
    }
    cubit.change(section: GallerySection.buttons);
    await _settle(tester);
    final primary = find.byKey(const Key('gallery-button-primary'));
    bool onPrimary() {
      final context = FocusManager.instance.primaryFocus?.context;
      var inside = false;
      context?.visitAncestorElements((element) {
        inside = element.widget.key == const Key('gallery-button-primary');
        return !inside;
      });
      return inside;
    }

    for (var i = 0; i < 60 && !onPrimary(); i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
    }
    expect(onPrimary(), isTrue, reason: 'Tab never reached $primary');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(cubit.state.action, 'Preview action only');
    semantics.dispose();
  });

  testWidgets('states are worded, announced and artwork stays silent', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final cubit = await _open(tester, const Size(390, 3600));
    for (final (state, words) in [
      (GalleryState.error, 'Read failed. Retry the preview.'),
      (GalleryState.empty, 'No recorded items'),
      (GalleryState.restricted, 'Verification required'),
      (GalleryState.success, 'Synthetic success state'),
    ]) {
      cubit.change(section: GallerySection.layout, sampleState: state);
      await _settle(tester);
      expect(find.text(words), findsOneWidget);
    }
    cubit.change(sampleState: GalleryState.error);
    await _settle(tester);
    expect(
      tester.getSemantics(find.text('Read failed. Retry the preview.')),
      isSemantics(isLiveRegion: true),
    );
    cubit.change(sampleState: GalleryState.loading);
    await _settle(tester);
    expect(find.bySemanticsLabel('Loading'), findsOneWidget);
    cubit.change(
      section: GallerySection.illustrations,
      sampleState: GalleryState.ready,
    );
    await _settle(tester);
    expect(find.byType(InvestorHeroArt), findsWidgets);
    expect(
      find.semantics.byPredicate((node) => node.flagsCollection.isImage),
      findsNothing,
    );
    semantics.dispose();
  });

  testWidgets('reduced motion leaves only loading indicators moving', (
    tester,
  ) async {
    final cubit = await _open(tester, const Size(390, 900));
    for (final section in GallerySection.values) {
      cubit.change(section: section, reduced: true);
      await _settle(tester);
      expect(tester.hasRunningAnimations, isFalse, reason: section.name);
    }
    // The appearance changes at once rather than fading.
    cubit.change(dark: true);
    await tester.pump();
    await tester.pump();
    expect(
      Theme.of(tester.element(find.byType(Scaffold).first)).brightness,
      Brightness.dark,
    );
  });
}
