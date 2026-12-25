import 'package:flutter/widgets.dart' show Key, ListView, ValueKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_investor/models/records.dart';
import 'package:shehnat_investor/participation/data.dart';
import 'package:shehnat_investor/money.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';

import 'participation_fixtures.dart';
import 'participation_test.dart' show start, review, reveal;
import 'information_assertions.dart';

const label = 'Deal Amount (total planned trade cost)';
const cardLine = 'Deal Amount · USD 1,000.00';

void main() {
  testWidgets('opportunity card displays total deal cost beside the funding target', (tester) async {
    final router = await start(tester, InvestorFixture(invested: false));
    router.go('/shipments');
    await tester.pumpAndSettle();
    expect(find.text(cardLine), findsOneWidget);
    expect(find.text('Target'), findsOneWidget);
  });

  testWidgets('home carousel card displays total deal cost', (tester) async {
    await start(tester, InvestorFixture());
    final card = find.byKey(
      const ValueKey('home-listing-$fixtureListingId'),
      skipOffstage: false,
    );
    expect(
      find.descendant(
        of: card,
        matching: find.textContaining(r'/$1,000'),
        skipOffstage: false,
      ),
      findsOneWidget,
    );
  });

  testWidgets('opportunity detail keeps total deal cost in the overview', (tester) async {
    final router = await start(tester, InvestorFixture());
    router.go('/shipments/$fixtureListingId');
    await tester.pumpAndSettle();
    // The deal amount is the funding target, so the overview states it once.
    expect(
      find.descendant(
        of: find.byKey(const Key('opportunity-overview')),
        matching: find.text(r'$200.00 of $1,000.00 funded'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('review displays deal cost and funding target for the reviewed terms', (tester) async {
    final router = await start(tester, InvestorFixture());
    await review(tester, router);
    // The terms sit above the consent box; reveal only scrolls down.
    await tester.drag(find.byType(ListView).last, const Offset(0, 2000));
    await tester.pumpAndSettle();
    await reveal(tester, find.text(label));
    expectMetric(tester, label, r'$1,000.00', count: 1);
    expectMetric(tester, 'Funding target', r'$1,000.00', count: 1);
  });

  testWidgets('holding displays the cost of its own approved version', (tester) async {
    final router = await start(tester, InvestorFixture());
    router.go('/portfolio/$fixtureListingId?versionId=version-1');
    await tester.pumpAndSettle();
    await reveal(tester, find.text(label));
    expectMetric(tester, label, r'$1,000.00', count: 1);
  });

  testWidgets('portfolio card displays the cost of the version held', (tester) async {
    final router = await start(tester, InvestorFixture());
    router.go('/portfolio');
    await tester.pumpAndSettle();
    await reveal(tester, find.text(label));
    expectMetric(tester, label, r'$2,500.00', count: 1);
  });

  test('a holding without a recorded deal amount shows none, never zero', () {
    final row = holdingFixture()..remove('deal_amount_cents');
    expect(Holding.fromJson(row).dealAmountCents, isNull);
    expect(
      () => Holding.fromJson({...row, 'deal_amount_cents': '12.5'}),
      throwsFormatException,
    );
  });

  test('deal amount is exact approved total cost, not expected sale or minimum', () {
    final listing = ListingSummary.fromJson({
      'id': 'listing', 'name': 'Trade', 'category_id': 'goods',
      'origin_country_id': 'IN', 'destination_country_id': 'AE',
      'funding_target_cents': '12000001', 'expected_sale_cents': '15000000',
      'minimum_investment_cents': '10000', 'manager_capital_pct': '20',
      'investor_profit_pct': '40', 'cycle_days': 30, 'stage': 0,
    });
    expect(listing.dealAmountCents, '12000001');
    expect(listing.dealAmountCents, listing.fundingTargetCents);
    expect(listing.dealAmountCents, isNot(listing.expectedSaleCents));
    expect(const InvestorStrings().dealAmountUsd(
      usdAmountFromCents(listing.dealAmountCents)),
      'Deal Amount · USD 120,000.01');
  });

  test('historical holding amount uses its own approved cost, not sale or actual expenses', () {
    final progress = ListingProgress.fromJson({
      'listingId': 'listing', 'listingVersionId': 'old-revision', 'stage': 2,
      'expectedCostCents': '9000001', 'expectedSaleCents': '13000000',
      'paidExpenseCents': '400001', 'receivedSaleCents': '0',
      'shipments': <Object>[],
    });
    expect(progress.versionId, 'old-revision');
    expect(progress.dealAmountCents, '9000001');
    expect(progress.dealAmountCents, isNot(progress.paidExpenseCents));
  });
}
