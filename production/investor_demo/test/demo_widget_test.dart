import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_investor_demo/main.dart';

void main() {
  testWidgets('demo is labeled, practice is local, reset and end discard state', (tester) async {
    await tester.pumpWidget(InvestorDemoApp(clock: () => DateTime.utc(2026, 12, 11)));
    expect(find.textContaining('Synthetic data only'), findsOneWidget);
    await tester.tap(find.text('Start demo session'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Opportunities'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '10.01');
    await tester.tap(find.text('Simulate contribution'));
    await tester.pumpAndSettle();
    expect(find.textContaining('No real money moved'), findsOneWidget);
    await tester.tap(find.text('Overview'));
    await tester.pumpAndSettle();
    expect(find.text('Practice contribution: USD 10.01'), findsOneWidget);
    await tester.ensureVisible(find.text('Reset demo'));
    await tester.tap(find.text('Reset demo'));
    await tester.pumpAndSettle();
    expect(find.text('Practice contribution: USD 0.00'), findsOneWidget);
    await tester.ensureVisible(find.text('End demo session'));
    await tester.tap(find.text('End demo session'));
    await tester.pumpAndSettle();
    expect(find.text('Start demo session'), findsOneWidget);
  });

  testWidgets('sample screens are informational and cleared on reset', (tester) async {
    await tester.pumpWidget(InvestorDemoApp(clock: () => DateTime.utc(2026, 12, 11)));
    await tester.tap(find.text('Start demo session'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Explore sample screens'));
    await tester.tap(find.text('Explore sample screens'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('KYC and verification').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('Document upload and identity collection are disabled'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    await tester.ensureVisible(find.text('Reset demo'));
    await tester.tap(find.text('Reset demo'));
    await tester.pumpAndSettle();
    expect(find.text('Explore sample screens'), findsOneWidget);
    expect(find.textContaining('Document upload and identity collection are disabled'), findsNothing);
    await tester.ensureVisible(find.text('End demo session'));
    await tester.tap(find.text('End demo session'));
    await tester.pumpAndSettle();
  });

  testWidgets('notice marker and review-only withdrawal are reset with session', (tester) async {
    await tester.pumpWidget(InvestorDemoApp(clock: () => DateTime.utc(2026, 12, 11)));
    await tester.tap(find.text('Start demo session'));
    await tester.pumpAndSettle();
    Future<void> open(String name) async {
      final menu = find.byType(DropdownButton<String>);
      await tester.ensureVisible(menu);
      await tester.tap(menu);
      await tester.pumpAndSettle();
      await tester.tap(find.text(name).last);
      await tester.pumpAndSettle();
    }
    await open('Notifications');
    await tester.ensureVisible(find.text('Mark sample notice read'));
    await tester.tap(find.text('Mark sample notice read'));
    await tester.pumpAndSettle();
    expect(find.text('Sample notice: read'), findsOneWidget);
    await open('Withdraw funds');
    await tester.ensureVisible(find.text('Review fictional withdrawal'));
    await tester.tap(find.text('Review fictional withdrawal'));
    await tester.pumpAndSettle();
    expect(find.text('Example reviewed. Wallet unchanged.'), findsOneWidget);
    await tester.ensureVisible(find.text('Reset demo'));
    await tester.tap(find.text('Reset demo'));
    await tester.pumpAndSettle();
    await open('Notifications');
    expect(find.text('Sample notice: unread'), findsOneWidget);
    await tester.ensureVisible(find.text('End demo session'));
    await tester.tap(find.text('End demo session'));
    await tester.pumpAndSettle();
  });

  testWidgets('timer expires the synthetic session', (tester) async {
    await tester.pumpWidget(InvestorDemoApp(
      clock: () => DateTime.utc(2026, 12, 11),
      lifetime: const Duration(seconds: 2),
    ));
    await tester.tap(find.text('Start demo session'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    expect(find.textContaining('Demo session expired'), findsOneWidget);
    expect(find.text('Start demo session'), findsOneWidget);
  });
}
