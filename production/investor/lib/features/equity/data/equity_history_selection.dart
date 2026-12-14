import 'equity_statement.dart';

/// Filters already loaded records only, using inclusive UTC calendar dates.
/// This is not an authoritative period statement or account balance.
class EquityHistorySelection {
  EquityHistorySelection(EquityStatement statement, {DateTime? from, DateTime? through})
      : rows = List.unmodifiable(statement.items.where((row) {
          final instant = DateTime.parse(row.postedAt).toUtc();
          final day = DateTime.utc(instant.year, instant.month, instant.day);
          return (from == null || !day.isBefore(_day(from))) &&
              (through == null || !day.isAfter(_day(through)));
        })) {
    if (from != null && through != null && _day(from).isAfter(_day(through))) {
      throw ArgumentError('Invalid date range');
    }
  }

  static DateTime _day(DateTime date) => DateTime.utc(date.year, date.month, date.day);
  final List<EquityDistribution> rows;
  String get totalCents => rows.fold<BigInt>(
      BigInt.zero, (sum, row) => sum + BigInt.parse(row.amountCents)).toString();
}
