import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_investor/features/authentication/data/logout_recovery.dart';

void main() {
  test('persistent marker retries failed logout across repository recreation', () async {
    var marker=false, fail=true, calls=0;
    String? uid='old';
    LogoutRecovery create()=>LogoutRecovery(
      readMarker:()async=>marker,
      writeMarker:()async{marker=true;},
      clearMarker:()async{marker=false;},
      signOutProvider:()async{calls++;if(fail)throw StateError('offline');uid=null;},
      currentIdentity:()=>uid,
    );
    final first=create();
    await expectLater(first.signOut(),throwsStateError);
    expect(first.pending,isTrue);expect(marker,isTrue);expect(uid,'old');
    final restarted=create();
    await expectLater(restarted.recoverIfPending(),throwsStateError);
    expect(marker,isTrue);expect(restarted.pending,isTrue);
    fail=false;
    expect(await restarted.recoverIfPending(),isTrue);
    expect(marker,isFalse);expect(uid,isNull);expect(restarted.pending,isFalse);
    expect(await create().recoverIfPending(),isFalse);expect(calls,3);
  });
  test('storage write failure still attempts provider sign-out',()async{
    String? uid='old';
    final recovery=LogoutRecovery(readMarker:()async=>false,
      writeMarker:()async{throw StateError('storage unavailable');},
      clearMarker:()async{},signOutProvider:()async{uid=null;},currentIdentity:()=>uid);
    await recovery.signOut();
    expect(uid,isNull);expect(recovery.pending,isFalse);
  });
  test('provider claiming success while identity persists retains marker',()async{
    var marker=false;
    final recovery=LogoutRecovery(readMarker:()async=>marker,
      writeMarker:()async{marker=true;},clearMarker:()async{marker=false;},
      signOutProvider:()async{},currentIdentity:()=> 'old');
    await expectLater(recovery.signOut(),throwsStateError);
    expect(marker,isTrue);expect(recovery.pending,isTrue);
  });
}
