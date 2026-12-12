import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/startup.dart';

void main() {
  testWidgets(
    'startup hides provider errors and retries from the same screen',
    (tester) async {
      var attempts = 0;
      await tester.pumpWidget(
        InvestorStartup(
          initialize: () async {
            if (++attempts == 1) {
              throw StateError('provider error with details');
            }
            return const MaterialApp(home: Text('Investor ready'));
          },
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('provider error'), findsNothing);
      expect(find.text('Try again'), findsOneWidget);

      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(attempts, 2);
      expect(find.text('Investor ready'), findsOneWidget);
    },
  );

  testWidgets('invalid configuration gives a controlled unavailable screen', (
    tester,
  ) async {
    await tester.pumpWidget(
      InvestorStartup(
        initialize: () async => const InvestorConfigurationError(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Contact support'), findsOneWidget);
    expect(find.text('Try again'), findsNothing);
  });
}
