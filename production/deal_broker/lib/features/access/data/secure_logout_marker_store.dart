import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../domain/auth_gateway.dart';

/// Persists only the logout-pending marker in platform secure storage.
final class SecureLogoutMarkerStore implements LogoutMarkerStore {
  const SecureLogoutMarkerStore();
  static const _storage = FlutterSecureStorage();
  static const _marker = 'deal_broker.firebase.logout_pending';
  @override
  Future<bool> read() async => await _storage.read(key: _marker) != null;
  @override
  Future<void> write() => _storage.write(key: _marker, value: '1');
  @override
  Future<void> clear() => _storage.delete(key: _marker);
}
