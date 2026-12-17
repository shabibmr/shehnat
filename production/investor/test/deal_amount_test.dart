import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_investor/models/records.dart';
import 'package:shehnat_investor/participation/data.dart';
import 'package:shehnat_investor/money.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';

import 'participation_fixtures.dart';
import 'participation_test.dart' show start, review;

void main() {
  testWidgets('opportunity displays total deal cost and unchanged funding target', (tester) async {
    final router = await start(tester, InvestorFixture());
    router.go('/shipments');
    await tester.pumpAndSettle();
    expect(find.text('Deal Amount (total planned trade cost) · USD 1000.00'), findsOneWidget);
    expect(find.text('Funding target · USD 1000.00'), findsOneWidget);
  });

  testWidgets('review displays deal cost only for the matching reviewed terms', (tester) async {
    final router = await start(tester, InvestorFixture());
    await review(tester, router);
    expect(find.text('Deal Amount (total planned trade cost) · USD 1000.00'), findsOneWidget);
    expect(find.text('Funding target · USD 1000.00'), findsOneWidget);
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
      'Deal Amount (total planned trade cost) · USD 120000.01');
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
