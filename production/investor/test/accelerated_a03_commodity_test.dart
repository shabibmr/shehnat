import 'package:flutter_test/flutter_test.dart';
import 'information_assertions.dart';

import 'participation_fixtures.dart';
import 'participation_test.dart' show start, reveal;

void main() {
  testWidgets('discovery displays the matching authorized category name', (tester) async {
    final f = InvestorFixture();
    final router = await start(tester, f);
    router.go('/shipments');
    await tester.pumpAndSettle();
    await reveal(tester, find.text('Product category · Food'));
    expect(f.postedKeys, isEmpty);
  });

  testWidgets('opportunity explicitly identifies unavailable commodity details', (tester) async {
    final f = InvestorFixture();
    final router = await start(tester, f);
    router.go('/shipments/$fixtureListingId');
    await tester.pumpAndSettle();
    await reveal(tester, find.text('Commodity details'));
    expectMetric(tester, 'Product category reference', 'food', count: 1);
    expect(find.text('Approved item descriptions, quantities and measurement units are not available in the current investor disclosure.'), findsOneWidget);
    expect(f.postedKeys, isEmpty);
  });
}
