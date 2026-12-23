/// Formats an integer-cent API amount for display in the Investor app's
/// currently supported English locale. Never parses money as a float.
String usdFromCents(String cents) => _formatCents(cents, symbol: true);

/// The same grouped display amount, with a separately displayed currency code.
String usdAmountFromCents(String cents) => _formatCents(cents);

/// Ungrouped decimal for editable fields (not a presentation label). Keep the
/// canonical input grammar: no currency symbol, thousands separators or spaces.
String usdEditableAmountFromCents(String cents) =>
    _formatCents(cents, grouped: false);

String _formatCents(String cents, {bool symbol = false, bool grouped = true}) {
  final negative = cents.startsWith('-');
  final digits = negative ? cents.substring(1) : cents;
  if (digits.isEmpty || !RegExp(r'^[0-9]+$').hasMatch(digits)) {
    throw FormatException('cents must be an integer string', cents);
  }
  final value = BigInt.parse(digits);
  final whole = (value ~/ BigInt.from(100)).toString();
  final fraction = (value % BigInt.from(100)).toString().padLeft(2, '0');
  final sign = negative ? '-' : '';
  final currency = symbol ? r'$' : '';
  final amount = grouped ? _groupWholeDigits(whole) : whole;
  return '$sign$currency$amount.$fraction';
}

String _groupWholeDigits(String whole) {
  final result = StringBuffer();
  for (var i = 0; i < whole.length; i++) {
    if (i != 0 && (whole.length - i) % 3 == 0) result.write(',');
    result.write(whole[i]);
  }
  return result.toString();
}
