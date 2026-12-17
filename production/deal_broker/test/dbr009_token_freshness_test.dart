import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_deal_broker/features/access/domain/auth_gateway.dart';
import 'package:shehnat_deal_broker/features/access/domain/token_freshness.dart';

void main() {
  final now = DateTime.utc(2026, 12, 17, 10);
  Future<String> fresh(List<ProviderToken> tokens, List<bool> forced,
      {String? Function()? identity, bool force = false}) => freshProviderToken(
        uid: 'uid-a', currentIdentity: identity ?? () => 'uid-a', now: () => now, force: force,
        read: (f) async { forced.add(f); return tokens.removeAt(0); });

  test('young cached token is reused without a provider refresh', () async {
    final forced = <bool>[];
    expect(await fresh([ProviderToken('cached', now.subtract(const Duration(minutes: 2)))], forced), 'cached');
    expect(forced, [false]);
  });

  test('token older than the backend window forces exactly one refresh', () async {
    final forced = <bool>[];
    final token = await fresh([
      ProviderToken('old', now.subtract(const Duration(minutes: 14))),
      ProviderToken('new', now),
    ], forced);
    expect(token, 'new');
    expect(forced, [false, true]);
  });

  test('future-dated or missing issue time is treated as stale', () async {
    final forced = <bool>[];
    expect(await fresh([ProviderToken('skewed', now.add(const Duration(minutes: 5))),
      ProviderToken('new', now)], forced), 'new');
    expect(forced, [false, true]);
  });

  test('still stale or empty after refresh fails closed', () async {
    await expectLater(fresh([ProviderToken('old', now.subtract(maxProviderTokenAge)),
      ProviderToken('old', now.subtract(maxProviderTokenAge))], []),
        throwsA(isA<ProviderSessionRevoked>()));
    await expectLater(fresh([const ProviderToken(null, null), ProviderToken('', now)], []),
        throwsA(isA<ProviderSessionRevoked>()));
  });

  test('identity change during the provider read rejects the token', () async {
    var uid = 'uid-a';
    await expectLater(freshProviderToken(uid: 'uid-a', currentIdentity: () => uid, now: () => now,
        read: (_) async { uid = 'uid-b'; return ProviderToken('token', now); }),
        throwsA(isA<ProviderSessionRevoked>()));
  });
}
