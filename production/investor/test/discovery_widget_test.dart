import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/widgets/investor_financial.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_event.dart';

import 'participation_fixtures.dart';
import 'participation_test.dart' show start, review, click;

void main() {
  testWidgets(
    'discovery searches beyond the first page without manually loading it',
    (tester) async {
      final fixture = InvestorFixture()..discoveryHasMore = true;
      final router = await start(tester, fixture);
      router.go('/shipments');
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('discovery-search')),
        'Second',
      );
      await tester.pumpAndSettle();
      expect(find.text('Second opportunity'), findsOneWidget);
      expect(find.text('Agricultural goods'), findsNothing);
      expect(find.text('1 opportunities shown'), findsOneWidget);
      expect(fixture.discoveryQueries.last, {'q': 'Second'});
    },
  );
  testWidgets('dashboard shows exact loaded totals and partial-page warning', (
    tester,
  ) async {
    final f = InvestorFixture()..portfolioHasMore = true;
    await start(tester, f);
    expect(tester.widgetList<InvestorMoneyFact>(find.byType(InvestorMoneyFact)).any((w)=>w.label=='Recorded contributions'&&w.cents=='5000'),isTrue);
    expect(tester.widgetList<InvestorMoneyFact>(find.byType(InvestorMoneyFact)).any((w)=>w.label=='Recorded refunds'&&w.cents=='0'),isTrue);
    expect(tester.widgetList<InvestorLedgerKpi>(find.byType(InvestorLedgerKpi)).any((w)=>w.label=='Contributions after refunds'&&w.cents=='5000'),isTrue);
    expect(
      find.text('Partial summary — more holdings are available.'),
      findsOneWidget,
    );
    expect(tester.widgetList<InvestorMoneyFact>(find.byType(InvestorMoneyFact)).any((w)=>w.label=='Money reserved for withdrawal'&&w.cents=='0'),isTrue);
  });
  testWidgets(
    'dashboard uses account-wide status counts with more holdings available',
    (tester) async {
      final f = InvestorFixture()
        ..portfolioHasMore = true
        ..portfolioSummary = {
          'contributedCents': '15000',
          'refundedCents': '0',
          'holdingCount': '5',
          'statusCounts': {'live': '2', 'completed': '2', 'other': '1'},
        };
      await start(tester, f);
      expect(find.text('Account holdings: 5'), findsOneWidget);
      expect(find.text('Active holdings: 2'), findsOneWidget);
      expect(find.text('Completed holdings: 2'), findsOneWidget);
      expect(
        find.text('Holdings with other listing statuses: 1'),
        findsOneWidget,
      );
      expect(find.text('Holdings shown: 1'), findsOneWidget);
    },
  );
  testWidgets('dashboard distinguishes posted loss from projected proceeds', (
    tester,
  ) async {
    final f = InvestorFixture()..statementJourney = true;
    await start(tester, f);
    expect(tester.widgetList<InvestorMoneyFact>(find.byType(InvestorMoneyFact)).any((w)=>w.label=='Posted capital'&&w.cents=='5000'),isTrue);
    expect(tester.widgetList<InvestorLedgerKpi>(find.byType(InvestorLedgerKpi)).any((w)=>w.label=='Posted profit / loss'&&w.cents=='-101'),isTrue);
    expect(tester.widgetList<InvestorMoneyFact>(find.byType(InvestorMoneyFact)).any((w)=>w.label=='Recorded allocation payout'&&w.cents=='4899'),isTrue);
    expect(find.text('Posted allocations: 1'), findsOneWidget);
    expect(
      find.text(
        'All posted allocations in this statement are loaded. Expected returns are not included. Recorded payout is not proof of external payment.',
      ),
      findsOneWidget,
    );
  });
  testWidgets(
    'discovery search keeps focus, combines filters and clears them',
    (tester) async {
      final f = InvestorFixture();
      final router = await start(tester, f);
      router.go('/shipments');
      await tester.pumpAndSettle();
      final search = find.byKey(const Key('discovery-search'));
      await tester.enterText(search, 'missing');
      await tester.pumpAndSettle();
      expect(find.text('No matching opportunities'), findsOneWidget);
      final editable = find.descendant(
        of: search,
        matching: find.byType(EditableText),
      );
      expect(tester.widget<EditableText>(editable).focusNode.hasFocus, isTrue);
      await tester.enterText(search, 'India');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(find.text('1 opportunities shown'), findsOneWidget);
      await tester.tap(find.text('Search and filters'));
      await tester.pumpAndSettle();
      final fields = find.byType(DropdownButtonFormField<String>);
      expect(fields, findsNWidgets(3));
      await tester.ensureVisible(fields.at(0));
      await tester.tap(fields.at(0));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Food').last);
      await tester.pumpAndSettle();
      await tester.ensureVisible(fields.at(1));
      await tester.tap(fields.at(1));
      await tester.pumpAndSettle();
      await tester.tap(find.text('India').last);
      await tester.pumpAndSettle();
      await tester.ensureVisible(fields.at(2));
      await tester.tap(fields.at(2));
      await tester.pumpAndSettle();
      await tester.tap(find.text('United Arab Emirates').last);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Apply filters'));
      await tester.tap(find.text('Apply filters'));
      await tester.pumpAndSettle();
      expect(find.text('1 opportunities shown'), findsOneWidget);
      await tester.ensureVisible(find.text('Clear filters'));
      await tester.tap(find.text('Clear filters'));
      await tester.pumpAndSettle();
      expect(tester.widget<TextFormField>(search).controller!.text, isEmpty);
      expect(find.text('1 opportunities shown'), findsOneWidget);
    },
  );
  testWidgets(
    'discovery failure retries and session replacement resets search',
    (tester) async {
      final f = InvestorFixture();
      final router = await start(tester, f);
      f.listingsFailure = true;
      router.go('/shipments');
      await tester.pumpAndSettle();
      expect(find.text('Unable to load'), findsOneWidget);
      f.listingsFailure = false;
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text('Agricultural goods'), findsOneWidget);
      final search = find.byKey(const Key('discovery-search'));
      await tester.enterText(search, 'missing');
      await tester.pumpAndSettle();
      final auth = BlocProvider.of<AuthBloc>(tester.element(search));
      auth.add(const AuthSignOutRequested());
      await tester.pumpAndSettle();
      auth.add(const AuthCredentialSubmitted('new'));
      await tester.pumpAndSettle();
      router.go('/shipments');
      await tester.pumpAndSettle();
      expect(find.text('Agricultural goods'), findsOneWidget);
    },
  );
  testWidgets('confirmed contribution refreshes previously loaded discovery', (
    tester,
  ) async {
    final f = InvestorFixture()..hideFundedListing = true;
    final router = await start(tester, f);
    router.go('/shipments');
    await tester.pumpAndSettle();
    expect(find.text('Agricultural goods'), findsOneWidget);
    final before = f.listingReads;
    await review(tester, router);
    await click(tester, 'Confirm contribution');
    expect(f.writes, 1);
    router.go('/shipments');
    await tester.pumpAndSettle();
    expect(f.listingReads, greaterThan(before));
    expect(find.text('No opportunities available'), findsOneWidget);
  });
}
