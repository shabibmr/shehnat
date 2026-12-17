sealed class AccountEntryEvent {
  const AccountEntryEvent();
}
final class AccountEntryGoogleRequested extends AccountEntryEvent {
  const AccountEntryGoogleRequested();
}
final class AccountEntryCreateRequested extends AccountEntryEvent {
  const AccountEntryCreateRequested(this.firstName, this.displayName);
  final String firstName, displayName;
}
