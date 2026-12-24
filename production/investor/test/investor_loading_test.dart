import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/widgets/investor_feedback.dart';

void main() {
  for (final still in [false, true]) {
    testWidgets('loading with reduced motion $still', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: still),
            child: const Scaffold(body: InvestorLoading(showLabel: false)),
          ),
        ),
      );
      final copy = InvestorStrings.of(
        tester.element(find.byType(InvestorLoading)),
      );
      expect(
        find.byType(LinearProgressIndicator),
        still ? findsNothing : findsOneWidget,
      );
      // Without the bar, pending must still be visible.
      expect(
        find.text('${copy.loading}…'),
        still ? findsOneWidget : findsNothing,
      );
    });
  }
}
