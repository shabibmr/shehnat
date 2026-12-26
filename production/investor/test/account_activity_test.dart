import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_investor/features/activity/data/account_activity.dart';
import 'package:shehnat_investor/features/activity/presentation/account_activity_panel.dart';

import 'participation_fixtures.dart';
import 'participation_test.dart' show start, reveal;

const event = {
  'id': '00000000-0000-4000-8000-000000000001',
  'kind': 'wallet',
  'amount_cents': '-9007199254740993',
  'occurred_at': '2026-12-13T10:00:00+04:00',
};
final notice = {...event, 'kind': 'inbox', 'amount_cents': null};

void main() {
  test('preserves exact signed cents and normalizes timezone across distinct sources', () {
    final items = readAccountActivity({
      'items': [event, notice],
    });
    expect(items.first.amountCents, '-9007199254740993');
    expect(items.last.amountCents, isNull);
    expect(items.first.occurredAt, DateTime.utc(2026, 12, 13, 6));
  });
  test('rejects unknown, duplicated, misordered and inconsistent events', () {
    for (final row in [
      event,
      {...event, 'kind': 'other'},
      {...event, 'kind': 'top_up_request'},
      {...event, 'kind': 'inbox'},
      {...notice, 'occurred_at': '2026-12-13T10:00:00Z'},
      {...notice, 'occurred_at': '2026-12-13T06:00:00'},
    ]) {
      expect(
        () => readAccountActivity({
          'items': [event, row],
        }),
        throwsFormatException,
      );
    }
  });
  testWidgets('activity opens from Account and is not on Home', (tester) async {
    final fixture = InvestorFixture()..accountEvents = [event, notice];
    final router = await start(tester, fixture);
    expect(find.byType(AccountActivityPanel), findsNothing);
    router.go('/profile');
    await tester.pumpAndSettle();
    expect(find.byType(AccountActivityPanel), findsNothing);
    await reveal(tester, find.text('Activity'));
    await tester.tap(find.text('Activity'));
    await tester.pumpAndSettle();
    expect(find.byType(AccountActivityPanel), findsOneWidget);
  });

  testWidgets('dashboard distinguishes requests, inbox and posted funds', (
    tester,
  ) async {
    final router = await start(
      tester,
      InvestorFixture()
        ..accountEvents = [
          event,
          notice,
          {...event, 'kind': 'withdrawal_request', 'amount_cents': '123'},
          {...event, 'kind': 'top_up_request', 'amount_cents': '345'},
        ],
    );
    router.go('/profile/activity');
    await tester.pumpAndSettle();
    for (final label in [
      'Wallet entry posted',
      'Inbox notification delivered',
      'Withdrawal requested',
      'Top-up requested',
    ]) {
      await reveal(tester, find.text(label));
    }
  });
}
