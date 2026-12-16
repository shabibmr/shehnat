import 'package:material_ui/material_ui.dart';

/// Locale-aware date and time for a server instant, always stated in UTC so a
/// financial record is never shown in an ambiguous device time zone.
String formatUtcInstant(BuildContext context, DateTime instant) {
  final l10n = MaterialLocalizations.of(context);
  final utc = instant.toUtc();
  final time = l10n.formatTimeOfDay(
    TimeOfDay.fromDateTime(utc),
    alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
  );
  return '${l10n.formatShortDate(utc)}, $time UTC';
}
