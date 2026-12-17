import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shehnat_deal_broker/features/access/domain/auth_gateway.dart';

/// Synthetic provider; no Firebase project or credentials involved.
final class FakeGateway implements AuthGateway {
  final changes = StreamController<String?>.broadcast();
  String? uid;
  Object? signInError;
  String signInUid = 'uid-a';
  bool failSignOut = false;
  DateTime issuedAt = DateTime.now();
  final forcedReads = <bool>[];
  @override Stream<String?> get identityChanges => changes.stream;
  @override String? get currentUid => uid;
  void emit(String? next) { uid = next; changes.add(next); }
  @override
  Future<String> signInWithGoogle() async {
    if (signInError case final Object error) throw error;
    uid = signInUid;
    return signInUid;
  }
  @override
  Future<ProviderToken> readToken(String id, {required bool force}) async {
    if (uid != id) throw const ProviderSessionRevoked();
    forcedReads.add(force);
    return ProviderToken('synthetic-$id', force ? DateTime.now() : issuedAt);
  }
  @override
  Future<void> signOut() async {
    if (failSignOut) throw StateError('offline');
    uid = null;
    changes.add(null);
  }
}

final class MemoryMarkers implements LogoutMarkerStore {
  bool marker = false;
  @override Future<bool> read() async => marker;
  @override Future<void> write() async => marker = true;
  @override Future<void> clear() async => marker = false;
}

/// Own-account fixture served by path. Records every request.
final class AccountServer {
  AccountServer({this.role = 'active', this.kyc = 'approved', this.partyStatus = 'active',
      this.registered = true, this.eligible = true, this.applications = const []});
  String? role;
  String kyc, partyStatus;
  bool registered, eligible;
  List<Map<String, Object?>> applications;
  int? statusOverride;
  String? overridePath;
  String? codeOverride;
  final requests = <String>[];
  int registerCalls = 0;
  int registerStatus = 201;

  http.Response _json(Object body, [int status = 200]) => http.Response(jsonEncode(body), status);

  http.Client client() => MockClient((r) async {
    requests.add('${r.method} ${r.url.path}');
    if (statusOverride case final int status when overridePath == null || overridePath == r.url.path) return _json({'code': codeOverride ?? 'request_failed'}, status);
    switch (r.url.path) {
      case '/api/v1/auth/registration-eligibility':
        return _json({'eligible': eligible && !registered});
      case '/api/v1/auth/register':
        registerCalls++;
        registered = true;
        return registerStatus == 201 ? _json({'id': 'u1'}, 201) : _json({'code': 'identity_conflict'}, registerStatus);
      case '/api/v1/me':
        if (!registered) return _json({'code': 'account_not_active'}, 403);
        return _json({'id': 'u1', 'accountType': 'customer', 'partyId': 'p1',
          'permissions': [if (role == 'active') 'listing.create', 'application.submit', 'profile.own']});
      case '/api/v1/me/party':
        return _json({'id': 'p1', 'status': partyStatus, 'kyc_status': kyc, 'version': 1});
      case '/api/v1/me/manager-profile':
        return _json({'role': role, 'profile': role == 'active' ? {'trading_name': 'Synthetic Trading'} : null});
      case '/api/v1/me/applications':
        return _json({'items': applications});
    }
    return _json({'code': 'not_found'}, 404);
  });
}
