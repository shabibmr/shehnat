import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/features/top_up/data/top_up_history.dart';
import 'package:shehnat_investor/features/withdrawal/data/withdrawal_data.dart';
import 'package:shehnat_investor/features/wallet_statement/presentation/recorded_transaction_tracker.dart';
import 'package:shehnat_investor/widgets/investor_dimensions.dart';
import 'package:shehnat_investor/widgets/investor_financial.dart';
import 'participation_fixtures.dart';
import 'participation_test.dart' show start;

TopUpRequest deposit(String status, {String? journal}) => TopUpRequest.fromJson({
  'id': 'request-1', 'amount_cents': '9007199254740993',
  'currency_code': 'USD', 'status': status,
  'created_at': '2026-12-10T00:00:00Z',
  if (journal != null) 'credit_journal_id': journal,
});

WithdrawalRecord payout(String status, String hold) => WithdrawalRecord.fromJson({
  'id': 'withdrawal-1', 'amount_cents': '5001',
  'status': status, 'hold_status': hold, 'created_at': '2026-12-10T00:00:00Z',
});

Widget host(Widget child) => MaterialApp(home: Scaffold(
  body: SingleChildScrollView(child: child),
));

void main() {
  testWidgets('credited status without journal retains caveat and exact cents', (tester) async {
    final item = deposit('credited');
    await tester.pumpWidget(host(RecordedTransactionTracker.deposit(item: item)));
    expect(find.text('Recorded request status: credited'), findsOneWidget);
    expect(find.text(item.statusExplanation), findsOneWidget);
    expect(find.text(r'$90071992547409.93'), findsOneWidget);
    expect(tester.widget<InvestorDimensionArt>(find.byType(InvestorDimensionArt)).art,
      InvestorDimension.statement);
    expect(find.byType(InvestorMoneyText), findsOneWidget);
  });

  testWidgets('held approval and paid without receipt remain distinct', (tester) async {
    final held = payout('approved', 'held');
    await tester.pumpWidget(host(RecordedTransactionTracker.withdrawal(item: held)));
    expect(find.text('Status: approved · hold: held'), findsOneWidget);
    expect(find.text(held.statusExplanation), findsOneWidget);
    expect(tester.widget<InvestorDimensionArt>(find.byType(InvestorDimensionArt)).art,
      InvestorDimension.pending);
    final paid = payout('paid', 'consumed');
    await tester.pumpWidget(host(RecordedTransactionTracker.withdrawal(item: paid)));
    expect(find.text('Status: paid · hold: consumed'), findsOneWidget);
    expect(find.text(paid.statusExplanation), findsOneWidget);
    expect(tester.widget<InvestorDimensionArt>(find.byType(InvestorDimensionArt)).art,
      InvestorDimension.statement);
  });

  testWidgets('disabled deposit entry still exposes recorded history without commands', (tester) async {
    final fixture = InvestorFixture()..topUps = [{
      'id': 'request-1', 'amount_cents': '5001', 'currency_code': 'USD',
      'status': 'review', 'created_at': '2026-12-10T00:00:00Z',
      'expires_at': null,
    }];
    final router = await start(tester, fixture);
    router.go('/wallet/add');
    await tester.pumpAndSettle();
    expect(find.byType(RecordedTransactionTracker), findsOneWidget);
    expect(find.text('Recorded request status: review'), findsOneWidget);
    expect(find.text('Payments not available'), findsOneWidget);
    expect(find.text('Get transfer reference'), findsNothing);
    expect(fixture.fundingPosts, 0);
    expect(fixture.postedKeys, isEmpty);
  });
  testWidgets('wallet privacy hides balance and holds without changing reads or writes', (tester) async {
    final fixture = InvestorFixture();
    final router = await start(tester, fixture);
    router.go('/wallet');
    await tester.pumpAndSettle();
    final toggle = find.byKey(const Key('wallet-balance-privacy'));
    expect(toggle, findsOneWidget);
    expect(find.text(r'$1000.00'), findsOneWidget);
    expect(find.text('Withdrawal hold'), findsOneWidget);
    expect(find.text('Compliance hold'), findsOneWidget);
    final reads = fixture.walletReads;
    await tester.ensureVisible(toggle);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(find.text(r'$1000.00'), findsNothing);
    expect(find.text('Withdrawal hold'), findsNothing);
    expect(find.text('Compliance hold'), findsNothing);
    expect(find.text('Show wallet balance and holds'), findsOneWidget);
    expect(find.text('Wallet transaction history'), findsOneWidget);
    expect(fixture.walletReads, reads);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(find.text(r'$1000.00'), findsOneWidget);
    expect(fixture.walletReads, reads);
    expect(fixture.writes, 0);
    expect(fixture.postedKeys, isEmpty);
  });

}
