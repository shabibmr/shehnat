import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_investor/features/authentication/domain/repositories/session_repository.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_event.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_state.dart';
import 'package:shehnat_investor/session/session.dart';
import 'package:shehnat_investor/router/app_router.dart';

class FakeGoogleRepository implements ObservableGoogleSessionRepository {
  final changes = StreamController<String?>.broadcast();
  String? uid = 'google-user';
  Object? failure;
  bool failLogout = false;
  int restores = 0;
  int logouts = 0;
  Completer<SessionAccount>? pending;
  @override
  String? get currentIdentity => uid;
  @override
  Stream<String?> get identityChanges => changes.stream;
  @override
  Future<SessionAccount?> restore() async {
    restores++;
    return uid == null ? null : signInWithGoogle();
  }
  @override
  Future<SessionAccount> signInWithGoogle() async {
    if (failure != null) throw failure!;
    if (pending != null) return pending!.future;
    return SessionAccount(accountId: 'customer', credential: 'token', providerUid: uid);
  }
  @override
  Future<SessionAccount> authenticate(String credential) => throw UnsupportedError('Google only');
  @override
  Future<String> freshCredential(SessionAccount account) async => 'fresh-token';
  @override
  Future<void> signOut() async {
    logouts++;
    if (failLogout) throw StateError('provider unavailable');
    uid = null; changes.add(null);
  }
}

