/// All values are fictional, held in memory, and never sent to a server.
class DemoSession {
  DemoSession({required this.startedAt, this.lifetime = const Duration(minutes: 30)});
  final DateTime startedAt;
  final Duration lifetime;

  static const initialWalletCents = 100000;
  static const opportunityName = 'Sample agricultural shipment';
  static const opportunityRemainingCents = 50000;
  int _participatedCents = 0;
  final List<int> _contributions = [];
  bool _sampleConsent = false;
  bool _sampleKycReviewed = false;
  bool _noticeRead = false;
  bool _sampleFundingReviewed = false;
  bool _sampleWithdrawalReviewed = false;
  bool _sampleTreasuryViewed = false;
  bool _sampleBankReviewed = false;
  bool _sampleProgressReviewed = false;

  List<int> get contributions => List.unmodifiable(_contributions);
  bool get sampleConsent => _sampleConsent;
  bool get sampleKycReviewed => _sampleKycReviewed;
  bool get noticeRead => _noticeRead;
  bool get sampleFundingReviewed => _sampleFundingReviewed;
  bool get sampleWithdrawalReviewed => _sampleWithdrawalReviewed;
  bool get sampleTreasuryViewed => _sampleTreasuryViewed;
  bool get sampleBankReviewed => _sampleBankReviewed;
  bool get sampleProgressReviewed => _sampleProgressReviewed;

  void _requireActive(DateTime now) {
    if (!activeAt(now)) throw StateError('Demo session expired.');
  }

  void acceptSampleConsent(DateTime now) {
    _requireActive(now);
    _sampleConsent = true;
  }

  void reviewSampleKyc(DateTime now) {
    _requireActive(now);
    if (!_sampleConsent) throw StateError('Review sample consent first.');
    _sampleKycReviewed = true;
  }

  void readSampleNotice(DateTime now) {
    _requireActive(now);
    _noticeRead = true;
  }

  // Review-only fictional screens. No money movement, bank selection, or provider.
  void reviewSampleFunding(DateTime now) {
    _requireActive(now);
    _sampleFundingReviewed = true;
  }

  void reviewSampleWithdrawal(DateTime now) {
    _requireActive(now);
    _sampleWithdrawalReviewed = true;
  }

  void viewSampleTreasury(DateTime now) {
    _requireActive(now);
    _sampleTreasuryViewed = true;
  }

  // Fixed synthetic examples: neither action changes the practice ledger.
  void reviewSampleBank(DateTime now) {
    _requireActive(now);
    _sampleBankReviewed = true;
  }

  void reviewSampleProgress(DateTime now) {
    _requireActive(now);
    _sampleProgressReviewed = true;
  }

  // The only practice debit is a simulated contribution. Never derive a
  // settlement, fee, profit, or payout from the fictional remaining capacity.
  int get practiceDebitCents => _contributions.fold(0, (sum, cents) => sum + cents);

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
    _contributions.add(cents);
  }
}

String demoUsd(int cents) => 'USD ${cents ~/ 100}.${(cents % 100).toString().padLeft(2, '0')}';
