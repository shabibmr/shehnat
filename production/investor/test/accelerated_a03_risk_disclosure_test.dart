import 'package:flutter_test/flutter_test.dart';

import 'participation_fixtures.dart';
import 'participation_test.dart' show start, reveal;

void main() {
  testWidgets('opportunity distinguishes rule references from unavailable risk and approval evidence', (tester) async {
    final f = InvestorFixture(invested: false)..participationListingOverrides = {
      'sharia_approved': true,
      'risk_disclosure': 'Unverified fixture disclosure',
      'fee_terms': 'Unverified fixture fee',
    };
    final router = await start(tester, f);
    router.go('/shipments/$fixtureListingId');
    await tester.pumpAndSettle();
    await reveal(tester, find.byTooltip('Understand the risk'));
    expect(find.textContaining('Capital is at risk. Returns are not guaranteed.'), findsOneWidget);
    await tester.tap(find.byTooltip('Understand the risk'));
    await tester.pumpAndSettle();
    expect(find.text('The general capital-risk warning is not an investment-specific legal disclosure.'), findsNothing);
    expect(find.textContaining('Expected sale proceeds are for the whole shipment, not your payout.'), findsOneWidget);
    expect(find.text('Investment-specific risk disclosures, detailed fee terms and compliance approval evidence are not provided by the current listing disclosure.'), findsNothing);
    expect(find.text('A financial rule reference alone does not establish Sharia approval or authorization to execute a financial transaction.'), findsNothing);
    expect(find.textContaining('Unverified fixture'), findsNothing);
    expect(f.postedKeys, isEmpty);
  });
}
