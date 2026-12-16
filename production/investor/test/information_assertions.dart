import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

/// Verify the exact value belongs to the named metric, including signed cents.
void expectMetric(WidgetTester tester, String label, String value, {int? count}) {
  final groups = tester.widgetList<ShehnatMetricGroup>(find.byType(ShehnatMetricGroup));
  final matching = groups.expand((group) => group.items)
      .where((item) => item.label == label && item.value == value);
  expect(matching.length, count == null ? greaterThan(0) : count,
      reason: '$label must retain exact value $value');
}