void main() {
  test('definitive rejection fences immediately and suppresses earlier queued restore', () async {
    final repo = FakeGoogleRepository();
    final bloc = AuthBloc(repo);
    final authenticated = bloc.stream.firstWhere((s) => s is AuthAuthenticated);
    bloc.add(const AuthGoogleRequested());
    final state = await authenticated as AuthAuthenticated;
    expect(bloc.isCurrentSession(state.account), isTrue);
    final signedOut = bloc.stream.firstWhere((s) => s is AuthSignedOut);
    bloc.add(const AuthRestoreRequested());
    bloc.add(AuthSessionRevoked(state.account));
    expect(bloc.isCurrentSession(state.account), isFalse);
    bloc.add(AuthSessionRevoked(state.account));
    await signedOut;
    await bloc.close();
    expect(repo.restores, 0);
    expect(repo.logouts, 1);
    await repo.changes.close();
  });

  test('old-account rejection cannot immediately fence current account', () async {
    final repo = FakeGoogleRepository();
    final bloc = AuthBloc(repo);
    final authenticated = bloc.stream.firstWhere((s) => s is AuthAuthenticated);
    bloc.add(const AuthGoogleRequested());
    final state = await authenticated as AuthAuthenticated;
    bloc.add(const AuthSessionRevoked(SessionAccount(accountId: 'customer', credential: 'old')));
    expect(bloc.isCurrentSession(state.account), isTrue);
    await bloc.close();
    expect(repo.logouts, 0);
    await repo.changes.close();
  });

  test('logout immediately fences an authenticated session before the event handler runs', () async {
    final repo = FakeGoogleRepository();
    final bloc = AuthBloc(repo);
    final authenticated = bloc.stream.firstWhere((s) => s is AuthAuthenticated);
    bloc.add(const AuthGoogleRequested());
    final state = await authenticated as AuthAuthenticated;
    expect(bloc.isCurrentSession(state.account), isTrue);
    final signedOut = bloc.stream.firstWhere((s) => s is AuthSignedOut);
    bloc.add(const AuthSignOutRequested());
    expect(bloc.isCurrentSession(state.account), isFalse);
    await signedOut;
    await bloc.close();
    expect(repo.logouts, 1);
    await repo.changes.close();
  });

  test('queued logout suppresses delayed login publication and earlier queued restore', () async {
    final repo = FakeGoogleRepository()..pending = Completer<SessionAccount>();
    final bloc = AuthBloc(repo);
    final states = <AuthState>[];
    final subscription = bloc.stream.listen(states.add);
    final loading = bloc.stream.firstWhere((s) => s is AuthLoading);
    bloc.add(const AuthGoogleRequested());
    await loading;
    bloc.add(const AuthRestoreRequested());
    bloc.add(const AuthSignOutRequested());
    final cleaned = bloc.stream.firstWhere((s) => s is AuthSignedOut && repo.logouts == 1);
    repo.pending!.complete(const SessionAccount(accountId: 'customer', credential: 'token', providerUid: 'google-user'));
    await cleaned;
    await bloc.close();
    expect(states.whereType<AuthAuthenticated>(), isEmpty);
    expect(repo.restores, 0);
    expect(repo.logouts, 1);
    expect(bloc.state, isA<AuthSignedOut>());
    await subscription.cancel();
    await repo.changes.close();
  });

  test('failed logout blocks restore until provider cleanup succeeds', () async {
    final repo=FakeGoogleRepository()..failLogout=true;
    final bloc=AuthBloc(repo);
    final signed=bloc.stream.firstWhere((s)=>s is AuthAuthenticated);
    bloc.add(const AuthGoogleRequested());
    await signed;
    final failed=bloc.stream.firstWhere((s)=>s is AuthFailure);
    bloc.add(const AuthSignOutRequested());
    expect((await failed as AuthFailure).logoutPending,isTrue);
    expect(sessionFromAuth(bloc.state).signedIn,isFalse);
    final again=bloc.stream.firstWhere((s)=>s is AuthFailure);
    bloc.add(const AuthRestoreRequested());
    await again;
    expect(repo.restores,0);
    expect(repo.logouts,2);
    repo.failLogout=false;
    final cleared=bloc.stream.firstWhere((s)=>s is AuthSignedOut);
    bloc.add(const AuthSignOutRequested());
    await cleared;
    expect(repo.uid,isNull);
    await bloc.close();await repo.changes.close();
  });
  test('A-B-A changes invalidate a delayed login even with matching final UID', () async {
    final repo=FakeGoogleRepository()..pending=Completer<SessionAccount>();
    final bloc=AuthBloc(repo);
    final loading=bloc.stream.firstWhere((s)=>s is AuthLoading);
    final done=bloc.stream.firstWhere((s)=>s is AuthSignedOut);
    bloc.add(const AuthGoogleRequested());await loading;
    repo.uid='B';repo.changes.add('B');
    repo.uid='google-user';repo.changes.add(repo.uid);
    await Future<void>.delayed(Duration.zero);
    repo.pending!.complete(const SessionAccount(accountId:'customer',credential:'token',providerUid:'google-user'));
    await done;
    expect(sessionFromAuth(bloc.state).signedIn,isFalse);
    await bloc.close();await repo.changes.close();
  });
  test('late Google result cannot authenticate a replaced provider identity', () async {
    final repo = FakeGoogleRepository()..pending = Completer<SessionAccount>();
    final bloc = AuthBloc(repo);
    final states = <AuthState>[];
    final sub = bloc.stream.listen(states.add);
    final loading = bloc.stream.firstWhere((s) => s is AuthLoading);
    final done = bloc.stream.firstWhere((s) => s is AuthSignedOut);
    bloc.add(const AuthGoogleRequested());
    await loading;
    repo.uid = 'new-user';
    repo.changes.add(repo.uid);
    repo.pending!.complete(const SessionAccount(accountId:'old',credential:'old',providerUid:'google-user'));
    await done;
    await bloc.close();
    await sub.cancel();
    await repo.changes.close();
    expect(states.whereType<AuthAuthenticated>(), isEmpty);
  });
  test('Google cancellation is not an authentication failure', () async {
    final repo = FakeGoogleRepository()..failure = const GoogleSignInCancelled();
    final bloc = AuthBloc(repo);
    final done = expectLater(bloc.stream, emitsInOrder([isA<AuthLoading>(), isA<AuthSignedOut>()]));
    bloc.add(const AuthGoogleRequested());
    await done;
    await bloc.close();
    await repo.changes.close();
  });
  test('external identity switch clears the authenticated session', () async {
    final repo = FakeGoogleRepository();
    final bloc = AuthBloc(repo);
    final authenticated = bloc.stream.firstWhere((s) => s is AuthAuthenticated);
    bloc.add(const AuthGoogleRequested());
    await authenticated;
    final signedOut = bloc.stream.firstWhere((s) => s is AuthSignedOut);
    repo.uid = 'different-user';
    repo.changes.add(repo.uid);
    await signedOut;
    expect(sessionFromAuth(bloc.state).signedIn, isFalse);
    await bloc.close();
    await repo.changes.close();
  });
  test('registration required cannot access financial routes', () async {
    final repo = FakeGoogleRepository()..failure = const RegistrationRequired('google-user');
    final bloc = AuthBloc(repo);
    final registered = bloc.stream.firstWhere((s) => s is AuthRegistrationRequired);
    bloc.add(const AuthGoogleRequested());
    await registered;
    final session = sessionFromAuth(bloc.state);
    expect(session.signedIn, isFalse);
    expect(redirectFor(session, '/wallet'), '/register');
    expect(redirectFor(session, '/register'), isNull);
    await bloc.close();
    await repo.changes.close();
  });
  test('definitive credential revocation clears the authenticated session', () async {
    final repo = FakeGoogleRepository();
    final bloc = AuthBloc(repo);
    final authenticated = bloc.stream.firstWhere((s) => s is AuthAuthenticated);
    bloc.add(const AuthGoogleRequested());
    final state = await authenticated as AuthAuthenticated;
    final signedOut = bloc.stream.firstWhere((s) => s is AuthSignedOut);
    bloc.add(AuthSessionRevoked(state.account));
    await signedOut;
    await bloc.close();
    expect(repo.uid, isNull);
    await repo.changes.close();
  });
  test('delayed revocation for an old account cannot invalidate a new session', () async {
    final repo = FakeGoogleRepository();
    final bloc = AuthBloc(repo);
    final authenticated = bloc.stream.firstWhere((s) => s is AuthAuthenticated);
    bloc.add(const AuthGoogleRequested());
    final state = await authenticated;
    bloc.add(const AuthSessionRevoked(SessionAccount(accountId: 'customer', credential: 'old')));
    await bloc.close();
    expect(bloc.state, same(state));
    await repo.changes.close();
  });
}
