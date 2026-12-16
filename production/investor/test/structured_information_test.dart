import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

void main() {
  for (final width in [320.0, 1440.0]) {
    testWidgets('facts retain exact values and fit at width $width', (tester) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(theme: shehnatTheme(),
        home: const Scaffold(body: SingleChildScrollView(child: ShehnatPanel(
          title: 'Recorded settlement', illustration: ShehnatArt.documents,
          child: ShehnatDataGrid(children: [
            ShehnatFact('Posted profit / loss · -\$1.01'),
            ShehnatFact('Closing balance', value: '\$90071992547412.93', emphasis: true),
            ShehnatFact('Country of residence: United Arab Emirates', separator: ': '),
          ]),
        ))),
      ));
      expect(find.text('Posted profit / loss · -\$1.01'), findsOneWidget);
      expect(find.text('\$90071992547412.93'), findsOneWidget);
      expect(find.text('Country of residence: United Arab Emirates'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  for (final mint in [false, true]) {
    testWidgets('emphasized fact label meets text contrast mint=$mint', (tester) async {
      final handle = tester.ensureSemantics();
      try {
        await tester.pumpWidget(MaterialApp(
          theme: shehnatTheme(mint: mint),
          home: const Scaffold(body: ShehnatFact(
            'Net contributed capital · \$50.00', emphasis: true)),
        ));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
      } finally {
        handle.dispose();
      }
    });
  }
}
