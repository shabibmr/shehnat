import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_investor_demo/main.dart';

void main() {
  testWidgets(
    'demo is labeled, practice is local, reset and end discard state',
    (tester) async {
      await tester.pumpWidget(
        InvestorDemoApp(clock: () => DateTime.utc(2026, 12, 11)),
      );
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
    },
  );

  testWidgets('sample screens are informational and cleared on reset', (
    tester,
  ) async {
    await tester.pumpWidget(
      InvestorDemoApp(clock: () => DateTime.utc(2026, 12, 11)),
    );
    await tester.tap(find.text('Start demo session'));
    await tester.pumpAndSettle();
    final menu = find.byType(DropdownButton<String>);
    await tester.ensureVisible(menu);
    await tester.tap(menu);
    await tester.pumpAndSettle();
    await tester.tap(find.text('KYC and verification').last);
    await tester.pumpAndSettle();
    expect(
      find.textContaining(
        'Document upload and identity collection are disabled',
      ),
      findsOneWidget,
    );
    expect(find.byType(TextField), findsNothing);
    await tester.ensureVisible(find.text('Reset demo'));
    await tester.tap(find.text('Reset demo'));
    await tester.pumpAndSettle();
    expect(find.text('Explore sample screens'), findsOneWidget);
    expect(
      find.textContaining(
        'Document upload and identity collection are disabled',
      ),
      findsNothing,
    );
    await tester.ensureVisible(find.text('End demo session'));
    await tester.tap(find.text('End demo session'));
    await tester.pumpAndSettle();
  });

  testWidgets(
    'notice marker and review-only withdrawal are reset with session',
    (tester) async {
      await tester.pumpWidget(
        InvestorDemoApp(clock: () => DateTime.utc(2026, 12, 11)),
      );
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
    },
  );

  testWidgets('remaining safe sample journeys share one disposable session', (
    tester,
  ) async {
    await tester.pumpWidget(
      InvestorDemoApp(clock: () => DateTime.utc(2026, 12, 11)),
    );
    Future<void> press(String label) async {
      final button = find.widgetWithText(FilledButton, label);
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();
    }

    Future<void> open(String name) async {
      final menu = find.byType(DropdownButton<String>);
      await tester.ensureVisible(menu);
      await tester.tap(menu);
      await tester.pumpAndSettle();
      await tester.tap(find.text(name).last);
      await tester.pumpAndSettle();
    }

    await press('Start demo session');
    await open('KYC and verification');
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Review sample checklist'),
          )
          .onPressed,
      isNull,
    );
    await open('Sign-in and registration');
    await press('Acknowledge sample consent');
    expect(find.text('Sample consent acknowledged locally.'), findsOneWidget);
    await open('KYC and verification');
    await press('Review sample checklist');
    expect(find.text('Sample checklist reviewed locally.'), findsOneWidget);
    await open('Profile');
    expect(find.text('Sample consent: reviewed'), findsOneWidget);
    expect(find.text('Sample checklist: reviewed'), findsOneWidget);
    await open('Add funds');
    await press('Review fictional top-up');
    expect(find.text('Example reviewed. Wallet unchanged.'), findsOneWidget);
    await open('Equity and treasury');
    await press('View fictional treasury example');
    expect(
      find.text(
        'Sample distribution history: no entries. No real entitlement.',
      ),
      findsOneWidget,
    );
    await open('Shipment details');
    await press('Explore practice contribution');
    await tester.ensureVisible(find.byType(TextField));
    await tester.enterText(find.byType(TextField), '10.01');
    await press('Simulate contribution');
    await open('Investment details');
    expect(
      find.text('Total practice contributions: USD 10.01'),
      findsOneWidget,
    );
    expect(find.text('Practice entry: USD 10.01'), findsOneWidget);
    await tester.tap(find.text('Wallet'));
    await tester.pumpAndSettle();
    expect(find.text('Sample balance: USD 989.99'), findsOneWidget);
    expect(find.text('Local practice debit: USD 10.01'), findsOneWidget);
    await tester.ensureVisible(find.text('Reset demo'));
    await tester.tap(find.text('Reset demo'));
    await tester.pumpAndSettle();
    await open('Profile');
    expect(find.text('Sample consent: not reviewed'), findsOneWidget);
    expect(find.text('Sample checklist: not reviewed'), findsOneWidget);
    await tester.ensureVisible(find.text('End demo session'));
    await tester.tap(find.text('End demo session'));
    await tester.pumpAndSettle();
    expect(find.text('Start demo session'), findsOneWidget);
  });

  testWidgets('timer expires the synthetic session', (tester) async {
    await tester.pumpWidget(
      InvestorDemoApp(
        clock: () => DateTime.utc(2026, 12, 11),
        lifetime: const Duration(seconds: 2),
      ),
    );
    await tester.tap(find.text('Start demo session'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    expect(find.textContaining('Demo session expired'), findsOneWidget);
    expect(find.text('Start demo session'), findsOneWidget);
  });

  testWidgets('simulated bank, deposit, settlement and statement stay local', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(900, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      InvestorDemoApp(clock: () => DateTime.utc(2026, 12, 11)),
    );
    Future<void> press(String label) async {
      final button = find.widgetWithText(FilledButton, label);
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();
    }

    Future<void> open(String name) async {
      final menu = find.byType(DropdownButton<String>);
      await tester.ensureVisible(menu);
      await tester.tap(menu);
      await tester.pumpAndSettle();
      final item = find.text(name);
      await tester.scrollUntilVisible(
        item,
        48,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(item.last);
      await tester.pumpAndSettle();
    }

    await press('Start demo session');
    await open('Sample bank account');
    await press('Save sample payout account');
    expect(find.text('Sample payout account saved locally.'), findsOneWidget);
    await open('Add funds');
    await tester.enterText(find.byType(TextField), '20');
    await press('Record fictional deposit');
    expect(
      find.text('Fictional deposit recorded locally. No payment was sent.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Opportunities'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '10');
    await press('Simulate contribution');
    await open('Shipment progress');
    expect(find.text('Stage 1 recorded 2026-12-01T00:00:00Z'), findsOneWidget);
    await press('Record fictional settlement');
    expect(find.textContaining('Not a ledger posting'), findsWidgets);
    await open('Withdraw funds');
    await tester.enterText(find.byType(TextField), '5');
    await press('Record fictional withdrawal');
    expect(
      find.text('Fictional withdrawal recorded locally. No payout was sent.'),
      findsOneWidget,
    );
    await open('Equity and treasury');
    await press('Record fictional distribution');
    expect(
      find.textContaining('Not a shareholder entitlement'),
      findsOneWidget,
    );
    await open('Practice statement');
    expect(find.text('Opening fictional balance: USD 1000.00'), findsOneWidget);
    expect(find.text('Closing fictional balance: USD 1015.00'), findsOneWidget);
    expect(
      find.textContaining('Not included in the wallet closing'),
      findsOneWidget,
    );
    await tester.ensureVisible(find.text('Reset demo'));
    await tester.tap(find.text('Reset demo'));
    await tester.pumpAndSettle();
    await open('Practice statement');
    expect(find.text('Closing fictional balance: USD 1000.00'), findsOneWidget);
    expect(find.text('Deposit · USD 20.00'), findsNothing);
  });
}
