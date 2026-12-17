import 'auth_gateway.dart';

/// The backend rejects ID tokens whose `iat` is older than 900 seconds
/// (production/backend/src/auth.ts). Refresh well before that boundary so a
/// slow request is never sent with a token that expires in flight.
const maxProviderTokenAge = Duration(minutes: 10);
const _clockSkew = Duration(seconds: 30);

bool _stale(DateTime? issued, DateTime now) => issued == null ||
    now.difference(issued) >= maxProviderTokenAge ||
    issued.isAfter(now.add(_clockSkew));

/// Returns a fresh provider token for [uid], forcing one provider refresh when
/// the cached token is stale. Fails closed with [ProviderSessionRevoked] when
/// the identity changes during the read or no fresh token can be obtained.
/// Mirrors the verified Investor policy (production/investor token_refresh).
Future<String> freshProviderToken({
  required String uid,
  required String? Function() currentIdentity,
  required Future<ProviderToken> Function(bool force) read,
  required DateTime Function() now,
  bool force = false,
}) async {
  void checkIdentity() {
    if (currentIdentity() != uid) throw const ProviderSessionRevoked();
  }
  checkIdentity();
  var result = await read(force);
  checkIdentity();
  if (!force && _stale(result.issuedAt, now())) {
    result = await read(true);
    checkIdentity();
  }
  final token = result.value;
  if (token == null || token.isEmpty || _stale(result.issuedAt, now())) {
    throw const ProviderSessionRevoked();
  }
  return token;
}
