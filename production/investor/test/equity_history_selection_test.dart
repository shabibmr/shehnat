import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_investor/features/equity/data/equity_history_selection.dart';
import 'package:shehnat_investor/features/equity/data/equity_statement.dart';

String id(int n) => '00000000-0000-0000-0000-${n.toString().padLeft(12, '0')}';
void main() {
  final statement = EquityStatement.fromJson({
    'currency': 'USD', 'nextCursor': null,
    'financialExecutionEnabled': false, 'capitalStatementAvailable': false,
    'items': [
      for (final n in [3, 2, 1]) {
        'id': id(n), 'ledger_transaction_id': id(99),
        'amount_cents': '9007199254740993',
        'posted_at': n == 1 ? '2026-12-11T00:00:00Z' : '2026-12-10T23:59:59Z',
      },
    ],
  });
  test('inclusive UTC date range and exact loaded subtotal', () {
    final result = EquityHistorySelection(statement, from: DateTime(2026, 12, 10), through: DateTime(2026, 12, 10));
    expect(result.rows.map((r) => r.id), [id(3), id(2)]);
    expect(result.totalCents, '18014398509481986');
  });
  test('empty and unbounded selections are distinct', () {
    expect(EquityHistorySelection(statement, from: DateTime(2027)).totalCents, '0');
    expect(EquityHistorySelection(statement).totalCents, '27021597764222979');
  });
  test('reference search and date sorting only affect loaded rows', () {
    final sorted = EquityHistorySelection(statement, newestFirst: true);
    expect(sorted.rows.map((r) => r.id), [id(1), id(3), id(2)]);
    final match = EquityHistorySelection(statement, reference: id(2));
    expect(match.rows.map((r) => r.id), [id(2)]);
    expect(match.totalCents, '9007199254740993');
    expect(EquityHistorySelection(statement, reference: 'missing').rows, isEmpty);
    expect(EquityHistorySelection(statement, reference: id(99)).rows.length, 3);
  });
  test('reversed range rejected', () {
    expect(() => EquityHistorySelection(statement, from: DateTime(2027), through: DateTime(2026)), throwsArgumentError);
  });
}
