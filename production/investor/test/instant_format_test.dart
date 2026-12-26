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
            out = formatInstant(context, local.toUtc());
            return const SizedBox();
          },
        ),
      ),
    ),
  );
  return out;
}

void main() {
  testWidgets('shows local time with a numeric day', (tester) async {
    expect(
      await render(tester, DateTime(2026, 12, 16, 18, 30)),
      '16-12-2026, 6:30 PM',
    );
    expect(
      await render(tester, DateTime(2026, 12, 15, 9, 5)),
      '15-12-2026, 9:05 AM',
    );
    expect(
      await render(tester, DateTime(2026, 12, 14, 18, 30)),
      '14-12-2026, 6:30 PM',
    );
    expect(
      await render(tester, DateTime(2025, 3, 3, 18, 30)),
      '03-03-2025, 6:30 PM',
    );
  });

  testWidgets('honours the 24-hour setting', (tester) async {
    expect(
      await render(tester, DateTime(2026, 12, 14, 18, 30), use24: true),
      '14-12-2026, 18:30',
    );
  });

  test('formats a day alone and leaves unreadable text as it is', () {
    expect(formatDateText('2027-01-28'), '28-01-2027');
    expect(formatDateText('soon'), 'soon');
  });

  test('turns a typed day into the order the server takes', () {
    expect(isoFromTypedDate(' 28-01-2027 '), '2027-01-28');
    expect(isoFromTypedDate(''), '');
    expect(isoFromTypedDate('2027-01-28'), '?');
    expect(isoFromTypedDate('1-2-2027'), '?');
  });
}
