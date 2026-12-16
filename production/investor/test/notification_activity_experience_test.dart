import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/features/activity/domain/account_event.dart';
import 'package:shehnat_investor/features/activity/presentation/recorded_account_activity_row.dart';
import 'package:shehnat_investor/features/notifications/data/inbox.dart';
import 'package:shehnat_investor/features/notifications/presentation/inbox_delivery_card.dart';
import 'package:shehnat_investor/widgets/investor_financial.dart';
import 'participation_fixtures.dart';
import 'participation_test.dart' show start;

const id = '00000000-0000-4000-8000-000000000001';
InboxItem notice(String code, {String? readAt}) => InboxItem.fromJson({
  'id': id, 'notice': code, 'created_at': '2026-12-10T00:00:00Z',
  'delivered_at': '2026-12-10T00:01:00Z', 'read_at': readAt,
});
Widget host(Widget child) => MaterialApp(home: Scaffold(
  body: SingleChildScrollView(child: child),
));

void main() {
  testWidgets('mark read emits exact id but awaits authoritative state',
      (tester) async {
    String? requested;
    final item = notice('withdrawal.paid');
    await tester.pumpWidget(host(InboxDeliveryCard(
      item: item, onMarkRead: (value) => requested = value,
    )));
    expect(find.text('Withdrawal recorded as paid'), findsOneWidget);
    expect(find.text('Unread'), findsOneWidget);
    await tester.tap(find.text('Mark as read'));
    await tester.pump();
    expect(requested, id);
    expect(find.text('Unread'), findsOneWidget);
    expect(find.text('Read'), findsNothing);
    await tester.pumpWidget(host(InboxDeliveryCard(
      item: notice('withdrawal.paid', readAt: '2026-12-10T01:00:00Z'),
    )));
    expect(find.text('Read'), findsOneWidget);
    expect(find.text('Mark as read'), findsNothing);
  });

  testWidgets('busy acknowledgement cannot dispatch', (tester) async {
    await tester.pumpWidget(host(InboxDeliveryCard(
      item: notice('kyc.returned'),
    )));
    expect(find.text('Identity check returned'), findsOneWidget);
    expect(tester.widget<TextButton>(find.widgetWithText(TextButton,
      'Mark as read')).onPressed, isNull);
  });

  testWidgets('typed activity distinguishes signed postings and requests from inbox',
      (tester) async {
    final instant = DateTime.utc(2026, 12, 10);
    await tester.pumpWidget(host(Column(children: [
      RecordedAccountActivityRow(event: AccountEvent(
        id, AccountEventKind.wallet, instant, '-9007199254740993')),
      RecordedAccountActivityRow(event: AccountEvent(
        id, AccountEventKind.withdrawalRequest, instant, '5001')),
      RecordedAccountActivityRow(event: AccountEvent(
        id, AccountEventKind.inbox, instant, null)),
    ])));
    expect(find.text('Wallet entry posted'), findsOneWidget);
    expect(find.text('Withdrawal requested'), findsOneWidget);
    expect(find.text('Inbox notification delivered'), findsOneWidget);
    expect(find.text(r'-$90071992547409.93'), findsOneWidget);
    expect(find.text(r'$50.01'), findsOneWidget);
    expect(find.byType(InvestorMoneyText), findsNWidgets(2));
  });
  testWidgets('Home activity filters retain recorded source and exact amount',
      (tester) async {
    final fixture = InvestorFixture()..accountEvents = [
      {'id': id, 'kind': 'wallet', 'amount_cents': '-5001',
        'occurred_at': '2026-12-10T06:00:00Z'},
      {'id': id, 'kind': 'inbox', 'amount_cents': null,
        'occurred_at': '2026-12-10T06:00:00Z'},
    ];
    await start(tester, fixture);
    expect(find.byType(RecordedAccountActivityRow), findsNWidgets(2));
    final filter = find.byKey(const ValueKey('activity-source-inbox'));
    await tester.ensureVisible(filter);
    await tester.tap(filter);
    await tester.pumpAndSettle();
    expect(find.byType(RecordedAccountActivityRow), findsOneWidget);
    expect(find.text('Inbox notification delivered'), findsOneWidget);
    expect(find.text('Wallet entry posted'), findsNothing);
    expect(find.text('1 of 2 recent events shown'), findsOneWidget);
    expect(fixture.writes, 0);
    expect(fixture.postedKeys, isEmpty);
  });

}
