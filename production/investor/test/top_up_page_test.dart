import 'package:flutter_test/flutter_test.dart';
import 'participation_fixtures.dart';
import 'participation_test.dart' show start, click;

Map<String, dynamic> request(String id, String cents, String status) => {
  'id': id, 'amount_cents': cents, 'currency_code': 'USD', 'status': status,
  'created_at': '2026-12-10T00:00:00Z', 'expires_at': null,
};

void main() {
  testWidgets('add funds shows unavailable notice and empty history without payment controls', (tester) async {
    final f = InvestorFixture();
    final router = await start(tester, f);
    router.go('/wallet/add');
    await tester.pumpAndSettle();
    expect(find.text('Payments not available'), findsOneWidget);
    expect(find.text('No payment requests'), findsOneWidget);
    expect(find.text('Pay now'), findsNothing);
    expect(f.postedKeys, isEmpty);
  });

  testWidgets('add funds lists recorded requests, truncation notice, failure and refresh', (tester) async {
    final f = InvestorFixture()
      ..topUps = [request('req-1', '12345', 'review')]
      ..topUpHasMore = true;
    final router = await start(tester, f);
    router.go('/wallet/add');
    await tester.pumpAndSettle();
    expect(find.text('Recorded request status: review'), findsOneWidget);
    expect(find.text('Showing the latest 50 requests only.'), findsOneWidget);
    f.topUpFailure = true;
    await click(tester, 'Refresh history');
    expect(find.text('Unable to load payment history. No payment was initiated.'), findsOneWidget);
    f.topUpFailure = false;
    await click(tester, 'Refresh history');
    expect(find.text('Recorded request status: review'), findsOneWidget);
    expect(f.postedKeys, isEmpty);
  });
}
