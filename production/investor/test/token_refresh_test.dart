import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_investor/features/authentication/data/token_refresh.dart';
import 'package:shehnat_investor/features/authentication/domain/repositories/session_repository.dart';

void main() {
  final now = DateTime.utc(2026, 12, 10);
  test('a fresh token does not force a network refresh', () async {
    final calls = <bool>[];
    final value = await freshProviderToken(
      uid: 'uid', currentIdentity: () => 'uid', now: () => now,
      read: (force) async {
        calls.add(force);
        return ProviderToken('fresh', now.subtract(const Duration(minutes: 9)));
      },
    );
    expect(value, 'fresh');
    expect(calls, [false]);
  });
  test('ten-minute token is refreshed before the server limit', () async {
    final calls = <bool>[];
    final value = await freshProviderToken(
      uid: 'uid', currentIdentity: () => 'uid', now: () => now,
      read: (force) async {
        calls.add(force);
        return ProviderToken(force ? 'fresh' : 'old',
            force ? now : now.subtract(const Duration(minutes: 10)));
      },
    );
    expect(value, 'fresh');
    expect(calls, [false, true]);
  });
  test('identity change during refresh discards the credential', () async {
    String? identity = 'uid';
    await expectLater(freshProviderToken(
      uid: 'uid', currentIdentity: () => identity, now: () => now,
      read: (_) async {
        identity = 'other';
        return ProviderToken('wrong-session', now);
      },
    ), throwsA(isA<SessionRevoked>()));
  });
  test('forced refresh must return a usable fresh credential', () async {
    await expectLater(freshProviderToken(
      uid: 'uid', currentIdentity: () => 'uid', now: () => now,
      force: true,
      read: (_) async => ProviderToken('stale', now.subtract(const Duration(minutes: 15))),
    ), throwsA(isA<SessionRevoked>()));
  });
}
