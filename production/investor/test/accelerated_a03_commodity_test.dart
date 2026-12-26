import 'package:flutter_test/flutter_test.dart';

import 'participation_fixtures.dart';
import 'participation_test.dart' show start, reveal;

void main() {
  testWidgets('discovery displays the matching authorized category name', (tester) async {
    final f = InvestorFixture(invested: false);
    final router = await start(tester, f);
    router.go('/shipments');
    await tester.pumpAndSettle();
    // The card leaves the category out; its tab above the list names it.
    await reveal(tester, find.text('Food'));
    expect(find.text('Product category · Food'), findsNothing);
    expect(f.postedKeys, isEmpty);
  });

  testWidgets('opportunity explicitly identifies unavailable commodity details', (tester) async {
    final f = InvestorFixture();
    final router = await start(tester, f);
    router.go('/shipments/$fixtureListingId');
    await tester.pumpAndSettle();
    expect(find.text('Commodity details'), findsNothing);
    expect(find.text('Approved item descriptions, quantities and measurement units are not available in the current investor disclosure.'), findsNothing);
    expect(f.postedKeys, isEmpty);
  });
}
