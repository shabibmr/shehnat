import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_investor/demo/settlement.dart';

/// `settlement_vectors.json` was produced by running
/// `production/financial-rules/calculator-v1.1.mjs` on random inputs.
void main() {
  test('matches the reference calculator on 200 recorded cases', () {
    final cases = jsonDecode(
      File('test/demo/settlement_vectors.json').readAsStringSync(),
    ) as List;
    expect(cases, hasLength(200));
    for (final c in cases.cast<Map<String, dynamic>>()) {
      final out = settle(
        contributions: [
          for (final row in c['contributions'] as List)
            Capital(row[0] as String, BigInt.parse(row[1] as String)),
        ],
        receipts: BigInt.parse(c['receipts'] as String),
        paidCost: BigInt.parse(c['cost'] as String),
        poolPctMillionths: BigInt.parse(c['pct'] as String),
      );
      expect('${out.fee}', c['fee']);
      expect('${out.manager}', c['manager']);
      expect('${out.pool}', c['pool']);
      expect([
        for (final a in out.allocations) [a.id, '${a.result}'],
      ], c['results']);
    }
  });
}
