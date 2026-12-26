import 'package:material_ui/material_ui.dart';


String _two(int value) => value.toString().padLeft(2, '0');

String _day(DateTime date) =>
    '${_two(date.day)}-${_two(date.month)}-${date.year}';

/// A server instant in the device's local time, such as "14-12-2026, 6:30 PM".
String formatInstant(BuildContext context, DateTime instant) {
  final local = instant.toLocal();
  final time = MaterialLocalizations.of(context).formatTimeOfDay(
    TimeOfDay.fromDateTime(local),
    alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
  );
  return '${_day(local)}, $time';
}

/// [formatInstant] for server text; unreadable text is shown unchanged.
String formatInstantText(BuildContext context, String text) {
  final instant = DateTime.tryParse(text);
  return instant == null ? text : formatInstant(context, instant);
}

/// Day only, such as "28-01-2027", for expected dates and birthdays.
String formatDateText(String text) {
  final date = DateTime.tryParse(text)?.toLocal();
  return date == null ? text : _day(date);
}

/// A typed dd-mm-yyyy day in the server's yyyy-mm-dd order. Empty stays empty;
/// any other shape becomes "?", which every date check refuses. Whether the day
/// exists is left to those checks.
String isoFromTypedDate(String typed) {
  final text = typed.trim();
  if (text.isEmpty) return '';
  final match = RegExp(r'^(\d{2})-(\d{2})-(\d{4})$').firstMatch(text);
  return match == null ? '?' : '${match[3]}-${match[2]}-${match[1]}';
}
