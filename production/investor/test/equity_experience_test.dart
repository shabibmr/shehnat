import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/features/equity/data/equity_statement.dart';
import 'package:shehnat_investor/features/equity/presentation/equity_history_panel.dart';
import 'package:shehnat_investor/widgets/investor_financial.dart';
import 'participation_fixtures.dart';
import 'participation_test.dart' show start, reveal;

void main() {
  testWidgets('owner-recorded capital retains negative entry and non-ledger scope',
      (tester) async {
    final fixture = InvestorFixture()..equityEligible = true;
    final router = await start(tester, fixture);
    router.go('/profile/equity/capital');
    await tester.pumpAndSettle();
    expect(find.text(r'Recorded capital balance: $7500.00'), findsOneWidget);
    await reveal(tester, find.text(r'-$2500.00'));
    expect(find.text('Withdrawal'), findsOneWidget);
    expect(find.text('Effective: 2026-12-02'), findsOneWidget);
    expect(find.text('Recorded: 2026-12-02T00:00:00Z'), findsOneWidget);
    expect(find.textContaining('not a ledger balance, valuation'), findsOneWidget);
    expect(fixture.writes, 0);
    expect(fixture.postedKeys, isEmpty);
  });

  testWidgets('distribution rows retain exact cents and immutable references',
      (tester) async {
    final statement = EquityStatement.fromJson({
      'currency': 'USD', 'nextCursor': null,
      'financialExecutionEnabled': false, 'capitalStatementAvailable': false,
      'items': [{
        'id': '00000000-0000-4000-8000-000000000001',
        'ledger_transaction_id': '00000000-0000-4000-8000-000000000099',
        'amount_cents': '9007199254740993', 'posted_at': '2026-12-10T00:00:00Z',
      }],
    });
    await tester.pumpWidget(MaterialApp(home: Scaffold(
      body: SingleChildScrollView(child: EquityHistoryPanel(statement: statement)),
    )));
    expect(find.text(r'$90071992547409.93'), findsOneWidget);
    expect(find.byType(InvestorMoneyText), findsOneWidget);
    expect(find.text('Distribution: 00000000-0000-4000-8000-000000000001'), findsOneWidget);
    expect(find.text('Ledger: 00000000-0000-4000-8000-000000000099', findRichText: true), findsOneWidget);
    expect(find.textContaining('not a complete period statement'), findsOneWidget);
  });
}
