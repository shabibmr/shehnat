import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_investor/features/equity/data/equity_capital.dart';

String id(int n) => '00000000-0000-0000-0000-${n.toString().padLeft(12, '0')}';
Map<String, dynamic> row(int n, {String kind = 'contribution', String amount = '9007199254740993'}) => {
      'id': id(n),
      'entry_kind': kind,
      'amount_cents': amount,
      'effective_date': '2026-12-01',
      'recorded_at': '2026-12-01T00:00:00Z',
    };
Map<String, dynamic> page(List<Map<String, dynamic>> rows, {String? cursor, String balance = '100', String source = 'admin_recorded', bool posted = false}) => {
      'items': rows,
      'nextCursor': cursor,
      'balanceCents': balance,
      'currency': 'USD',
      'source': source,
      'ledgerPosted': posted,
    };

void main() {
  test('keeps exact cents and signed withdrawals', () {
    final capital = EquityCapital.fromJson(page([row(2, kind: 'withdrawal', amount: '-5'), row(1)]));
    expect(capital.items.last.amountCents, '9007199254740993');
    expect(capital.items.first.amountCents, '-5');
  });

  test('rejects anything not clearly an admin-recorded, non-ledger record', () {
    expect(() => EquityCapital.fromJson(page([], source: 'ledger')), throwsFormatException);
    expect(() => EquityCapital.fromJson(page([], posted: true)), throwsFormatException);
    expect(() => EquityCapital.fromJson(page([], balance: '-1')), throwsFormatException);
    expect(() => EquityCapital.fromJson(page([row(1, amount: '0')])), throwsFormatException);
    expect(() => EquityCapital.fromJson(page([row(1, amount: '-5')])), throwsFormatException);
    expect(() => EquityCapital.fromJson(page([row(1, kind: 'withdrawal', amount: '5')])), throwsFormatException);
    expect(() => EquityCapital.fromJson(page([row(1, kind: 'dividend')])), throwsFormatException);
    expect(() => EquityCapital.fromJson(page([row(1), row(2)])), throwsFormatException);
    expect(() => EquityCapital.fromJson(page([row(1)], cursor: id(1))), throwsFormatException);
  });

  test('appending requires a descending cursor and an unchanged balance', () {
    final rows = [for (var i = 60; i > 10; i--) row(i)];
    final first = EquityCapital.fromJson(page(rows, cursor: id(11)));
    final next = EquityCapital.fromJson(page([row(10)]));
    expect(first.append(next).items, hasLength(51));
    expect(() => first.append(EquityCapital.fromJson(page([row(10)], balance: '101'))), throwsFormatException);
    expect(() => first.append(EquityCapital.fromJson(page([row(40)]))), throwsFormatException);
  });
}
