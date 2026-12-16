/// Available only to a currently authenticated real investor.
class DemoEntry {
  const DemoEntry(this.enter, {required this.showInvitation});
  final Future<void> Function() enter;
  final bool showInvitation;

  /// Keep the invitation available until KYC approval, even after demo use.
  bool showOnHome({required bool knownUnverified}) =>
      showInvitation || knownUnverified;
}

/// Present only inside the demo.
class DemoControls {
  const DemoControls({required this.exit, required this.reset, this.signOut});
  final Future<void> Function() exit, reset;
  final void Function()? signOut;
}
