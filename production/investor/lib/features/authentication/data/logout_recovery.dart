/// Local logout fence independent of provider and storage implementations.
/// Only a cleanup marker is persisted; financial recovery intents are separate.
final class LogoutRecovery {
  LogoutRecovery({
    required this.readMarker,
    required this.writeMarker,
    required this.clearMarker,
    required this.signOutProvider,
    required this.currentIdentity,
  });

  final Future<bool> Function() readMarker;
  final Future<void> Function() writeMarker, clearMarker, signOutProvider;
  final String? Function() currentIdentity;
  bool _pending = false;
  bool get pending => _pending;

  Future<bool> recoverIfPending() async {
    if (!_pending && !await readMarker()) return false;
    await signOut();
    return true;
  }

  Future<void> signOut() async {
    _pending = true;
    try {
      await writeMarker();
    } catch (_) {
      // Still attempt provider cleanup. If both operations fail, a restart
      // cannot reliably recover the local logout intent.
    }
    await signOutProvider();
    if (currentIdentity() != null) throw StateError('Provider sign-out incomplete');
    await clearMarker();
    _pending = false;
  }
}
