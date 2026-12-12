import 'dart:async';
import 'dart:js_interop';
import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_investor/participation/contribution_lock.dart';
import 'withdrawal_cubit_cases.dart';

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
  registerWithdrawalCases();
  test('withdrawal command refuses another same-origin context lock, then recovers', () async {
    final frame = _document.createElement('iframe');
    _document.body.appendChild(frame);
    addTearDown(() => frame.remove());
    final f = WithdrawalHarness()..loseFirstResponse=true;
    final first = f.cubit('withdrawal-browser');
    await first.load();
    await first.confirm(bank:first.state.data!.options.banks.single,input:'10.01');
    final saved=f.store.entries['withdrawal-browser']!;
    final second=f.cubit('withdrawal-browser');
    await second.load();
    final entered=Completer<bool>(), finish=Completer<void>();
    Future<JSBoolean> hold(JSObject? lock) async {
      // Deliver the assertion input back into the test zone.
      entered.complete(lock!=null);
      if (lock==null) return false.toJS;
      await finish.future;
      return true.toJS;
    }
    final external=frame.contentWindow.navigator.locks.request(
      'shehnat:participation:withdrawal-browser:withdrawal-request',
      _Options(ifAvailable:true,mode:'exclusive'),
      ((JSObject? lock)=>hold(lock).toJS).toJS).toDart;
    try {
      expect(await entered.future,isTrue);
      await second.confirm();
      expect(f.commands.length,1);
      expect(second.state.intent?.matches(saved),isTrue);
      expect(f.store.entries['withdrawal-browser']?.matches(saved),isTrue);
    } finally {
      finish.complete();
    }
    expect((await external).toDart,isTrue);
    await second.confirm();
    expect(second.state.receipt?.replayed,isTrue);
    expect(f.writes,1);
    expect(f.commands.every((x)=>x.matches(saved)),isTrue);
    expect(f.store.entries,isEmpty);
  });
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
