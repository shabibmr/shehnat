import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/widgets/investor_decorative_motion.dart';
import 'package:shehnat_investor/widgets/opportunity_card_surface.dart';

import '../tool/component_gallery.dart';

void main() {
  for (final width in [320.0, 390.0, 768.0, 1200.0]) {
    testWidgets('gallery sections fit $width at normal and large text', (tester) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const InvestorComponentGallery());
      final cubit = tester.element(find.byType(MaterialApp)).read<GalleryCubit>();
      for (final arabic in [false, true]) {
        cubit.change(width: width, arabic: arabic, dark: arabic,
          scale: arabic ? 2 : 1, reduced: true);
        for (final section in GallerySection.values) {
          cubit.change(section: section);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 250));
          final preview = find.byKey(const Key('gallery-preview'));
          expect(preview, findsOneWidget);
          expect(tester.getSize(preview).width, lessThanOrEqualTo(width));
          expect(tester.takeException(), isNull, reason: '$section $width RTL=$arabic');
        }
      }
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('gallery taps are local, states and reduced motion are visible', (tester) async {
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
    cubit.change(section: GallerySection.motion, sampleState: GalleryState.ready, reduced: true);
    await tester.pump();
    expect(find.byType(InvestorDecorativeMotion), findsOneWidget);
    expect(find.byKey(const ValueKey('decorative-entrance')), findsNothing);
    cubit.change(reduced: false, replay: true);
    await tester.pump();
    expect(find.byKey(const ValueKey('decorative-entrance')), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 250));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('extracted card surface preserves details and optional tap', (tester) async {
    var taps = 0;
    await tester.pumpWidget(MaterialApp(theme: shehnatTheme(), home: Scaffold(
      body: OpportunityCardSurface(
        artwork: const SizedBox(height: 40),
        details: const Text('Complete disclosure'),
        tapKey: const Key('fixture-card'),
        onTap: () => taps++,
      ),
    )));
    expect(find.text('Complete disclosure'), findsOneWidget);
    await tester.tap(find.byKey(const Key('fixture-card')));
    expect(taps, 1);
  });
}
