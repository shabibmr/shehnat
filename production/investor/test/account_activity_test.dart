import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/features/activity/data/account_activity.dart';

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
  testWidgets('Home shows recent recorded activity and masks personal amounts', (tester) async {
    final fixture = InvestorFixture()..accountEvents = [event, notice];
    final router = await start(tester, fixture);
    final wallet = find.byKey(const ValueKey(
      'home-activity-wallet-00000000-0000-4000-8000-000000000001',
    ));
    final inbox = find.byKey(const ValueKey(
      'home-activity-inbox-00000000-0000-4000-8000-000000000001',
    ));
    await reveal(tester, wallet);
    expect(wallet, findsOneWidget);
    expect(inbox, findsOneWidget);
    expect(find.descendant(of: wallet, matching: find.text(r'-$90,071,992,547,409.93')), findsOneWidget);
    final toggle = find.byKey(const Key('home-wallet-privacy'));
    // The previous assertion scrolled down to the recent activity, so return
    // to the wallet hero rather than dragging only in the forward direction.
    await tester.ensureVisible(toggle);
    await tester.pumpAndSettle();
    expect(toggle.hitTestable(), findsOneWidget);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(find.descendant(of: wallet, matching: find.text(r'-$90,071,992,547,409.93')), findsNothing);
    await reveal(tester, inbox);
    await tester.tap(inbox);
    await tester.pumpAndSettle();
    expect(router.routeInformationProvider.value.uri.path, '/profile/notifications');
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
    router.go('/profile');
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
