import 'package:flutter/foundation.dart' show Key;
import 'package:flutter_test/flutter_test.dart';
import 'information_assertions.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/participation/data.dart';

import 'participation_fixtures.dart';
import 'participation_test.dart' show start, reveal;

void main() {
  test('B06-11 rejects contradictory allocation and cross-listing responses', () async {
    final fixture = InvestorFixture();
    final repo = InvestorReadRepository(InvestorApi(fixture.client()));
    for (final override in <Map<String,dynamic>>[
      {'id': 'another-listing'},
      {'remaining_cents': '80001'},
      {'manager_deposit_cents': '-1'},
      {'manager_deposit_cents': '100001'},
      {'deposit_waived': true, 'manager_deposit_cents': '0'},
      {'stand_in_cents': '20000'},
    ]) {
      fixture.fundingOverrides = override;
      await expectLater(repo.fundingAllocation(fixtureListingId), throwsFormatException);
    }
    fixture.fundingOverrides = {};
    final result = await repo.fundingAllocation(fixtureListingId);
    expect(result.progress.managerDepositCents, '20000');
    expect(fixture.postedKeys, isEmpty);
  });

  testWidgets('B06-11 displays exact required broker deposit, not an actual payment', (tester) async {
    final f = InvestorFixture();
    final router = await start(tester, f);
    router.go('/shipments/$fixtureListingId');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('opportunity-tab-financials')));
    await tester.pumpAndSettle();
    await reveal(tester, find.text("Broker's Contribution"));
    expectMetric(tester, "Broker's Contribution", r'$200.00', count: 1);
    expect(find.text('Current funding projection, read separately from the approved review. Required amounts are not evidence of payment or a breakdown of actual contributions.'), findsNothing);
    expect(f.postedKeys, isEmpty);
  });

  testWidgets('B06-11 displays required Treasury stand-in instead of waived deposit', (tester) async {
    final f = InvestorFixture(shareholderWaived: true);
    final router = await start(tester, f);
    router.go('/shipments/$fixtureListingId');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('opportunity-tab-financials')));
    await tester.pumpAndSettle();
    await reveal(tester, find.text('Deal Broker deposit waived'));
    expect(find.text('Deal Broker deposit waived'), findsOneWidget);
    expect(find.text('Broker deposit requirement waived'), findsNothing);
    expectMetric(tester, 'Platform contribution', r'$200.00', count: 1);
    expect(find.textContaining("Broker's Contribution"), findsNothing);
    expect(f.postedKeys, isEmpty);
  });
}
