import 'package:material_ui/material_ui.dart';

import 'investor_strings.dart';

const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

String _day(DateTime date, {required bool withYear}) =>
    '${date.day} ${_months[date.month - 1]}${withYear ? ' ${date.year}' : ''}';

/// A server instant in the device's local time, such as "Today, 6:30 PM".
String formatInstant(BuildContext context, DateTime instant, {DateTime? now}) {
  final local = instant.toLocal();
  final today = (now ?? DateTime.now()).toLocal();
  final copy = InvestorStrings.of(context);
  final yesterday = DateTime(today.year, today.month, today.day - 1);
  final date = DateUtils.isSameDay(local, today)
      ? copy.today
      : DateUtils.isSameDay(local, yesterday)
      ? copy.yesterday
      : _day(local, withYear: local.year != today.year);
  final time = MaterialLocalizations.of(context).formatTimeOfDay(
    TimeOfDay.fromDateTime(local),
    alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
  );
  return '$date, $time';
}

/// [formatInstant] for server text; unreadable text is shown unchanged.
String formatInstantText(BuildContext context, String text) {
  final instant = DateTime.tryParse(text);
  return instant == null ? text : formatInstant(context, instant);
}

/// Day only, such as "28 Jan 2027", for expected dates and birthdays.
String formatDateText(String text) {
  final date = DateTime.tryParse(text)?.toLocal();
  return date == null ? text : _day(date, withYear: true);
}
