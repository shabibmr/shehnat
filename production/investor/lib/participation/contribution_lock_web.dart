import 'dart:js_interop';

@JS('navigator')
external _Navigator get _navigator;

extension type _Navigator(JSObject _) implements JSObject {
  external _LockManager? get locks;
}

extension type _LockManager(JSObject _) implements JSObject {
  external JSPromise<JSBoolean> request(
    String name, _LockOptions options, JSFunction callback,
  );
}

extension type _LockOptions._(JSObject _) implements JSObject {
  external factory _LockOptions({required bool ifAvailable, required String mode});
}

/// Web Locks serializes participating tabs and same-origin frames. No local
/// storage read/write fallback: without a lock the command must not dispatch.
Future<bool> tryContributionLock(String name, Future<void> Function() action) async {
  final manager = _navigator.locks;
  if (manager == null) {
    throw StateError('Browser contribution lock unavailable');
  }
  Future<JSBoolean> run(JSObject? lock) async {
    if (lock == null) return false.toJS;
    await action();
    return true.toJS;
  }
  final result = await manager.request(
    name, _LockOptions(ifAvailable: true, mode: 'exclusive'),
    ((JSObject? lock) => run(lock).toJS).toJS,
  ).toDart;
  return result.toDart;
}
