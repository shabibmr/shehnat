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
