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
        if (lines.length > 1) faults.add('split "${word[0]}"');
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

/// Whether the sampler's two colours are only the soft edge of [text] on its
/// background, and [text] itself is readable there. The background is the
/// sampled colour further from [text]; the other must lie between the two.
bool _onlySoftEdges(Color text, Color light, Color dark) {
  final (page, edge) = _ratio(text, light) > _ratio(text, dark)
      ? (light, dark)
      : (dark, light);
  if (_ratio(text, page) < 4.5) return false;
  List<double> rgb(Color c) => [c.r, c.g, c.b];
  final (t, p, e) = (rgb(text), rgb(page), rgb(edge));
  var (along, length) = (0.0, 0.0);
  for (var i = 0; i < 3; i++) {
    along += (e[i] - p[i]) * (t[i] - p[i]);
    length += (t[i] - p[i]) * (t[i] - p[i]);
  }
  final mix = along / length;
  if (mix <= 0 || mix >= 1) return false;
  return [
    for (var i = 0; i < 3; i++) (p[i] + (t[i] - p[i]) * mix - e[i]).abs(),
  ].every((gap) => gap <= 3 / 255);
}

/// Where the node a sampler failure names is on screen, or null if unknown.
Rect? _sampledRect(WidgetTester tester, String block) {
  final id = int.tryParse(
    RegExp(r'SemanticsNode#(\d+)').firstMatch(block)?[1] ?? '',
  );
  SemanticsNode? match;
  bool visit(SemanticsNode node) {
    if (node.id == id) match = node;
    if (match == null) node.visitChildren(visit);
    return match == null;
  }

  for (final view in tester.binding.renderViews) {
    final root = view.owner?.semanticsOwner?.rootSemanticsNode;
    if (root != null) visit(root);
  }
  if (match == null) return null;
  var rect = match!.rect;
  for (SemanticsNode? node = match; node != null; node = node.parent) {
    if (node.transform case final transform?) {
      rect = MatrixUtils.transformRect(transform, rect);
    }
  }
  return rect;
}

/// The colour [element]'s words are painted in, including selectable text.
Color? _paintedColour(Element element) {
  if (element.widget case final EditableText text) return text.style.color;
  RenderParagraph? paragraph;
  void visit(RenderObject object) {
    if (object is RenderParagraph) paragraph ??= object;
    if (paragraph == null) object.visitChildren(visit);
  }

  visit(element.renderObject!);
  return paragraph?.text.style?.color;
}

/// Whether the text named by a sampler failure is a false alarm of that kind.
/// The same words may be painted elsewhere in other colours, so only the
/// sampled copy is judged; if its place is unknown, every copy must pass.
bool _falseAlarm(WidgetTester tester, String block, String label) {
  final colours = [
    for (final c in RegExp(
      r'red:\s*([\d.]+),\s*green:\s*([\d.]+),\s*blue:\s*([\d.]+)',
    ).allMatches(block))
      Color.from(
        alpha: 1,
        red: double.parse(c[1]!),
        green: double.parse(c[2]!),
        blue: double.parse(c[3]!),
      ),
  ];
  final sampled = _sampledRect(tester, block);
  final found = find.text(label).evaluate().where((element) {
    final box = element.renderObject;
    return sampled == null ||
        (box is RenderBox &&
            sampled.contains(
              box.localToGlobal(box.size.center(Offset.zero)) *
                  tester.view.devicePixelRatio,
            ));
  });
  if (colours.length != 2 || found.isEmpty) return false;
  return found.every((element) {
    // Faded text really is painted in a blended colour.
    for (RenderObject? o = element.renderObject; o != null; o = o.parent) {
      if (o is RenderOpacity && o.opacity < 1) return false;
      if (o is RenderAnimatedOpacityMixin && o.opacity.value < 1) return false;
    }
    final colour = _paintedColour(element);
    return colour != null &&
        colour.a == 1 &&
        _onlySoftEdges(colour, colours[0], colours[1]);
  });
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

/// Adds contrast failures to [lowContrast] instead of stopping, so one run
/// reports them all. Everything else fails at once.
Future<void> _expectGuidelines(
  WidgetTester tester,
  String reason,
  List<String> lowContrast,
) async {
  // The sampler can read anti-aliased pixels as the text colour on very short
  // words (the hosted Linux runner does so on the control chips). Artwork
  // captions and control chips are checked by their real colours instead.
  final contrast = await textContrastGuideline.evaluate(tester);
  final captions = {for (final art in InvestorIllustration.values) art.name};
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
        // Selectable text has a value and no label.
        final label = RegExp(
          '(?:label|value): "([^"]*)"',
        ).firstMatch(block)?[1];
        // Only a chip is selectable, so preview text with the same words
        // is still sampled.
        final chip =
            block.contains('hasSelectedState') && chips.contains(label);
        // A text field's node covers its whole box, so on an empty field the
        // sampler compares the outline with the fill. Its text was checked by
        // real colours above.
        final field = block.contains('isTextField') && fields.contains(label);
        return !captions.contains(label) &&
            !chip &&
            !field &&
            !(label != null && _falseAlarm(tester, block, label));
      });
  lowContrast.addAll(low.map((block) => '$reason: $block'));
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
      .where((line) => line.contains('expected tap target size'));
  expect(undersized, isEmpty, reason: reason);
}

