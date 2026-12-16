import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_investor_demo/demo_session.dart';

void main() {
  final start = DateTime.utc(2026, 12, 11);
  test('practice uses exact cents and never exceeds sample capacity', () {
    final session = DemoSession(startedAt: start);
    session.simulate('10.01', start);
    expect(session.participatedCents, 1001);
    expect(session.walletCents, 98999);
    expect(session.remainingCents, 48999);
    expect(() => session.simulate('490', start), throwsFormatException);
    expect(() => session.simulate('0', start), throwsFormatException);
    expect(() => session.simulate('1.001', start), throwsFormatException);
    expect(session.participatedCents, 1001);
  });

  test('expiry boundary and backward wall clock deny writes', () {
    final session = DemoSession(startedAt: start);
    final last = start.add(const Duration(minutes: 30, milliseconds: -1));
    session.simulate('0.01', last);
    expect(
      () => session.simulate('1', start.subtract(const Duration(seconds: 1))),
      throwsStateError,
    );
    expect(() => session.simulate('1', session.expiresAt), throwsStateError);
    expect(session.participatedCents, 1);
  });

  test('synthetic actions are isolated, review-only, and expire', () {
    final session = DemoSession(startedAt: start);
    final other = DemoSession(startedAt: start);
    expect(() => session.reviewSampleKyc(start), throwsStateError);
    session.acceptSampleConsent(start);
    session.reviewSampleKyc(start);
    session.readSampleNotice(start);
    session.reviewSampleFunding(start);
    session.reviewSampleWithdrawal(start);
    session.viewSampleTreasury(start);
    expect(session.sampleKycReviewed, isTrue);
    expect(session.noticeRead, isTrue);
    expect(session.sampleFundingReviewed, isTrue);
    expect(session.sampleWithdrawalReviewed, isTrue);
    expect(session.sampleTreasuryViewed, isTrue);
    expect(session.walletCents, DemoSession.initialWalletCents);
    expect(other.sampleConsent, isFalse);
    expect(other.noticeRead, isFalse);
    session.simulate('1.01', start);
    session.simulate('2.02', start);
    expect(session.contributions, [101, 202]);
    expect(() => session.contributions.add(100), throwsUnsupportedError);
    expect(other.contributions, isEmpty);
    for (final action in [
      session.acceptSampleConsent,
      session.reviewSampleKyc,
      session.readSampleNotice,
      session.reviewSampleFunding,
      session.reviewSampleWithdrawal,
      session.viewSampleTreasury,
      session.saveSampleBank,
      session.recordSampleSettlement,
      session.recordSampleDistribution,
    ]) {
      expect(() => action(session.expiresAt), throwsStateError);
    }
    expect(
      () => session.simulateDeposit('1', session.expiresAt),
      throwsStateError,
    );
    expect(
      () => session.simulateWithdrawal('1', session.expiresAt),
      throwsStateError,
    );
  });

  test(
    'local bank, deposit, settlement and withdrawal stay in one session',
    () {
      final session = DemoSession(startedAt: start);
      final other = DemoSession(startedAt: start);
      expect(() => session.simulateWithdrawal('1', start), throwsStateError);
      session.saveSampleBank(start);
      session.simulateDeposit('20', start);
      session.simulate('10', start);
      final beforeReview = session.walletCents;
      session.reviewSampleFunding(start);
      expect(session.walletCents, beforeReview);
      session.recordSampleSettlement(start);
      expect(session.unsettledCents, 0);
      expect(session.settledPayoutCents, 1000);
      expect(() => session.recordSampleSettlement(start), throwsStateError);
      session.simulateWithdrawal('5', start);
      session.recordSampleDistribution(start);
      expect(session.distributionCents, DemoSession.sampleDistributionCents);
      expect(session.walletCents, 101500);
      expect(session.statementClosingCents, session.walletCents);
      expect(other.walletCents, DemoSession.initialWalletCents);
      expect(other.movements, isEmpty);
      expect(other.sampleBankSaved, isFalse);
    },
  );

  test('demo surfaces cover the production screens that exist', () {
    expect(demoScreenParity.keys, [
      'AUTH-02',
      'AUTH-03',
      'REG-01',
      'REG-04',
      'REG-12',
      'DASH-01',
      'SHP-01',
      'SHP-03',
      'SHP-11',
      'INV-01',
      'INV-03',
      'WAL-01',
      'WAL-02',
      'WAL-04',
      'WAL-05',
      'PROF-01',
      'PROF-02',
      'EQ-01',
      'EQ-07',
    ]);
    expect(demoScreenParity.values.toSet(), {
      'Sign-in and registration',
      'KYC and verification',
      'Overview',
      'Opportunities',
      'Shipment details',
      'Investment details',
      'Shipment progress',
      'Wallet',
      'Add funds',
      'Sample bank account',
      'Withdraw funds',
      'Profile',
      'Notifications',
      'Equity and treasury',
    });
  });

  test(
    'expiry denies practice and a new session starts from fictional defaults',
    () {
      final session = DemoSession(startedAt: start);
      session.simulate('5', start);
      final expired = start.add(const Duration(minutes: 30));
      expect(session.activeAt(expired), isFalse);
      expect(() => session.simulate('1', expired), throwsStateError);
      final fresh = DemoSession(startedAt: expired);
      expect(fresh.participatedCents, 0);
      expect(fresh.walletCents, DemoSession.initialWalletCents);
    },
  );
}
