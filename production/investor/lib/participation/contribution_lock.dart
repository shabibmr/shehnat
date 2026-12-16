import 'contribution_lock_native.dart'
    if (dart.library.js_interop) 'contribution_lock_web.dart' as platform;

/// Holds the browser-origin lock across durable read, write, dispatch and cleanup.
/// Never queue a second user's confirmation behind a currently executing request.
Future<bool> withContributionLock(
  String accountId, String listingId, Future<void> Function() action,
) => platform.tryContributionLock(
  'shehnat:participation:${Uri.encodeComponent(accountId)}:${Uri.encodeComponent(listingId)}',
  action,
);
