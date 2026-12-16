import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/l10n/instant_format.dart';

Future<String> render(
  WidgetTester tester,
  DateTime instant, {
  bool use24 = false,
}) async {
  late String out;
  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(alwaysUse24HourFormat: use24),
      child: MaterialApp(
        home: Builder(
          builder: (context) {
            out = formatUtcInstant(context, instant);
            return const SizedBox();
          },
        ),
      ),
    ),
  );
  return out;
}

void main() {
  testWidgets('states the instant in UTC, not raw ISO text', (tester) async {
    final out = await render(tester, DateTime.utc(2026, 12, 10, 10, 5));
    expect(out, 'Dec 10, 2026, 10:05 AM UTC');
    expect(out, isNot(contains('T10:05')));
  });

  testWidgets('converts an offset instant to UTC and honours 24-hour', (
    tester,
  ) async {
    final instant = DateTime.parse('2026-12-10T23:30:00+04:00');
    expect(
      await render(tester, instant, use24: true),
      'Dec 10, 2026, 19:30 UTC',
    );
  });
}
