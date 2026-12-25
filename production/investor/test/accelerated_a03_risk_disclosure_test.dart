import 'package:flutter_test/flutter_test.dart';

import 'participation_fixtures.dart';
import 'participation_test.dart' show start;

void main() {
  testWidgets('opportunity distinguishes rule references from unavailable risk and approval evidence', (tester) async {
    final f = InvestorFixture()..participationListingOverrides = {
      'sharia_approved': true,
      'risk_disclosure': 'Unverified fixture disclosure',
      'fee_terms': 'Unverified fixture fee',
    };
    final router = await start(tester, f);
    router.go('/shipments/$fixtureListingId');
    await tester.pumpAndSettle();
    expect(find.byTooltip('Understand the risk'), findsNothing);
    expect(find.textContaining('Capital is at risk. Returns are not guaranteed.'), findsNothing);
    expect(find.textContaining('Unverified fixture'), findsNothing);
    expect(f.postedKeys, isEmpty);
  });
}