void main() {
  setUpAll(_loadFonts);

  test('only soft letter edges excuse a sampled contrast failure', () {
    const ink = Color(0xFF202923);
    const page = Color(0xFFF7F8F5);
    // Sampled on the hosted Linux runner: light captions, mint heading.
    expect(_onlySoftEdges(ink, page, const Color(0xFF838883)), isTrue);
    expect(
      _onlySoftEdges(
        const Color(0xFFE0F2E9),
        const Color(0xFF8CB39E),
        const Color(0xFF004B23),
      ),
      isTrue,
    );
    // Text that really is too pale, and a colour that is not a blend.
    const pale = Color(0xFF838883);
    expect(_onlySoftEdges(pale, page, pale), isFalse);
    expect(_onlySoftEdges(ink, page, const Color(0xFFBD9E41)), isFalse);
  });

  testWidgets('sampled failures are judged by the painted text', (
    tester,
  ) async {
    const block =
        'light - Color(alpha: 1.0000, red: 0.9686, green: 0.9725, '
        'blue: 0.9608, colorSpace:\nColorSpace.sRGB), '
        'dark - Color(alpha: 1.0000, red: 0.5137, green: 0.5333, '
        'blue: 0.5137, colorSpace: ColorSpace.sRGB)';
    Future<bool> judge(Color colour, {double opacity = 1}) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Opacity(
            opacity: opacity,
            child: Text('bank', style: TextStyle(color: colour)),
          ),
        ),
      );
      return _falseAlarm(tester, block, 'bank');
    }

    expect(await judge(const Color(0xFF202923)), isTrue);
    expect(await judge(const Color(0xFF838883)), isFalse);
    expect(await judge(const Color(0xFF202923), opacity: .54), isFalse);
    expect(_falseAlarm(tester, block, 'missing'), isFalse);
  });

  testWidgets('a sampled failure judges only the copy it names', (
    tester,
  ) async {
    const colours =
        'light - Color(alpha: 1.0000, red: 0.9686, green: 0.9725, '
        'blue: 0.9608), dark - Color(alpha: 1.0000, red: 0.5137, '
        'green: 0.5333, blue: 0.5137)';
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: Column(
          children: [
            Text('bank', style: TextStyle(color: Color(0xFF202923))),
            Text('bank', style: TextStyle(color: Color(0xFF838883))),
          ],
        ),
      ),
    );
    bool judge(Finder copy) => _falseAlarm(
      tester,
      'SemanticsNode#${tester.getSemantics(copy).id}(label: "bank"): $colours',
      'bank',
    );
    expect(judge(find.text('bank').first), isTrue);
    expect(judge(find.text('bank').last), isFalse);
    // Without a known place, one pale copy is enough to keep the failure.
    expect(_falseAlarm(tester, colours, 'bank'), isFalse);
    semantics.dispose();
  });

  testWidgets('a sampled failure on selectable text is judged too', (
    tester,
  ) async {
    // Sampled on the hosted Linux runner.
    const colours =
        'light - Color(alpha: 1.0000, red: 0.9686, green: 0.9725, '
        'blue: 0.9608), dark - Color(alpha: 1.0000, red: 0.9412, '
        'green: 0.9490, blue: 0.9333)';
    Future<bool> judge(Widget text) async {
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: text)));
      return _falseAlarm(tester, colours, 'ref');
    }

    const ink = TextStyle(color: Color(0xFF202923));
    const pale = TextStyle(color: Color(0xFFF0F2EE));
    expect(await judge(const SelectableText('ref', style: ink)), isTrue);
    expect(await judge(const SelectableText('ref', style: pale)), isFalse);
    const area = SelectionArea(child: Text('ref', style: ink));
    expect(await judge(area), isTrue);
    const paleArea = SelectionArea(child: Text('ref', style: pale));
    expect(await judge(paleArea), isFalse);
  });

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
      final lowContrast = <String>[];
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
                lowContrast,
              );
            }
          }
        }
      }
      expect(lowContrast, isEmpty);
      semantics.dispose();
    });
  }

  for (final size in const [Size(320, 640), Size(640, 320)]) {
    testWidgets('confirmation dialog follows gallery settings at '
        '${size.width.round()}x${size.height.round()}', (tester) async {
      final semantics = tester.ensureSemantics();
      final lowContrast = <String>[];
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
            await _expectGuidelines(tester, 'dialog $scale $dark', lowContrast);
            await tester.sendKeyEvent(LogicalKeyboardKey.escape);
            await tester.pumpAndSettle();
            expect(find.byType(AlertDialog), findsNothing);
          }
        }
      }
      expect(lowContrast, isEmpty);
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
