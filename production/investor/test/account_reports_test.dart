import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/features/portfolio/domain/listing_group.dart';
import 'package:shehnat_investor/l10n/information_strings.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

import 'participation_fixtures.dart';
import 'participation_test.dart' show start;

void main() {
  const copy = InvestorStrings();

  testWidgets('Account statement (PROF-07) reuses wallet statement UI', (
    tester,
  ) async {
    final router = await start(tester, InvestorFixture());
    router.go('/profile/account-statement');
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('screen-PROF-07')), findsOneWidget);
    expect(find.text(copy.walletTransactionHistory), findsOneWidget);
    expect(find.text(copy.infoStatementFilters), findsOneWidget);
  });

  testWidgets('My trades (PROF-08) renders holdings and syncs group query', (
    tester,
  ) async {
    final router = await start(tester, InvestorFixture());
    router.go('/profile/my-trades');
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('screen-PROF-08')), findsOneWidget);
    final completedTab = copy.listingGroup(ListingGroup.completed);
    expect(find.text(completedTab), findsOneWidget);
    await tester.tap(find.text(completedTab));
    await tester.pumpAndSettle();
    expect(
      router.routeInformationProvider.value.uri.toString(),
      '/profile/my-trades?group=completed',
    );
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

  testWidgets(
    'Gains and losses (PROF-09) renders summary card, rows, and filters',
    (tester) async {
      final router = await start(
        tester,
        InvestorFixture()..statementJourney = true,
      );
      router.go('/profile/gains-and-losses');
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('screen-PROF-09')), findsOneWidget);
      expect(find.byType(ShehnatSummaryCard), findsOneWidget);
      expect(find.text(copy.reportExportUnavailable), findsOneWidget);
      expect(find.textContaining('-\$1.01'), findsWidgets);

      await tester.ensureVisible(find.text(copy.infoStatementFilters));
      await tester.tap(find.text(copy.infoStatementFilters));
      await tester.pumpAndSettle();

      // Filter to gains only: the -101 loss row should disappear.
      await tester.ensureVisible(
        find.byKey(const Key('gains-losses-outcome-filter')),
      );
      await tester.tap(find.byKey(const Key('gains-losses-outcome-filter')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(copy.reportGainsOnly).last);
      await tester.pumpAndSettle();
      expect(find.text(copy.reportNoMatchingRows), findsOneWidget);

      // Clear restores the row.
      await tester.ensureVisible(find.text(copy.clearFilters));
      await tester.tap(find.text(copy.clearFilters));
      await tester.pumpAndSettle();
      expect(find.text(copy.reportNoMatchingRows), findsNothing);

      // Invalid date shows validation error.
      await tester.ensureVisible(find.byKey(const Key('gains-losses-from')));
      await tester.enterText(
        find.byKey(const Key('gains-losses-from')),
        'not-a-date',
      );
      await tester.ensureVisible(find.text(copy.applyFilters));
      await tester.tap(find.text(copy.applyFilters));
      await tester.pumpAndSettle();
      expect(find.text(copy.invalidPeriod), findsOneWidget);
    },
  );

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

  testWidgets(
    'Profit and loss statement (PROF-10) shows empty and populated summary card',
    (tester) async {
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

      expect(find.byKey(const Key('screen-PROF-10')), findsOneWidget);
      expect(find.byType(ShehnatSummaryCard), findsOneWidget);
      expect(find.text(copy.reportExportUnavailable), findsOneWidget);
      expect(find.text('\$48.99'), findsOneWidget);
      expect(find.text('\$50.00'), findsOneWidget);
      expect(find.text('-\$1.01'), findsOneWidget);
    },
  );
}
