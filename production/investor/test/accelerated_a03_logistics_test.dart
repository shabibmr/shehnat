import 'package:flutter_test/flutter_test.dart';

import 'participation_fixtures.dart';
import 'participation_test.dart' show start, reveal;

void main() {
  testWidgets('opportunity distinguishes approved countries from unavailable logistics', (tester) async {
    final f = InvestorFixture()..participationListingOverrides = {
      'container_description': 'Restricted fixture container',
      'freight_provider': 'Restricted fixture carrier',
      'transport_mode': 'Restricted fixture mode',
    };
    final router = await start(tester, f);
    router.go('/shipments/$fixtureListingId');
    await tester.pumpAndSettle();
    await reveal(tester, find.text('Route and logistics'));
    expect(find.text('Approved origin country · India'), findsOneWidget);
    expect(find.text('Approved destination country · United Arab Emirates'), findsOneWidget);
    expect(find.text('These are the countries recorded in the approved listing, not a confirmed transport itinerary.'), findsOneWidget);
    expect(find.text('Detailed route, freight, transport and container information is unavailable in the current investor disclosure.'), findsOneWidget);
    expect(find.textContaining('Restricted fixture'), findsNothing);
    expect(f.postedKeys, isEmpty);
  });
}
