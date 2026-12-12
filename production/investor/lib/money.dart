/// Formats an integer cent string from the API. Never parses money as a float.
String usdFromCents(String cents) {
  final negative = cents.startsWith('-');
  final digits = negative ? cents.substring(1) : cents;
  if (digits.isEmpty || !RegExp(r'^[0-9]+$').hasMatch(digits)) {
    throw FormatException('cents must be an integer string', cents);
  }
  final value = BigInt.parse(digits);
  final whole = value ~/ BigInt.from(100);
  final fraction = (value % BigInt.from(100)).toString().padLeft(2, '0');
  final sign = negative ? '-' : '';
  return '$sign\$$whole.$fraction';
}

/// Exact amount without symbol, for a separately displayed currency code.
String usdAmountFromCents(String cents) => usdFromCents(cents).replaceFirst(r'$', '');
