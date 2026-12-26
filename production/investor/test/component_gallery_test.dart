import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/widgets/investor_decorative_motion.dart';
import 'package:shehnat_investor/widgets/opportunity_card_surface.dart';

import '../tool/component_gallery.dart';

void main() {
  for (final width in [320.0, 390.0, 768.0, 1200.0]) {
    testWidgets('gallery sections fit $width at normal and large text', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const InvestorComponentGallery());
      final cubit = tester
          .element(find.byType(MaterialApp))
          .read<GalleryCubit>();
      // Independent dimensions: language/direction are not aliases for theme,
      // fixture mode, scale, or viewport.
      final appearances = [
        (dark: false, arabic: false, rtl: false, demo: false, scale: 1.0),
        (dark: true, arabic: false, rtl: false, demo: true, scale: 1.15),
        (dark: false, arabic: false, rtl: true, demo: true, scale: 2.0),
        (dark: false, arabic: true, rtl: false, demo: false, scale: 1.15),
        (dark: true, arabic: true, rtl: true, demo: false, scale: 2.0),
        (dark: false, arabic: false, rtl: false, demo: true, scale: 1.5),
        (dark: true, arabic: false, rtl: false, demo: false, scale: 1.5),
        (dark: false, arabic: false, rtl: false, demo: false, scale: 2.0),
        (dark: true, arabic: false, rtl: false, demo: true, scale: 2.0),
        (dark: true, arabic: false, rtl: false, demo: false, scale: 1.0),
        (dark: false, arabic: false, rtl: false, demo: false, scale: 1.15),
      ];
      for (final appearance in appearances) {
        // Test the same component width on a short, landscape-like host too.
        tester.view.physicalSize = Size(
          width,
          appearance.scale == 1.5 ? 480 : 900,
        );
        cubit.change(
          width: width,
          arabic: appearance.arabic,
          rtl: appearance.rtl,
          dark: appearance.dark,
          demo: appearance.demo,
          scale: appearance.scale,
          reduced: true,
        );
        for (final section in GallerySection.values) {
          cubit.change(section: section);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 250));
          final preview = find.byKey(const Key('gallery-preview'));
          expect(preview, findsOneWidget);
          final previewWidth = tester.getSize(preview).width;
          expect(previewWidth, lessThanOrEqualTo(width));
          final context = tester.element(preview);
          expect(MediaQuery.sizeOf(context).width, previewWidth);
          expect(
            MediaQuery.textScalerOf(context).scale(10),
            closeTo(appearance.scale * 10, .001),
          );
          expect(
            Directionality.of(context),
            appearance.rtl ? TextDirection.rtl : TextDirection.ltr,
          );
          expect(
            Theme.of(context).brightness,
            appearance.dark ? Brightness.dark : Brightness.light,
          );
          expect(
            tester.takeException(),
            isNull,
            reason: '$section $width $appearance',
          );
        }
      }
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('gallery taps are local, states and reduced motion are visible', (
    tester,
  ) async {
    // This test verifies the transition from motion to reduced motion.
    tester.platformDispatcher.clearAccessibilityFeaturesTestValue();
    await tester.pumpWidget(const InvestorComponentGallery());
    final cubit = tester.element(find.byType(MaterialApp)).read<GalleryCubit>();
    cubit.change(section: GallerySection.buttons);
    await tester.pump();
    final button = find.byKey(const Key('gallery-button-primary'));
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pump();
    expect(find.text('Preview action only'), findsOneWidget);
    for (final state in GalleryState.values) {
      cubit.change(section: GallerySection.feedback, sampleState: state);
      await tester.pump();
      expect(tester.takeException(), isNull, reason: state.name);
    }
    cubit.change(
      section: GallerySection.motion,
      sampleState: GalleryState.ready,
      reduced: true,
    );
    await tester.pump();
    expect(find.byType(InvestorDecorativeMotion), findsOneWidget);
    expect(find.byKey(const ValueKey('decorative-entrance')), findsNothing);
    cubit.change(reduced: false, replay: true);
    await tester.pump();
    expect(find.byKey(const ValueKey('decorative-entrance')), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 250));
    expect(tester.takeException(), isNull);
    cubit.change(sampleState: GalleryState.success, replay: true);
    // The stream delivers first; the next frame rebuilds.
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const ValueKey('decorative-confirmation')), findsOneWidget);
    expect(find.byKey(const ValueKey('decorative-entrance')), findsNothing);
    await tester.pump(const Duration(milliseconds: 250));
    cubit.change(reduced: true);
    // The stream delivers first; the next frame rebuilds.
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const ValueKey('decorative-confirmation')), findsNothing);
    cubit.change(reduced: false);
    await tester.pump();
    expect(find.byKey(const ValueKey('decorative-confirmation')), findsNothing,
        reason: 'Changing reduced motion back must not replay a finished effect');
    cubit.change(sampleState: GalleryState.error, reduced: false);
    // The stream delivers first; the next frame rebuilds.
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const ValueKey('decorative-confirmation')), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'gallery controls independently select mode, language and direction',
    (tester) async {
      await tester.pumpWidget(const InvestorComponentGallery());
      final cubit = tester
          .element(find.byType(MaterialApp))
          .read<GalleryCubit>();
      Future<void> toggle(String key) async {
        final control = find.byKey(Key(key));
        await tester.ensureVisible(control);
        await tester.tap(control);
        await tester.pumpAndSettle();
      }

      cubit.change(arabic: true);
      await tester.pumpAndSettle();
      expect(cubit.state.arabic, isTrue);
      expect(cubit.state.rtl, isFalse);
      await toggle('gallery-rtl');
      expect(cubit.state.arabic, isTrue);
      expect(cubit.state.rtl, isTrue);
      await toggle('gallery-arabic');
      expect(cubit.state.arabic, isFalse);
      expect(cubit.state.rtl, isTrue);
      await toggle('gallery-demo');
      expect(cubit.state.demo, isTrue);
      expect(
        find.text('Demo presentation fixture • Synthetic only'),
        findsOneWidget,
      );
      expect(find.text(r'$25,000.00'), findsWidgets);
      await toggle('gallery-demo');
      expect(cubit.state.demo, isFalse);
      expect(
        find.text('Normal presentation fixture • Synthetic only'),
        findsOneWidget,
      );
      expect(find.text(r'$12,500.00'), findsWidgets);
      expect(find.text(r'$25,000.00'), findsNothing);
    },
  );

  testWidgets('gallery synthetic review opens and cancels safely by keyboard', (
    tester,
  ) async {
    await tester.pumpWidget(const InvestorComponentGallery());
    final cubit = tester.element(find.byType(MaterialApp)).read<GalleryCubit>();
    cubit.change(section: GallerySection.financial, demo: true);
    await tester.pumpAndSettle();
    final review = find.byKey(const Key('gallery-review-dialog'));
    await tester.ensureVisible(review);
    await tester.tap(review);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text('Preview only. No transaction occurs.'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(cubit.state.action, 'Preview cancelled');
    await tester.ensureVisible(review);
    await tester.tap(review);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm preview'));
    await tester.pumpAndSettle();
    expect(cubit.state.action, 'Preview confirmed only');
    expect(tester.takeException(), isNull);
  });

  testWidgets('extracted card surface preserves details and optional tap', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: shehnatTheme(),
        home: Scaffold(
          body: OpportunityCardSurface(
            artwork: const SizedBox(height: 40),
            details: const Text('Complete disclosure'),
            tapKey: const Key('fixture-card'),
            onTap: () => taps++,
          ),
        ),
      ),
    );
    expect(find.text('Complete disclosure'), findsOneWidget);
    await tester.tap(find.byKey(const Key('fixture-card')));
    expect(taps, 1);
  });
}
