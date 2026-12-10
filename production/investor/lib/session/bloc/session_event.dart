sealed class SessionEvent {
  const SessionEvent();
}

final class SessionRestoreRequested extends SessionEvent {
  const SessionRestoreRequested();
}

final class SessionDebugSignInRequested extends SessionEvent {
  const SessionDebugSignInRequested(this.token);
  final String token;
}

final class SessionSignOutRequested extends SessionEvent {
  const SessionSignOutRequested();
}

final class SessionEquityPreviewChanged extends SessionEvent {
  const SessionEquityPreviewChanged(this.enabled);
  final bool enabled;
}
