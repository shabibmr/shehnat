import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shehnat_investor/session/token_store.dart';

final tokenStoreProvider = Provider<TokenStore>((ref) => SecureTokenStore());

final sessionProvider = NotifierProvider<SessionController, Session>(
  SessionController.new,
);

class Session {
  const Session({
    required this.token,
    required this.restoring,
    required this.equityPreview,
  });

  const Session.signedOut({this.restoring = false})
    : token = null,
      equityPreview = false;

  const Session.signedIn(this.token, {this.equityPreview = false})
    : restoring = false;

  final String? token;
  final bool restoring;

  /// Local preview only. The server does not yet return an equity flag.
  final bool equityPreview;

  bool get signedIn => token != null && token!.isNotEmpty;
  bool get equityAccess => signedIn && equityPreview;
}

class SessionController extends Notifier<Session> {
  @override
  Session build() {
    _restore();
    return const Session.signedOut(restoring: true);
  }

  Future<void> _restore() async {
    final token = await ref.read(tokenStoreProvider).read();
    if (state.signedIn) return;
    state = (token == null || token.isEmpty)
        ? const Session.signedOut()
        : Session.signedIn(token);
  }

  Future<void> signIn(String token) async {
    final trimmed = token.trim();
    if (trimmed.isEmpty) return;
    await ref.read(tokenStoreProvider).write(trimmed);
    state = Session.signedIn(trimmed);
  }

  Future<void> signOut() async {
    await ref.read(tokenStoreProvider).write(null);
    state = const Session.signedOut();
  }

  void setEquityPreview(bool value) {
    final token = state.token;
    if (token == null) return;
    state = Session.signedIn(token, equityPreview: value);
  }
}
