/// Authentication workstream supplies the implementation. No persisted or
/// fabricated credentials are supplied by the foundation.
abstract interface class SessionRepository {
  Future<String> credential();
  bool get isCurrent;
}
