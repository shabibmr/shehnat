/// Authentication workstream supplies the implementation. No persisted or
/// fabricated credentials are supplied by the foundation.
abstract interface class SessionRepository {
  Future<String> credential();
  bool get isCurrent;
}

/// One instance per authenticated identity generation. Revocation is permanent,
/// including when the same account signs in again. No credentials are persisted.
final class SessionLease implements SessionRepository {
  SessionLease(this._load, {this.isIdentityCurrent});
  final Future<String> Function() _load;
  final bool Function()? isIdentityCurrent;
  bool _current = true;
  @override
  bool get isCurrent {
    if (_current && !(isIdentityCurrent?.call() ?? true)) {
      _current = false;
    }
    return _current;
  }
  void revoke() => _current = false;
  @override
  Future<String> credential() async {
    if (!isCurrent) throw StateError('Session revoked');
    final token = await _load().timeout(const Duration(seconds: 20));
    if (!isCurrent) throw StateError('Session revoked');
    return token;
  }
}
