sealed class Session {
  const Session();
  const factory Session.signedOut({bool restoring = false}) = SessionSignedOut;
  const factory Session.signedIn(String token, {bool equityPreview = false}) = SessionSignedIn;

  String? get token => null;
  bool get restoring => false;
  bool get equityPreview => false;
  bool get signedIn => token?.isNotEmpty ?? false;
  bool get equityAccess => signedIn && equityPreview;
}

final class SessionSignedOut extends Session {
  const SessionSignedOut({this.restoring = false});
  @override
  final bool restoring;
}

final class SessionSignedIn extends Session {
  const SessionSignedIn(this.token, {this.equityPreview = false});
  @override
  final String token;
  @override
  final bool equityPreview;
}

final class SessionFailure extends Session {
  const SessionFailure();
}
