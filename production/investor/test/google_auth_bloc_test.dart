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

class RestoreSequenceRepository extends FakeGoogleRepository {
  final outcomes = <Object?>[];
  int interactiveCalls = 0;
  final restoreStarted = Completer<void>();
  Completer<SessionAccount?>? firstRestore;

  @override
  Future<SessionAccount?> restore() async {
    restores++;
    if (!restoreStarted.isCompleted) restoreStarted.complete();
    if (restores == 1 && firstRestore != null) return firstRestore!.future;
    final outcome = outcomes.removeAt(0);
    if (outcome == null || outcome is SessionAccount) {
      return outcome as SessionAccount?;
    }
    throw outcome;
  }

  @override
  Future<SessionAccount> signInWithGoogle() {
    interactiveCalls++;
    return super.signInWithGoogle();
  }
}

void main() {
  const verified = SessionAccount(
    accountId: 'customer',
    credential: 'token',
    providerUid: 'google-user',
  );

  test('temporary restore failure retries once and publishes only verified account', () async {
    final repo = RestoreSequenceRepository()
      ..outcomes.addAll([const TransientSessionRestoreFailure(), verified]);
    final bloc = AuthBloc(repo);
    final result = expectLater(bloc.stream,
      emitsInOrder([isA<AuthLoading>(), isA<AuthAuthenticated>()]));
    bloc.add(const AuthRestoreRequested());
    await result;
    expect(repo.restores, 2);
    expect(repo.interactiveCalls, 0);
    expect(bloc.isCurrentSession(verified), isTrue);
    await bloc.close();
    await repo.changes.close();
  });

  test('two transient failures settle signed out with no further retry', () async {
    final repo = RestoreSequenceRepository()
      ..outcomes.addAll([
        const TransientSessionRestoreFailure(),
        const TransientSessionRestoreFailure(),
      ]);
    final bloc = AuthBloc(repo);
    final result = expectLater(bloc.stream,
      emitsInOrder([isA<AuthLoading>(), isA<AuthSignedOut>()]));
    bloc.add(const AuthRestoreRequested());
    await result;
    expect(repo.restores, 2);
    expect(repo.interactiveCalls, 0);
    expect(sessionFromAuth(bloc.state).signedIn, isFalse);
    final signedIn = bloc.stream.firstWhere((s) => s is AuthAuthenticated);
    bloc.add(const AuthGoogleRequested());
    await signedIn;
    expect(repo.interactiveCalls, 1);
    await bloc.close();
    await repo.changes.close();
  });

  test('revocation and unknown restore failures never retry', () async {
    for (final failure in [const SessionRevoked(), StateError('denied')]) {
      final repo = RestoreSequenceRepository()..outcomes.add(failure);
      final bloc = AuthBloc(repo);
      final result = expectLater(bloc.stream,
        emitsInOrder([isA<AuthLoading>(), isA<AuthSignedOut>()]));
      bloc.add(const AuthRestoreRequested());
      await result;
      expect(repo.restores, 1);
      expect(repo.interactiveCalls, 0);
      expect(sessionFromAuth(bloc.state).signedIn, isFalse);
      await bloc.close();
      await repo.changes.close();
    }
  });

  test('transient retry preserves verified registration-required outcome', () async {
    final repo = RestoreSequenceRepository()
      ..outcomes.addAll([
        const TransientSessionRestoreFailure(),
        const RegistrationRequired('google-user'),
      ]);
    final bloc = AuthBloc(repo);
    final result = bloc.stream.firstWhere((s) => s is AuthRegistrationRequired);
    bloc.add(const AuthRestoreRequested());
    expect((await result as AuthRegistrationRequired).providerUid, 'google-user');
    expect(repo.restores, 2);
    expect(sessionFromAuth(bloc.state).signedIn, isFalse);
    await bloc.close();
    await repo.changes.close();
  });

  test('queued sign-out suppresses retry after a temporary failure', () async {
    final repo = RestoreSequenceRepository()
      ..firstRestore = Completer<SessionAccount?>();
    final bloc = AuthBloc(repo);
    final states = <AuthState>[];
    final sub = bloc.stream.listen(states.add);
    bloc.add(const AuthRestoreRequested());
    await repo.restoreStarted.future;
    final done = bloc.stream.firstWhere((s) => s is AuthSignedOut && repo.logouts == 1);
    bloc.add(const AuthSignOutRequested());
    repo.firstRestore!.completeError(const TransientSessionRestoreFailure());
    await done;
    await bloc.close();
    expect(repo.restores, 1);
    expect(repo.logouts, 1);
    expect(states.whereType<AuthAuthenticated>(), isEmpty);
    expect(bloc.state, isA<AuthSignedOut>());
    await sub.cancel();
    await repo.changes.close();
  });

  test('A-B-A identity changes suppress retry of stale restore', () async {
    final repo = RestoreSequenceRepository()
      ..firstRestore = Completer<SessionAccount?>();
    final bloc = AuthBloc(repo);
    final result = bloc.stream.firstWhere((s) => s is AuthSignedOut);
    bloc.add(const AuthRestoreRequested());
    await repo.restoreStarted.future;
    repo.uid = 'other';
    repo.changes.add(repo.uid);
    repo.uid = 'google-user';
    repo.changes.add(repo.uid);
    await Future<void>.delayed(Duration.zero);
    repo.firstRestore!.completeError(const TransientSessionRestoreFailure());
    await result;
    expect(repo.restores, 1);
    expect(sessionFromAuth(bloc.state).signedIn, isFalse);
    await bloc.close();
    await repo.changes.close();
  });

  test('persisted logout cleanup failure fences sign-in and restoration', () async {
    final repo = RestoreSequenceRepository()
      ..outcomes.add(const PendingSessionLogoutRecovery())
      ..failLogout = true;
    final bloc = AuthBloc(repo);
    final failed = bloc.stream.firstWhere((s) => s is AuthFailure);
    bloc.add(const AuthRestoreRequested());
    expect((await failed as AuthFailure).logoutPending, isTrue);
    bloc.add(const AuthGoogleRequested());
    final retry = bloc.stream.firstWhere((s) => s is AuthFailure);
    bloc.add(const AuthRestoreRequested());
    expect((await retry as AuthFailure).logoutPending, isTrue);
    expect(repo.restores, 1);
    expect(repo.interactiveCalls, 0);
    expect(sessionFromAuth(bloc.state).signedIn, isFalse);
    repo.failLogout = false;
    final cleaned = bloc.stream.firstWhere((s) => s is AuthSignedOut);
    bloc.add(const AuthSignOutRequested());
    await cleaned;
    expect(repo.uid, isNull);
    await bloc.close();
    await repo.changes.close();
  });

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
