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
    expect(() => session.simulate('1', start.subtract(const Duration(seconds: 1))), throwsStateError);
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
      session.acceptSampleConsent, session.reviewSampleKyc, session.readSampleNotice,
      session.reviewSampleFunding, session.reviewSampleWithdrawal, session.viewSampleTreasury,
    ]) {
      expect(() => action(session.expiresAt), throwsStateError);
    }
  });

  test('bank and progress reviews never change the exact practice statement', () {
    final session = DemoSession(startedAt: start);
    session.simulate('10.01', start);
    session.reviewSampleBank(start);
    session.reviewSampleProgress(start);
    expect(session.sampleBankReviewed, isTrue);
    expect(session.sampleProgressReviewed, isTrue);
    expect(session.practiceDebitCents, 1001);
    expect(session.walletCents, 98999);
    expect(session.contributions, [1001]);
    final fresh = DemoSession(startedAt: start);
    expect(fresh.sampleBankReviewed, isFalse);
    expect(fresh.sampleProgressReviewed, isFalse);
    expect(fresh.practiceDebitCents, 0);
    expect(() => session.reviewSampleBank(session.expiresAt), throwsStateError);
    expect(() => session.reviewSampleProgress(session.expiresAt), throwsStateError);
  });

  test('expiry denies practice and a new session starts from fictional defaults', () {
    final session = DemoSession(startedAt: start);
    session.simulate('5', start);
    final expired = start.add(const Duration(minutes: 30));
    expect(session.activeAt(expired), isFalse);
    expect(() => session.simulate('1', expired), throwsStateError);
    final fresh = DemoSession(startedAt: expired);
    expect(fresh.participatedCents, 0);
    expect(fresh.walletCents, DemoSession.initialWalletCents);
  });
}
