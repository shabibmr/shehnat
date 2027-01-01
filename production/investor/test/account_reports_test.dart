import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';

import 'participation_fixtures.dart';
import 'participation_test.dart' show start;

void main() {
  const copy = InvestorStrings();

  testWidgets('Account statement (PROF-07) opens on the month to date', (
    tester,
  ) async {
    final router = await start(
      tester,
      InvestorFixture()..statementJourney = true,
    );
    router.go('/profile/account-statement');
    await tester.pumpAndSettle();

    final now = DateTime.now().toUtc();
    final month = now.month.toString().padLeft(2, '0');
    final today = now.day.toString().padLeft(2, '0');
    expect(find.byKey(const Key('screen-PROF-07')), findsOneWidget);
    expect(find.text('01-$month-${now.year}'), findsOneWidget);
    expect(find.text('$today-$month-${now.year}'), findsOneWidget);
    expect(find.text(copy.availableWalletBalance), findsOneWidget);
    expect(find.text(copy.totalAdded), findsOneWidget);
    expect(find.text(copy.totalWithdrawn), findsOneWidget);
    expect(find.byKey(const Key('statement-export')), findsOneWidget);

    await tester.tap(find.byKey(const Key('statement-period-from')));
    await tester.pumpAndSettle();
    expect(find.byType(DatePickerDialog), findsOneWidget);
  });

  testWidgets('My trades (PROF-08) opens on the month to date', (
    tester,
  ) async {
    final router = await start(tester, InvestorFixture());
    router.go('/profile/my-trades');
    await tester.pumpAndSettle();

    final now = DateTime.now().toUtc();
    final month = now.month.toString().padLeft(2, '0');
    expect(find.byKey(const Key('screen-PROF-08')), findsOneWidget);
    expect(find.text('01-$month-${now.year}'), findsOneWidget);
    expect(find.text(copy.netInvested), findsOneWidget);
    expect(find.text(copy.totalProfit), findsOneWidget);
    expect(find.text(copy.totalReceived), findsOneWidget);
    expect(find.byKey(const Key('statement-export')), findsOneWidget);
    expect(find.byType(TabBar), findsNothing);
  });

  testWidgets('Gains and losses (PROF-09) shows empty state when no returns', (
    tester,
  ) async {
    final router = await start(tester, InvestorFixture());
    router.go('/profile/gains-and-losses');
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('screen-PROF-09')), findsOneWidget);
    expect(find.text(copy.noPostedSettlements), findsOneWidget);
  });

  testWidgets('Gains and losses (PROF-09) shows the period and its totals', (
    tester,
  ) async {
    final router = await start(
      tester,
      InvestorFixture()..statementJourney = true,
    );
    router.go('/profile/gains-and-losses');
    await tester.pumpAndSettle();

    final now = DateTime.now().toUtc();
    final month = now.month.toString().padLeft(2, '0');
    expect(find.text('01-$month-${now.year}'), findsOneWidget);
    expect(find.text(copy.totalGains), findsOneWidget);
    expect(find.text(copy.totalLosses), findsOneWidget);
    expect(find.byKey(const Key('statement-export')), findsOneWidget);
    // The fixture's settlement is posted on 10 December 2026.
    final inPeriod = now.year == 2026 && now.month == 12 && now.day >= 10;
    expect(
      find.text('10-12-2026'),
      inPeriod ? findsOneWidget : findsNothing,
    );
    expect(
      find.text(copy.reportNoMatchingRows),
      inPeriod ? findsNothing : findsOneWidget,
    );
  });

  testWidgets(
    'Gains and losses (PROF-09) shows conflict callout on mismatched totals',
    (tester) async {
      final fixture = InvestorFixture()
        ..statementJourney = true
        ..returnsSummary = {
          'allocationCount': '2',
          'capitalCents': '9999',
          'profitLossCents': '100',
          'payoutCents': '10099',
          'snapshot': statementReturnsSnapshot,
        };
      final router = await start(tester, fixture);
      router.go('/profile/gains-and-losses');
      await tester.pumpAndSettle();

      expect(find.text(copy.postedStatementConflict), findsOneWidget);
    },
  );

  testWidgets('Profit and loss statement (PROF-10) sets out the period', (
    tester,
  ) async {
    final emptyRouter = await start(tester, InvestorFixture());
    emptyRouter.go('/profile/profit-and-loss');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('screen-PROF-10')), findsOneWidget);
    expect(find.text(copy.noPostedSettlements), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());

    final router = await start(
      tester,
      InvestorFixture()..statementJourney = true,
    );
    router.go('/profile/profit-and-loss');
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('statement-export')), findsOneWidget);
    expect(find.byType(Table), findsNothing);
    // The fixture's settlement is posted on 10 December 2026.
    final now = DateTime.now().toUtc();
    if (now.year == 2026 && now.month == 12 && now.day >= 10) {
      expect(find.text(copy.lessCapitalInvested), findsOneWidget);
      expect(find.text('\$48.99'), findsOneWidget);
      expect(find.text('-\$50.00'), findsOneWidget);
      expect(find.text('-\$1.01'), findsNWidgets(2));
      expect(find.text('-2.02%'), findsOneWidget);
    } else {
      expect(find.text(copy.reportNoMatchingRows), findsOneWidget);
    }
  });
}
