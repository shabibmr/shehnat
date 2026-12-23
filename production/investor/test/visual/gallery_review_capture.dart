// Candidate captures for the owner's Component Gallery review (IR-02.11).
// Not approved goldens and not part of the test run. From production/investor:
//   flutter test --update-goldens test/visual/gallery_review_capture.dart
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/screens/shell.dart';
import 'package:shehnat_investor/theme/shehnat_theme.dart';
import 'package:shehnat_investor/widgets/investor_hero_art.dart';

import '../../tool/component_gallery.dart';

const _out = 'candidates/gallery-review';
const _root = ValueKey('review-capture');
final _files = <String, List<String>>{};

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

/// Image decoding is asynchronous in widget tests.
Future<void> _paint(WidgetTester tester) async {
  await tester.pump();
  await tester.runAsync(() async {
    final context = tester.element(find.byType(Scaffold).first);
    for (final art in InvestorIllustration.values) {
      await precacheImage(AssetImage(InvestorHeroArt.assetPath(art)), context);
    }
    for (final image in find.byType(Image).evaluate()) {
      await precacheImage((image.widget as Image).image, image);
    }
  });
  await tester.pump(const Duration(seconds: 1));
}

Future<void> _save(Finder finder, String group, String name) async {
  _files.putIfAbsent(group, () => []).add(name);
  await expectLater(finder, matchesGoldenFile('$_out/$name.png'));
}

void main() {
  setUpAll(_loadFonts);
  tearDownAll(() {
    final html = StringBuffer(
      '<!doctype html><meta charset="utf-8"><title>Gallery review</title>'
      '<style>body{font:14px system-ui;background:#888;margin:16px}'
      'figure{display:inline-block;vertical-align:top;margin:0 12px 24px 0}'
      'img{display:block;max-width:420px;border:1px solid #222}</style>'
      '<h1>Component Gallery candidates — not approved</h1>',
    );
    for (final entry in _files.entries) {
      html.write('<h2>${entry.key}</h2>');
      for (final name in entry.value) {
        html.write(
          '<figure><figcaption>$name</figcaption>'
          '<a href="$name.png"><img loading="lazy" src="$name.png"></a></figure>',
        );
      }
    }
    File('test/visual/$_out/index.html').writeAsStringSync(html.toString());
  });

  Future<GalleryCubit> open(WidgetTester tester, Size size) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const RepaintBoundary(key: _root, child: InvestorComponentGallery()),
    );
    return tester.element(find.byType(MaterialApp)).read<GalleryCubit>();
  }

  testWidgets('sections by appearance, direction and text size', (
    tester,
  ) async {
    final cubit = await open(tester, const Size(422, 5000));
    final preview = find.byKey(const Key('gallery-preview'));
    for (final (appearance, dark, rtl) in [
      ('light', false, false),
      ('mint', true, false),
      ('light-rtl', false, true),
      ('mint-rtl', true, true),
    ]) {
      for (final scale in [1.0, 1.15, 1.5, 2.0]) {
        for (final section in GallerySection.values) {
          cubit.change(
            width: 390,
            dark: dark,
            arabic: rtl,
            rtl: rtl,
            scale: scale,
            section: section,
            reduced: true,
          );
          await _paint(tester);
          await _save(
            preview,
            '$appearance ${(scale * 100).round()}%',
            '${section.name}-390-$appearance-${(scale * 100).round()}',
          );
        }
      }
    }
  });

  testWidgets('sections at other widths', (tester) async {
    final cubit = await open(tester, const Size(1232, 5000));
    final preview = find.byKey(const Key('gallery-preview'));
    for (final width in [320.0, 768.0, 1200.0]) {
      for (final scale in [1.0, 2.0]) {
        for (final section in GallerySection.values) {
          cubit.change(
            width: width,
            scale: scale,
            section: section,
            reduced: true,
          );
          await _paint(tester);
          await _save(
            preview,
            '${width.round()} wide ${(scale * 100).round()}%',
            '${section.name}-${width.round()}-light-${(scale * 100).round()}',
          );
        }
      }
    }
  });

  testWidgets('states', (tester) async {
    final cubit = await open(tester, const Size(422, 5000));
    final preview = find.byKey(const Key('gallery-preview'));
    for (final dark in [false, true]) {
      for (final section in [
        GallerySection.buttons,
        GallerySection.inputs,
        GallerySection.shipment,
        GallerySection.feedback,
      ]) {
        for (final state in GalleryState.values) {
          cubit.change(
            dark: dark,
            section: section,
            sampleState: state,
            reduced: true,
          );
          await _paint(tester);
          await _save(
            preview,
            'states ${dark ? 'mint' : 'light'}',
            '${section.name}-${state.name}-${dark ? 'mint' : 'light'}',
          );
        }
      }
    }
  });

  testWidgets('confirmation dialog', (tester) async {
    final cubit = await open(tester, const Size(390, 844));
    for (final (dark, scale) in [(false, 1.0), (true, 2.0)]) {
      cubit.change(
        dark: dark,
        scale: scale,
        section: GallerySection.financial,
        reduced: true,
      );
      await tester.pumpAndSettle();
      final review = find.byKey(const Key('gallery-review-dialog'));
      await tester.ensureVisible(review);
      await tester.tap(review);
      await tester.pumpAndSettle();
      await _save(
        find.byKey(_root),
        'dialog',
        'dialog-${dark ? 'mint' : 'light'}-${(scale * 100).round()}',
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
    }
  });

  testWidgets('navigation at thresholds and in both orientations', (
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
    for (final size in const [
      Size(320, 640),
      Size(640, 320),
      Size(389, 844),
      Size(390, 844),
      Size(844, 390),
      Size(839, 700),
      Size(840, 480),
      Size(1199, 800),
      Size(1200, 800),
    ]) {
      tester.view.physicalSize = size;
      for (final scale in [1.0, 1.15, 1.5, 2.0]) {
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(
          RepaintBoundary(
            key: _root,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: investorTheme(),
              localizationsDelegates: const [InvestorStrings.delegate],
              home: Builder(
                builder: (context) => MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(textScaler: TextScaler.linear(scale)),
                  child: AdaptiveInvestorShell(
                    selectedIndex: 2,
                    onSelected: (_) {},
                    labels: labels,
                    body: const Center(child: Text('Local destination')),
                  ),
                ),
              ),
            ),
          ),
        );
        await _paint(tester);
        final name =
            'shell-${size.width.round()}x${size.height.round()}'
            '-${(scale * 100).round()}';
        await _save(find.byKey(_root), 'navigation thresholds', name);
      }
    }
  });
}
