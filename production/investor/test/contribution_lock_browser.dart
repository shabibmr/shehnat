import 'dart:async';
import 'dart:js_interop';
import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_investor/participation/contribution_lock.dart';

@JS('document')
external _Document get _document;
extension type _Document(JSObject _) implements JSObject {
  external _Frame createElement(String tag);
  external _Body get body;
}
extension type _Body(JSObject _) implements JSObject {
  external JSObject appendChild(_Frame frame);
}
extension type _Frame(JSObject _) implements JSObject {
  external _Window get contentWindow;
  external void remove();
}
extension type _Window(JSObject _) implements JSObject {
  external _Navigator get navigator;
}
extension type _Navigator(JSObject _) implements JSObject {
  external _LockManager get locks;
}
extension type _LockManager(JSObject _) implements JSObject {
  external JSPromise<JSBoolean> request(String name, _Options options, JSFunction callback);
}
extension type _Options._(JSObject _) implements JSObject {
  external factory _Options({required bool ifAvailable, required String mode});
}

void main() {
  test('exclusive contribution lock excludes another same-origin context through cleanup', () async {
    final frame = _document.createElement('iframe');
    _document.body.appendChild(frame);
    addTearDown(() => frame.remove());
    final entered=Completer<void>(), finish=Completer<void>();
    final first=withContributionLock('account','listing',() async {
      entered.complete();
      await finish.future;
    });
    await entered.future;
    final other=frame.contentWindow.navigator.locks;
    Future<bool> independentRequest() async {
      final answer=await other.request('shehnat:participation:account:listing',
        _Options(ifAvailable:true,mode:'exclusive'),
        ((JSObject? lock)=>(lock!=null).toJS).toJS).toDart;
      return answer.toDart;
    }
    try {
      expect(await independentRequest(),isFalse);
      expect(await withContributionLock('other-account','listing',()async{}),isTrue);
    } finally {
      finish.complete();
    }
    expect(await first,isTrue);
    expect(await independentRequest(),isTrue);
  });
  test('exception releases the browser lock for durable recovery',()async{
    await expectLater(withContributionLock('recover','listing',()async{
      throw StateError('uncertain receipt');
    }),throwsA(anything));
    expect(await withContributionLock('recover','listing',()async{}),isTrue);
  });
}
