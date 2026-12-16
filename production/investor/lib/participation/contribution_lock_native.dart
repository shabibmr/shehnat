// Native route/session concurrency is serialized by ParticipationBloc.
Future<bool> tryContributionLock(String name, Future<void> Function() action) async {
  await action();
  return true;
}
