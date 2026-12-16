import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/l10n/instant_format.dart';

// Built from local parts so the expected text holds in any time zone.
final now = DateTime(2026, 12, 16, 20);

Future<String> render(
  WidgetTester tester,
  DateTime local, {
  bool use24 = false,
}) async {
  late String out;
  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(alwaysUse24HourFormat: use24),
      child: MaterialApp(
        home: Builder(
          builder: (context) {
            // Server instants arrive in UTC.
            out = formatInstant(context, local.toUtc(), now: now);
            return const SizedBox();
          },
        ),
      ),
    ),
  );
  return out;
}

void main() {
  testWidgets('shows local time with a readable day', (tester) async {
    expect(
      await render(tester, DateTime(2026, 12, 16, 18, 30)),
      'Today, 6:30 PM',
    );
    expect(
      await render(tester, DateTime(2026, 12, 15, 9, 5)),
      'Yesterday, 9:05 AM',
    );
    expect(
      await render(tester, DateTime(2026, 12, 14, 18, 30)),
      '14 Dec, 6:30 PM',
    );
    expect(
      await render(tester, DateTime(2025, 3, 3, 18, 30)),
      '3 Mar 2025, 6:30 PM',
    );
  });

  testWidgets('honours the 24-hour setting', (tester) async {
    expect(
      await render(tester, DateTime(2026, 12, 14, 18, 30), use24: true),
      '14 Dec, 18:30',
    );
  });

  test('formats a day alone and leaves unreadable text as it is', () {
    expect(formatDateText('2027-01-28'), '28 Jan 2027');
    expect(formatDateText('soon'), 'soon');
  });
}
