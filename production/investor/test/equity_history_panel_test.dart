import 'participation_fixtures.dart' show shown;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

import 'information_assertions.dart';

import 'package:shehnat_investor/features/equity/data/equity_statement.dart';
import 'package:shehnat_investor/features/equity/presentation/equity_history_panel.dart';

void main() {
  testWidgets('loaded history exposes scope and immutable references', (
    tester,
  ) async {
    final statement = EquityStatement.fromJson({
      'currency': 'USD',
      'nextCursor': null,
      'financialExecutionEnabled': false,
      'capitalStatementAvailable': false,
      'items': [
        {
          'id': '00000000-0000-0000-0000-000000000001',
          'ledger_transaction_id': '00000000-0000-0000-0000-000000000099',
          'amount_cents': '12345',
          'posted_at': '2026-12-10T00:00:00Z',
        },
      ],
    });
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: EquityHistoryPanel(statement: statement),
          ),
        ),
      ),
    );
    expect(find.text('From: Any date'), findsOneWidget);
    expect(find.text('Through: Any date'), findsOneWidget);
    expect(
      find.text(
        'Filter loaded distributions by UTC posting date. Results are not a complete period statement.',
      ),
      findsNothing,
    );
    expect(find.text(r'$123.45'), findsOneWidget);
    expect(
      find.text('Distribution: 00000000-0000-0000-0000-000000000001'),
      findsNothing,
    );
    await tester.tap(find.text('Clear dates'));
    await tester.pump();
    expect(find.text('From: Any date'), findsOneWidget);
    expect(
      find.text(
        'Ledger: 00000000-0000-0000-0000-000000000099',
        findRichText: true,
      ),
      findsNothing,
    );
    final tile = tester.widget<ShehnatTransactionTile>(
      find.byType(ShehnatTransactionTile),
    );
    expect(tile.amount, r'$123.45');
    expect(tile.timestamp, 'Posted · ${shown(tester, '2026-12-10T00:00:00Z')}');
    await tester.enterText(find.byType(TextField), '000000000001');
    await tester.pump();
    final summary = tester.widget<ShehnatSummaryCard>(
      find.byType(ShehnatSummaryCard),
    );
    expect(summary.primary.label, 'Matching loaded amount');
    expect(summary.primary.value, r'$123.45');
    expectMetric(tester, 'Matching loaded records', '1', count: 1);
    expect(tester.takeException(), isNull);
  });
}
