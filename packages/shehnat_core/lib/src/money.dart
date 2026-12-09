/// Every amount on Shehnat is US dollars. The API returns whole cents
/// (1 USD = 100 cents) and takes dollars with at most 2 decimals.
/// Never hold money in a double.

/// Formats cents as `USD 1,234.56`. Negative amounts get a leading minus.
String usd(int cents) {
  final negative = cents < 0;
  final abs = cents.abs();
  final dollars = abs ~/ 100;
  final rest = (abs % 100).toString().padLeft(2, '0');
  final grouped = dollars
      .toString()
      .replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');
  return '${negative ? '-' : ''}USD $grouped.$rest';
}

/// Parses what a person typed (`1,234.5`) into cents, or returns null if it
/// is not a positive dollar amount with at most 2 decimals.
int? parseUsd(String input) {
  final s = input.replaceAll(',', '').trim();
  final m = RegExp(r'^(\d+)(?:\.(\d{1,2}))?$').firstMatch(s);
  if (m == null) return null;
  final cents = int.parse(m[1]!) * 100 + int.parse((m[2] ?? '0').padRight(2, '0'));
  return cents > 0 ? cents : null;
}
