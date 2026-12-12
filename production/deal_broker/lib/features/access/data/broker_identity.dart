import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'broker_access_repository.dart';
import 'logout_recovery.dart';

import '../../../core/data/api_client.dart';
import '../../../core/domain/session_repository.dart';

Future<FirebaseAuth?> initializeBrokerFirebase() async {
  const key = String.fromEnvironment('FIREBASE_API_KEY');
  const app = String.fromEnvironment('FIREBASE_APP_ID');
  const project = String.fromEnvironment('FIREBASE_PROJECT_ID');
  const sender = String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID');
  const iosClient = String.fromEnvironment('FIREBASE_IOS_CLIENT_ID');
  const iosBundle = String.fromEnvironment('FIREBASE_IOS_BUNDLE_ID');
  if ([key, app, project, sender].any((v) => v.isEmpty)) return null;
  await Firebase.initializeApp(options: FirebaseOptions(
    apiKey: key, appId: app, projectId: project, messagingSenderId: sender,
    authDomain: kIsWeb ? '$project.firebaseapp.com' : null,
    iosClientId: iosClient.isEmpty ? null : iosClient,
    iosBundleId: iosBundle.isEmpty ? null : iosBundle,
  ));
  return FirebaseAuth.instance;
}

enum BrokerIdentityState { signedOut, registrationRequired, onboarding, approved, locked }

final class BrokerIdentity extends ChangeNotifier {
  BrokerIdentity(this.auth,this.origin);
  final FirebaseAuth auth;
  final String origin;
  static const _storage=FlutterSecureStorage();
  static const _marker='deal_broker.firebase.logout_pending';
  late final _logout=LogoutRecovery(
    readMarker:()async=>await _storage.read(key:_marker)!=null,
    writeMarker:()=>_storage.write(key:_marker,value:'1'),
    clearMarker:()=>_storage.delete(key:_marker),
    signOutProvider:auth.signOut,currentIdentity:()=>auth.currentUser?.uid);
  StreamSubscription<User?>? _subscription;
  SessionLease? _lease;
  BrokerApiClient? _api;
  BrokerApiClient? get api=>_api;
  BrokerIdentityState state=BrokerIdentityState.locked;
  int _generation=0;
  int get generation=>_generation;
  bool _disposed=false,_busy=false,_started=false,_logoutBlocked=false;
  bool get busy=>_busy;
  void _clear(){
    _generation++;
    _lease?.revoke();_api?.invalidate();_lease=null;_api=null;
  }
  void _set(BrokerIdentityState next){
    if(_disposed)return;
    state=next;notifyListeners();
  }
  void _notify(){if(!_disposed)notifyListeners();}
  Future<void> start()async{
    if(_disposed||_started)return;
    _started=true;
    try{await _logout.recoverIfPending();}
    catch(_){_logoutBlocked=true;_set(BrokerIdentityState.locked);return;}
    if(_disposed)return;
    _subscribe();
  }
  void _subscribe(){
    if(_disposed||_subscription!=null)return;
    _subscription=auth.authStateChanges().listen((user){
      if(!_logoutBlocked&&!_logout.pending&&!_busy)unawaited(_bind(user));
    },onError:(Object _){_clear();_set(BrokerIdentityState.locked);});
  }
  Future<void> signIn()async{
    if(_busy||_disposed||_logoutBlocked||state!=BrokerIdentityState.signedOut)return;
    _busy=true;_notify();
    try{
      await _logout.recoverIfPending();
      final provider=GoogleAuthProvider();
      if(kIsWeb){await auth.signInWithPopup(provider);}else{await auth.signInWithProvider(provider);}
      await _bind(auth.currentUser);
    }finally{_busy=false;_notify();}
  }
  Future<void> _bind(User? user)async{
    _clear();
    if(_disposed)return;
    if(_logout.pending||_logoutBlocked){_set(BrokerIdentityState.locked);return;}
    if(user==null){_set(BrokerIdentityState.signedOut);return;}
    final generation=_generation;
    _set(BrokerIdentityState.locked);
    bool current()=>!_disposed&&!_logout.pending&&!_logoutBlocked&&_generation==generation&&auth.currentUser?.uid==user.uid;
    final lease=SessionLease(()async{
      if(!current())throw StateError('Session changed');
      final token=await user.getIdToken(true);
      if(!current()||token==null||token.isEmpty)throw StateError('Session changed');
      return token;
    },isIdentityCurrent:current);
    _lease=lease;
    try{
      final client=BrokerApiClient(origin,lease,http.Client(),onUnauthorized:(){
        if(current()){_clear();_set(BrokerIdentityState.locked);}
      });
      _api=client;
      await _resolve(client,generation);
    }catch(_){if(!_disposed&&_generation==generation){_clear();_set(BrokerIdentityState.locked);}}
  }
  Future<void> _resolve(BrokerApiClient client,int generation)async{
    final result=await resolveAccountAccess(client);
    if(_disposed||_generation!=generation)return;
    if(!client.session.isCurrent){_clear();_set(BrokerIdentityState.locked);return;}
    _set(switch(result){
      AccountAccess.registrationRequired=>BrokerIdentityState.registrationRequired,
      AccountAccess.onboarding=>BrokerIdentityState.onboarding,
      AccountAccess.approved=>BrokerIdentityState.approved,
      AccountAccess.locked=>BrokerIdentityState.locked,
    });
  }
  Future<void> register(String firstName,String displayName)async{
    final client=_api,generation=_generation;
    if(_busy||state!=BrokerIdentityState.registrationRequired||client==null)throw StateError('Registration unavailable');
    final first=firstName.trim(),display=displayName.trim();
    if(first.isEmpty||first.length>100||display.isEmpty||display.length>200)throw const FormatException('Invalid name');
    _busy=true;_notify();
    try{
      final eligibility=await client.get('/api/v1/auth/registration-eligibility');
      if(_generation!=generation)throw StateError('Session changed');
      if(eligibility['eligible']==true)await client.post('/api/v1/auth/register',{'firstName':first,'displayName':display});
      if(_generation!=generation)throw StateError('Session changed');
      await _resolve(client,generation);
    }finally{_busy=false;_notify();}
  }
  Future<void> refresh()async{
    if(_busy||_disposed)return;
    _busy=true;_notify();
    try{
      await _logout.recoverIfPending();
      _logoutBlocked=false;
      _subscribe();
      await _bind(auth.currentUser);
    }catch(_){_logoutBlocked=true;_clear();_set(BrokerIdentityState.locked);}
    finally{_busy=false;_notify();}
  }
  Future<void> signOut()async{
    if(_busy||_disposed)return;
    _busy=true;_logoutBlocked=true;_clear();_set(BrokerIdentityState.locked);
    try{
      await _logout.signOut();
      _logoutBlocked=false;_set(BrokerIdentityState.signedOut);
    }finally{_busy=false;_notify();}
  }
  @override void dispose(){_disposed=true;_clear();unawaited(_subscription?.cancel());super.dispose();}
}
