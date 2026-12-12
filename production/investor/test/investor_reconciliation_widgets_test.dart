import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/money.dart';
import 'package:shehnat_investor/widgets/investor_financial.dart';
import 'package:shehnat_investor/widgets/investor_feedback.dart';
import 'package:shehnat_investor/widgets/investor_layout.dart';

void main() {
  test('separate currency formatting retains exact signed cents', () {
    expect(usdAmountFromCents('9007199254740993'), '90071992547409.93');
    expect(usdAmountFromCents('-250'), '-2.50');
  });

  testWidgets('ledger metadata distinguishes missing and supplied timestamps', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: shehnatTheme(),
      home: const Scaffold(body: InvestorContent(child: Column(children: [
        InvestorLedgerKpi(label: 'Available wallet balance', cents: '1050',
          currency: 'USD', source: 'Internal ledger'),
        InvestorLedgerRow(label: 'Posted record', cents: '-250', currency: 'USD',
          source: 'Ledger record', asOf: '2026-12-10T00:00:00Z'),
        InvestorNotice(message: 'Verification pending'),
      ]))),
    ));
    expect(find.text('10.50'), findsOneWidget);
    expect(find.textContaining('Server timestamp not supplied'), findsOneWidget);
    expect(find.textContaining('2026-12-10T00:00:00Z'), findsOneWidget);
    expect(find.text('USD -2.50'), findsOneWidget);
    expect(find.text('Verification pending'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
