import 'dart:convert';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../domain/broker_registration.dart';
import '../domain/registration.dart';

export '../domain/broker_registration.dart' show RegistrationProgress;

abstract interface class RegistrationProgressStore {
  Future<RegistrationProgress?> read(String applicationId);
  Future<void> write(String applicationId, RegistrationProgress progress);
  Future<void> clear(String applicationId);
}

final class NoRegistrationProgressStore implements RegistrationProgressStore {
  const NoRegistrationProgressStore();
  @override Future<RegistrationProgress?> read(String applicationId) async => null;
  @override Future<void> write(String applicationId, RegistrationProgress progress) async =>
      throw UnsupportedError('Progress storage unavailable');
  @override Future<void> clear(String applicationId) async {}
}

final class SecureRegistrationProgressStore implements RegistrationProgressStore {
  const SecureRegistrationProgressStore();
  static const _storage = FlutterSecureStorage();
  String _key(String id) => 'shehnat.dbr.registration.v1.${requireUuid(id)}';
  @override
  Future<RegistrationProgress?> read(String applicationId) async {
    if (kIsWeb) return null; // Web durability unverified; never claim saved progress.
    final raw = await _storage.read(key: _key(applicationId));
    if (raw == null) return null;
    try { return RegistrationProgress.fromJson(Map<String, dynamic>.from(jsonDecode(raw) as Map)); }
    catch (_) { await clear(applicationId); return null; }
  }
  @override
  Future<void> write(String applicationId, RegistrationProgress progress) async {
    if (kIsWeb) throw UnsupportedError('Web durability unverified');
    final encoded = jsonEncode(progress.toJson());
    await _storage.write(key: _key(applicationId), value: encoded);
    if (await _storage.read(key: _key(applicationId)) != encoded) throw StateError('Persistence unconfirmed');
  }
  @override
  Future<void> clear(String applicationId) async {
    if (kIsWeb) return;
    await _storage.delete(key: _key(applicationId));
  }
}
