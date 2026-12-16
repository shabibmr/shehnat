import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'participation_fixtures.dart';
import 'participation_test.dart' show start, click;

Map<String, dynamic> request(String id, String cents, String status) => {
  'id': id,
  'amount_cents': cents,
  'currency_code': 'USD',
  'status': status,
  'created_at': '2026-12-10T00:00:00Z',
  'expires_at': null,
};

void main() {
  testWidgets(
    'funding screen links to bank management without initiating payment',
    (tester) async {
      final f = InvestorFixture();
      final router = await start(tester, f);
      router.go('/wallet/add');
      await tester.pumpAndSettle();
      expect(find.text('Payments not available'), findsOneWidget);
      expect(find.textContaining('account in your own name'), findsOneWidget);
      await click(tester, 'Manage bank accounts');
      expect(
        router.routeInformationProvider.value.uri.path,
        '/profile/bank-accounts',
      );
      expect(find.text('No bank accounts added yet.'), findsOneWidget);
      expect(f.ownBankReads, greaterThan(0));
      expect(f.addedBanks, isEmpty);
      expect(f.bankUploads, isEmpty);
      expect(f.postedKeys, isEmpty);
      expect(f.writes, 0);
    },
  );

  testWidgets(
    'owned payment pages and status refresh remain read-only even with unexpected enabled flag',
    (tester) async {
      const newest = '00000000-0000-4000-8000-000000000003';
      const older = '00000000-0000-4000-8000-000000000002';
      final f = InvestorFixture()
        ..topUpInitiationEnabled = true
        ..topUpHasMore = true
        ..topUpCursor = newest
        ..topUps = [request(newest, '12345', 'pending')]
        ..olderTopUps = [request(older, '1000', 'expired')];
      final router = await start(tester, f);
      router.go('/wallet');
      await tester.pumpAndSettle();
      router.go('/wallet/add');
      await tester.pumpAndSettle();
      expect(find.text('Payments not available'), findsOneWidget);
      expect(find.text('Recorded request status: pending'), findsOneWidget);
      await click(tester, 'Load older payment requests');
      expect(f.topUpQueries.last['before'], newest);
      expect(find.text('Recorded request status: expired'), findsOneWidget);
      expect(
        find.textContaining('Do not infer that external funds were returned'),
        findsOneWidget,
      );
      final reads = f.walletReads;
      f.topUps = [request(newest, '12345', 'credited')];
      await click(tester, 'Refresh history');
      expect(find.text('Recorded request status: credited'), findsOneWidget);
      expect(
        find.textContaining('Check the posted wallet ledger independently'),
        findsOneWidget,
      );
      expect(f.walletReads, greaterThan(reads));
      expect(find.text('Recorded request status: expired'), findsNothing);
      expect(find.text('Pay now'), findsNothing);
      expect(f.writes, 0);
      expect(f.postedKeys, isEmpty);
    },
  );
  testWidgets('pending investor cannot deep link to payment history', (
    tester,
  ) async {
    final f = InvestorFixture(verified: false);
    final router = await start(tester, f);
    router.go('/wallet/add');
    await tester.pumpAndSettle();
    expect(find.text('Payment request history'), findsNothing);
    expect(f.topUpQueries, isEmpty);
  });

  testWidgets(
    'add funds shows unavailable notice and empty history without payment controls',
    (tester) async {
      final f = InvestorFixture();
      final router = await start(tester, f);
      router.go('/wallet/add');
      await tester.pumpAndSettle();
      expect(find.text('Payments not available'), findsOneWidget);
      expect(find.text('No payment requests'), findsOneWidget);
      expect(
        find.textContaining(
          'Manual bank top-ups are recorded and independently verified',
        ),
        findsOneWidget,
      );
      expect(
        find.textContaining('Do not send money using this screen'),
        findsOneWidget,
      );
      expect(
        find.textContaining(
          'Do not send another transfer to resolve missing history',
        ),
        findsOneWidget,
      );
      expect(find.text('Pay now'), findsNothing);
      expect(f.postedKeys, isEmpty);
    },
  );

  testWidgets(
    'linked credit and reversal receipts remain read-only after refresh',
    (tester) async {
      const id = '00000000-0000-4000-8000-000000000003';
      const credit = '00000000-0000-4000-8000-000000000001';
      const reversal = '00000000-0000-4000-8000-000000000002';
      final f = InvestorFixture()
        ..topUps = [
          {...request(id, '12345', 'credited'), 'credit_journal_id': credit},
        ];
      final router = await start(tester, f);
      router.go('/wallet/add');
      await tester.pumpAndSettle();
      expect(find.text('Posted credit journal: $credit'), findsOneWidget);
      expect(
        find.textContaining('A posted credit journal is linked'),
        findsOneWidget,
      );
      f.topUps = [
        {
          ...request(id, '12345', 'reversed'),
          'credit_journal_id': credit,
          'reversal_journal_id': reversal,
        },
      ];
      await click(tester, 'Refresh history');
      expect(find.text('Posted credit journal: $credit'), findsOneWidget);
      expect(find.text('Posted reversal journal: $reversal'), findsOneWidget);
      expect(
        find.textContaining('A posted reversal journal is linked'),
        findsOneWidget,
      );
      expect(f.writes, 0);
      expect(f.postedKeys, isEmpty);
    },
  );

  testWidgets(
    'add funds lists recorded requests, truncation notice, failure and refresh',
    (tester) async {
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
      expect(
        find.text('Unable to load payment history. No payment was initiated.'),
        findsOneWidget,
      );
      f.topUpFailure = false;
      await click(tester, 'Refresh history');
      expect(find.text('Recorded request status: review'), findsOneWidget);
      expect(f.postedKeys, isEmpty);
    },
  );

  testWidgets('published instructions request a reference and do not pay', (
    tester,
  ) async {
    final f = InvestorFixture()
      ..topUpInitiationEnabled = true
      ..topUpInstructions = {
        'beneficiaryName': 'Shehnat Synthetic',
        'bankName': 'Example Bank',
        'accountNumber': '000123456789',
        'swiftCode': 'TESTAEAD',
      };
    final router = await start(tester, f);
    router.go('/wallet/add');
    await tester.pumpAndSettle();
    expect(find.text('Payments not available'), findsNothing);
    expect(find.text('Pay now'), findsNothing);
    expect(find.text('Beneficiary: Shehnat Synthetic'), findsOneWidget);
    expect(find.text('Account: 000123456789'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '25.00');
    await click(tester, 'Get transfer reference');
    expect(find.textContaining('SN0123456789ABCDEF'), findsWidgets);
    expect(find.textContaining('does not credit the wallet'), findsWidgets);
    expect(f.fundingPosts, 1);
    expect(f.writes, 0);
    expect(f.postedKeys, isEmpty);
  });

  testWidgets(
    'an open transfer reference is shown instead of a second request',
    (tester) async {
      const id = '00000000-0000-4000-8000-000000000003';
      final f = InvestorFixture()
        ..topUpInitiationEnabled = true
        ..topUpInstructions = {
          'beneficiaryName': 'Shehnat Synthetic',
          'bankName': 'Example Bank',
          'accountNumber': '000123456789',
        }
        ..topUps = [
          {
            ...request(id, '2500', 'pending'),
            'payment_reference': 'SN0123456789ABCDEF',
          },
        ];
      final router = await start(tester, f);
      router.go('/wallet/add');
      await tester.pumpAndSettle();
      expect(find.text('Get transfer reference'), findsNothing);
      expect(find.text('Pay now'), findsNothing);
      expect(find.textContaining('SN0123456789ABCDEF'), findsWidgets);
      expect(find.text('Upload transfer proof'), findsOneWidget);
      expect(f.fundingPosts, 0);
      expect(f.writes, 0);
    },
  );
}
