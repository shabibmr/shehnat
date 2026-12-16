sealed class AccessState {
  const AccessState();
}
final class AccessLocked extends AccessState {
  const AccessLocked();
}
final class AccessLoading extends AccessState {
  const AccessLoading();
}
final class AccessApproved extends AccessState {
  const AccessApproved();
}
