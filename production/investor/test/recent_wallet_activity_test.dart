import 'package:flutter_test/flutter_test.dart';

import 'participation_fixtures.dart';
import 'participation_test.dart' show click, start;

Map<String, dynamic> postedRow(int number, {String accountKind = 'wallet'}) => {
  'id': '00000000-0000-4000-8000-${number.toString().padLeft(12, '0')}',
  'kind': 'posted_$number',
  'amount_cents': '-5001',
  'account_kind': accountKind,
  'posted_at': '2026-12-10T10:00:00Z',
};

void main() {
  testWidgets(
    'dashboard reads five unfiltered posted wallet rows and links to the statement',
    (tester) async {
      final fixture = InvestorFixture()
        ..recentWalletItems = [
          for (var number = 6; number > 0; number--) postedRow(number),
        ];
      final router = await start(tester, fixture);

      expect(fixture.statementQueries, [
        {'limit': '5'},
      ]);
      expect(find.text('Recent wallet activity'), findsOneWidget);
      expect(find.text('posted 6'), findsOneWidget);
      expect(find.text('posted 2'), findsOneWidget);
      expect(find.text('posted 1'), findsNothing);
      expect(
        find.textContaining('Posted: 2026-12-10T10:00:00Z'),
        findsNWidgets(5),
      );

      await click(tester, 'View wallet statement');
      expect(router.routeInformationProvider.value.uri.path, '/wallet');
      expect(fixture.statementQueries.last, {'limit': '50'});
    },
  );

  testWidgets(
    'dashboard refresh replaces activity and rejects rows outside the wallet',
    (tester) async {
      final fixture = InvestorFixture()..recentWalletItems = [postedRow(2)];
      await start(tester, fixture);
      expect(find.text('posted 2'), findsOneWidget);
      fixture.recentWalletItems = [postedRow(3, accountKind: 'escrow')];
      await tester.tap(find.byTooltip('Refresh'));
      await tester.pumpAndSettle();
      expect(find.text('posted 2'), findsNothing);
      expect(find.text('posted 3'), findsNothing);
      expect(find.text('Unable to load wallet activity'), findsOneWidget);

      fixture.recentWalletItems = [postedRow(4)];
      await click(tester, 'Retry wallet activity');
      expect(find.text('posted 4'), findsOneWidget);
      expect(find.text('Unable to load wallet activity'), findsNothing);
      expect(fixture.statementQueries, List.filled(3, {'limit': '5'}));
    },
  );
}
