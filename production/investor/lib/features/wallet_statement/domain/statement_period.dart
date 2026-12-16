/// Calendar days in UTC. Both endpoints are inclusive.
final class StatementPeriod {
  const StatementPeriod._(this.from, this.through);
  final String from, through;

  static StatementPeriod? parse(String from, String through) {
    bool valid(String day) {
      if (!RegExp(r'^[0-9]{4}-[0-9]{2}-[0-9]{2}$').hasMatch(day) ||
          day.startsWith('0000')) {
        return false;
      }
      final date = DateTime.tryParse('${day}T00:00:00Z');
      return date != null && date.toIso8601String().split('T').first == day;
    }

    if (!valid(from) || !valid(through) || from.compareTo(through) > 0) {
      return null;
    }
    return StatementPeriod._(from, through);
  }

  bool contains(String postedAt) {
    final instant = DateTime.tryParse(postedAt);
    if (instant == null || !instant.isUtc) return false;
    final day = instant.toIso8601String().split('T').first;
    return day.compareTo(from) >= 0 && day.compareTo(through) <= 0;
  }
}
