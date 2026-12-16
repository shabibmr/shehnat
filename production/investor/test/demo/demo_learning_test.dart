import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/demo/demo_engine.dart';
import 'package:shehnat_investor/demo/demo_learning.dart';

void main() {
  test('hypothetical examples are exact, bounded and signed', () {
    expect(HypotheticalNetResult.calculate('1000', '5')!.change, BigInt.from(5000));
    expect(HypotheticalNetResult.calculate('1000', '-10')!.total, BigInt.from(90000));
    expect(HypotheticalNetResult.calculate('1000', '0')!.change, BigInt.zero);
    expect(HypotheticalNetResult.calculate('1000', '-100')!.total, BigInt.zero);
    expect(HypotheticalNetResult.calculate('0.01', '-50')!.change, -BigInt.one);
    for (final input in ['NaN', '1e3', '-1', '0', '1000000.01', '1.001']) {
      expect(HypotheticalNetResult.calculate(input, '5'), isNull);
    }
    expect(HypotheticalNetResult.calculate('1000', '-100.01'), isNull);
  });

  test('practice progress derives from the first actual mock contribution and settlement', () {
    final now = DateTime.utc(2027, 1, 10);
    final engine = DemoEngine.fresh(now, seed: 1);
    final original = engine.encode();
    expect(DemoJourneySnapshot.read(engine).contributed, isFalse);
    expect(engine.encode(), original);
    final deal = engine.deals.first;
    final id = deal['id'] as String;
    engine.contribute(id, deal['minimum'] as int, 'practice-first');
    final first = DemoJourneySnapshot.read(engine);
    expect(first.contributed, isTrue);
    expect(first.posted, isFalse);
    expect(first.stages, isEmpty);
    engine.advance(now.add(const Duration(minutes: 5)));
    final completed = DemoJourneySnapshot.read(engine);
    expect(completed.funded, isTrue);
    expect(completed.stages, [1, 2, 3, 4, 5]);
    expect(completed.posted, isTrue);
    final restored = DemoEngine.restore(engine.encode())!;
    expect(DemoJourneySnapshot.read(restored).posted, isTrue);
    expect(DemoJourneySnapshot.read(DemoEngine.fresh(now, seed: 2)).contributed, isFalse);
  });

  testWidgets('calculator works without an app session or command provider', (tester) async {
    final engine = DemoEngine.fresh(DateTime.utc(2027, 1, 10));
    final before = engine.encode();
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(
      child: DemoLearningPanel(snapshot: DemoJourneySnapshot.read(engine)),
    ))));
    final rate = find.byKey(const Key('hypothetical-rate'));
    await tester.ensureVisible(rate);
    await tester.enterText(rate, '-10');
    await tester.pumpAndSettle();
    expect(find.text(r'-$100.00'), findsOneWidget);
    expect(find.text(r'$900.00'), findsOneWidget);
    expect(engine.encode(), before);
  });
}
