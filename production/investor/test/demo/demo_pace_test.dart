import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_investor/demo/demo_engine.dart';
import 'package:shehnat_investor/demo/demo_rules.dart';

void main() {
  final start = DateTime.utc(2026, 12, 16);

  test('every demo deal keeps the minimum, profit share and deposit limits', () {
    final engine = DemoEngine.fresh(start, seed: 7);
    engine.advance(start.add(demoDealInterval * 8));
    for (final d in engine.deals) {
      expect(d['minimum'], 10000);
      expect(d['poolPct'], inInclusiveRange(25, 40));
      expect(d['managerPct'], greaterThanOrEqualTo(20));
    }
  });

  test('others invest slowly until you invest, then at full speed', () {
    final engine = DemoEngine.fresh(start, seed: 7);
    for (final d in engine.deals) {
      expect(
        (d['nextAt'] as int) - engine.now,
        greaterThanOrEqualTo(demoOpenStepMinMs),
      );
    }
    final deal = engine.deals.first;
    engine.contribute(deal['id'] as String, deal['minimum'] as int, 'key');
    expect(
      (deal['nextAt'] as int) - engine.now,
      lessThanOrEqualTo(demoStepMaxMs),
    );
    final before = deal['others'] as int;
    engine.advance(start.add(const Duration(milliseconds: demoStepMaxMs)));
    expect(deal['others'] as int, greaterThan(before));
    expect(
      (deal['nextAt'] as int) - engine.now,
      lessThanOrEqualTo(demoStepMaxMs),
    );
  });
}
