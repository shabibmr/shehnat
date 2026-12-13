import 'statement_period.dart';

/// Snapshot covers all posted wallet journals, even when row filters are active.
final class StatementTotals {
  StatementTotals({
    required this.period,
    required this.asOf,
    required this.snapshot,
    required this.opening,
    required this.credits,
    required this.debits,
    required this.closing,
    required this.withdrawal,
    required this.compliance,
    required this.count,
  }) {
    if (!asOf.isUtc ||
        !RegExp(r'^[a-f0-9]{64}$').hasMatch(snapshot) ||
        [
          opening,
          credits,
          debits,
          closing,
          withdrawal,
          compliance,
          count,
        ].any((v) => !RegExp(r'^(0|[1-9][0-9]*)$').hasMatch(v)) ||
        BigInt.parse(opening) + BigInt.parse(credits) - BigInt.parse(debits) !=
            BigInt.parse(closing) ||
        (count == '0' && (credits != '0' || debits != '0'))) {
      throw const FormatException('Invalid posted wallet totals');
    }
  }
  final StatementPeriod period;
  final DateTime asOf;
  final String snapshot,
      opening,
      credits,
      debits,
      closing,
      withdrawal,
      compliance,
      count;

  bool matches(StatementPeriod? requested) =>
      requested?.from == period.from && requested?.through == period.through;

  // Different pages may be read at different times from unchanged records.
  (String, String, String, String, String, String, String, String)
  get identity => (
    snapshot,
    opening,
    credits,
    debits,
    closing,
    withdrawal,
    compliance,
    count,
  );
}
