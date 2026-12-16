import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/widgets/investor_layout.dart';

void main() {
  for (final width in [320.0, 390.0, 768.0, 1440.0]) {
    for (final mint in [false, true]) {
      for (final rtl in [false, true]) {
        testWidgets('semantic information fits $width mint=$mint rtl=$rtl', (tester) async {
          tester.view.physicalSize = Size(width, 1000);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          await tester.pumpWidget(MaterialApp(theme: shehnatTheme(mint: mint),
            home: Directionality(textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
              child: Scaffold(body: InvestorContent(layout: InvestorPageLayout.report,
                child: const Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  ShehnatSectionHeader(title: 'Account'),
                  ShehnatSummaryCard(title: 'Wallet', primary: ShehnatDisplayValue(
                    'Available', 'USD 90071992547412.93', numeric: true),
                    metrics: [ShehnatDisplayValue('Held', 'USD 0.00', numeric: true)],
                    metadata: ['Loaded records only']),
                  ShehnatDetailSection(title: 'Identity', items: [
                    ShehnatDisplayValue('Residence', 'الإمارات العربية المتحدة')]),
                  ShehnatFinancialBreakdown(title: 'Statement', rows: [
                    ShehnatDisplayValue('Debits', '−USD 1.01', numeric: true),
                    ShehnatDisplayValue('Closing', 'USD 0.00', numeric: true, total: true)]),
                  ShehnatTransactionTile(title: 'Posted', amount: '+USD 1.01', timestamp: 'UTC'),
                  ShehnatReceiptCard(title: 'Request', amount: ShehnatDisplayValue('Amount', 'USD 1.01', numeric: true),
                    referenceLabel: 'Reference', reference: 'synthetic-123', status: Text('Pending')),
                ]))))));
          expect(find.text('USD 90071992547412.93'), findsOneWidget);
          expect(find.text('−USD 1.01'), findsOneWidget);
          expect(find.text('+USD 1.01'), findsOneWidget);
          expect(find.text('Loaded records only'), findsOneWidget);
          expect(find.text('Pending'), findsOneWidget);
          expect(find.text('synthetic-123'), findsOneWidget);
          expect(tester.takeException(), isNull);
        });
      }
    }
  }

  testWidgets('metric group stacks at enlarged text without changing values', (tester) async {
    await tester.pumpWidget(MaterialApp(theme: shehnatTheme(), home: Scaffold(
      body: MediaQuery(data: const MediaQueryData(textScaler: TextScaler.linear(2)),
        child: const ShehnatMetricGroup(items: [
          ShehnatDisplayValue('Expected', 'USD 12.34', numeric: true),
          ShehnatDisplayValue('Realized', 'USD 0.00', numeric: true),
        ])))));
    expect(tester.getTopLeft(find.text('Expected')).dy,
      lessThan(tester.getTopLeft(find.text('Realized')).dy));
    expect(tester.takeException(), isNull);
  });
}
