import 'package:flutter_test/flutter_test.dart';

import 'participation_fixtures.dart';
import 'participation_test.dart' show start;

void main() {
  testWidgets('opportunity distinguishes approved countries from unavailable logistics', (tester) async {
    final f = InvestorFixture(invested: false)..participationListingOverrides = {
      'container_description': 'Restricted fixture container',
      'freight_provider': 'Restricted fixture carrier',
      'transport_mode': 'Restricted fixture mode',
    };
    final router = await start(tester, f);
    router.go('/shipments/$fixtureListingId');
    await tester.pumpAndSettle();
    expect(find.text('India → United Arab Emirates'), findsOneWidget);
    expect(find.text('These are the countries recorded in the approved listing, not a confirmed transport itinerary.'), findsNothing);
    expect(find.text('Detailed route, freight, transport and container information is unavailable in the current investor disclosure.'), findsNothing);
    expect(find.textContaining('Restricted fixture'), findsNothing);
    expect(f.postedKeys, isEmpty);
  });
}
