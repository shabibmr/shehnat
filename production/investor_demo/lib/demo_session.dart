/// All values are fictional, held in memory, and never sent to a server.
class DemoSession {
  DemoSession({required this.startedAt, this.lifetime = const Duration(minutes: 30)});
  final DateTime startedAt;
  final Duration lifetime;

  static const initialWalletCents = 100000;
  static const opportunityName = 'Sample agricultural shipment';
  static const opportunityRemainingCents = 50000;
  int _participatedCents = 0;

  int get participatedCents => _participatedCents;
  int get walletCents => initialWalletCents - _participatedCents;
  int get remainingCents => opportunityRemainingCents - _participatedCents;
  DateTime get expiresAt => startedAt.add(lifetime);
  bool activeAt(DateTime now) => now.isBefore(expiresAt) && !now.isBefore(startedAt);

  /// Local practice only. Exact integer cents; never a payment or investment.
  void simulate(String input, DateTime now) {
    if (!activeAt(now)) throw StateError('Demo session expired.');
    final text = input.trim();
    if (!RegExp(r'^(0|[1-9][0-9]{0,5})(\.[0-9]{1,2})?$').hasMatch(text)) {
      throw const FormatException('Enter a USD amount with up to two decimal places.');
    }
    final parts = text.split('.');
    final cents = int.parse(parts[0]) * 100 +
        (parts.length == 1 ? 0 : int.parse(parts[1].padRight(2, '0')));
    if (cents <= 0 || cents > walletCents || cents > remainingCents) {
      throw const FormatException('Amount exceeds the fictional balance or capacity.');
    }
    _participatedCents += cents;
  }
}

String demoUsd(int cents) => 'USD ${cents ~/ 100}.${(cents % 100).toString().padLeft(2, '0')}';
