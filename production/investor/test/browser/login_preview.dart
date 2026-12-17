// Test-only browser entry point. Never included in production main.dart.
import 'package:flutter/foundation.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:material_ui/material_ui.dart';
import 'package:http/testing.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/app.dart';
import 'package:shehnat_investor/features/authentication/domain/repositories/session_repository.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  usePathUrlStrategy();
  // Expose actual Flutter accessibility semantics to the browser runner.
  SemanticsBinding.instance.ensureSemantics();
  runApp(
    ShehnatInvestorApp(
      sessionRepository: _BrowserLoginRepository(),
      createClient: (token) => ApiClient(
        baseUrl: 'http://127.0.0.1:1',
        token: token,
        httpClient: MockClient((_) async {
          throw StateError('Unexpected backend request in login fixture');
        }),
      ),
    ),
  );
}

final class _BrowserLoginRepository implements InvestorRegistrationRepository {
  int attempts = 0;

  @override
  String? get currentIdentity => 'browser-test-only';

  @override
  Stream<String?> get identityChanges => const Stream.empty();

  @override
  Future<SessionAccount?> restore() async {
    debugPrint('LOGIN_FIXTURE_RESTORE_ATTEMPT ${++attempts}');
    throw const TransientSessionRestoreFailure();
  }

  @override
  Future<SessionAccount> signInWithGoogle() async =>
      throw const GoogleSignInCancelled();

  @override
  Future<String> freshCredential(SessionAccount account) async =>
      throw const SessionRevoked();

  @override
  Future<SessionAccount> authenticate(String credential) async =>
      throw UnsupportedError('Google only');

  @override
  Future<SessionAccount> registerInvestor({
    required String providerUid,
    required String firstName,
    required String displayName,
  }) async => throw UnsupportedError('No registration in browser fixture');

  @override
  Future<void> signOut() async {}
}
