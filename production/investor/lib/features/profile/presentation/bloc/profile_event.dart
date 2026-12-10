sealed class ProfileEvent {
  const ProfileEvent();
}
final class ProfileRefreshRequested extends ProfileEvent {
  const ProfileRefreshRequested();
}
final class ProfileDisplayNameSaved extends ProfileEvent {
  const ProfileDisplayNameSaved(this.displayName);
  final String displayName;
}
