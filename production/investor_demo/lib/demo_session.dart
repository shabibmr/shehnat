/// All values are fictional, held in memory, and never sent to a server.
class DemoSession {
  DemoSession({
    required this.startedAt,
    this.lifetime = const Duration(minutes: 30),
  });
  final DateTime startedAt;
  final Duration lifetime;

  static const initialWalletCents = 100000;
  static const sampleDistributionCents = 2500;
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
  bool _sampleBankSaved = false;
  int _depositedCents = 0;
  int _withdrawnCents = 0;
  int _settledCapitalCents = 0;
  int _settledPayoutCents = 0;
  int _distributionCents = 0;
  final List<DemoMovement> _movements = [];

  List<int> get contributions => List.unmodifiable(_contributions);
  List<DemoMovement> get movements => List.unmodifiable(_movements);
  bool get sampleConsent => _sampleConsent;
  bool get sampleKycReviewed => _sampleKycReviewed;
  bool get noticeRead => _noticeRead;
  bool get sampleFundingReviewed => _sampleFundingReviewed;
  bool get sampleWithdrawalReviewed => _sampleWithdrawalReviewed;
  bool get sampleTreasuryViewed => _sampleTreasuryViewed;
  bool get sampleBankSaved => _sampleBankSaved;
  int get unsettledCents => _participatedCents - _settledCapitalCents;
  int get settledPayoutCents => _settledPayoutCents;
  int get distributionCents => _distributionCents;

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

  int get participatedCents => _participatedCents;
  int get walletCents =>
      initialWalletCents +
      _depositedCents -
      _participatedCents -
      _withdrawnCents +
      _settledPayoutCents;
  int get remainingCents => opportunityRemainingCents - _participatedCents;
  int get statementClosingCents {
    var total = initialWalletCents;
    for (final movement in _movements) {
      total += movement.walletEffect;
    }
    return total;
  }

  DateTime get expiresAt => startedAt.add(lifetime);
  bool activeAt(DateTime now) =>
      now.isBefore(expiresAt) && !now.isBefore(startedAt);

  void saveSampleBank(DateTime now) {
    _requireActive(now);
    _sampleBankSaved = true;
  }

  /// Local practice only. Exact integer cents; never a payment or investment.
  void simulate(String input, DateTime now) {
    _requireActive(now);
    final cents = _parseCents(input);
    if (cents <= 0 || cents > walletCents || cents > remainingCents) {
      throw const FormatException(
        'Amount exceeds the fictional balance or capacity.',
      );
    }
    _participatedCents += cents;
    _contributions.add(cents);
    _movements.add(DemoMovement('Practice contribution', cents));
  }

  void simulateDeposit(String input, DateTime now) {
    _requireActive(now);
    final cents = _parseCents(input);
    if (cents <= 0 || _depositedCents + cents > 1000000) {
      throw const FormatException(
        'Amount exceeds the fictional balance or capacity.',
      );
    }
    _depositedCents += cents;
    _movements.add(DemoMovement('Deposit', cents));
  }

  void simulateWithdrawal(String input, DateTime now) {
    _requireActive(now);
    if (!_sampleBankSaved) {
      throw StateError('Save the sample payout account first.');
    }
    final cents = _parseCents(input);
    if (cents <= 0 || cents > walletCents) {
      throw const FormatException(
        'Amount exceeds the fictional balance or capacity.',
      );
    }
    _withdrawnCents += cents;
    _movements.add(DemoMovement('Fictional withdrawal', cents));
  }

  /// Returns unsettled practice capital. Profit and loss stay zero.
  void recordSampleSettlement(DateTime now) {
    _requireActive(now);
    final unsettled = unsettledCents;
    if (unsettled <= 0) {
      throw StateError('No unsettled practice contribution.');
    }
    _settledCapitalCents += unsettled;
    _settledPayoutCents += unsettled;
    _movements.add(DemoMovement('Fictional settlement', unsettled));
  }

  void recordSampleDistribution(DateTime now) {
    _requireActive(now);
    if (_distributionCents != 0) {
      throw StateError('Sample distribution already recorded.');
    }
    _distributionCents = sampleDistributionCents;
  }

  int _parseCents(String input) {
    final text = input.trim();
    if (!RegExp(r'^(0|[1-9][0-9]{0,5})(\.[0-9]{1,2})?$').hasMatch(text)) {
      throw const FormatException(
        'Enter a USD amount with up to two decimal places.',
      );
    }
    final parts = text.split('.');
    return int.parse(parts[0]) * 100 +
        (parts.length == 1 ? 0 : int.parse(parts[1].padRight(2, '0')));
  }
}

class DemoMovement {
  const DemoMovement(this.kind, this.cents);
  final String kind;
  final int cents;

  int get walletEffect {
    if (kind == 'Practice contribution' || kind == 'Fictional withdrawal') {
      return -cents;
    }
    return cents;
  }
}

/// Production screen ids that exist, mapped to an isolated demo surface.
/// This does not open the production app or accept a production identity.
const demoScreenParity = <String, String>{
  'AUTH-02': 'Sign-in and registration',
  'AUTH-03': 'Sign-in and registration',
  'REG-01': 'Sign-in and registration',
  'REG-04': 'KYC and verification',
  'REG-12': 'KYC and verification',
  'DASH-01': 'Overview',
  'SHP-01': 'Opportunities',
  'SHP-03': 'Shipment details',
  'SHP-11': 'Opportunities',
  'INV-01': 'Investment details',
  'INV-03': 'Shipment progress',
  'WAL-01': 'Wallet',
  'WAL-02': 'Add funds',
  'WAL-04': 'Sample bank account',
  'WAL-05': 'Withdraw funds',
  'PROF-01': 'Profile',
  'PROF-02': 'Notifications',
  'EQ-01': 'Equity and treasury',
  'EQ-07': 'Equity and treasury',
};

String demoUsd(int cents) =>
    'USD ${cents ~/ 100}.${(cents % 100).toString().padLeft(2, '0')}';
