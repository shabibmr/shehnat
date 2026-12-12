sealed class AccessEvent {
  const AccessEvent();
}
final class AccessRequested extends AccessEvent {
  const AccessRequested();
}
final class AccessInvalidated extends AccessEvent {
  const AccessInvalidated();
}
