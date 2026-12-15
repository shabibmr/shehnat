import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_investor/features/authentication/domain/repositories/session_repository.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_event.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_state.dart';

class FakeSessionRepository implements SessionRepository {
  SessionAccount? account;
  bool reject = false;

  @override
  Future<SessionAccount?> restore() async => account;

  @override
  Future<SessionAccount> authenticate(String credential) async {
    if (reject) throw StateError('Rejected');
    return account = const SessionAccount(accountId: 'test-account');
  }

  @override
  Future<void> signOut() async {
    account = null;
  }
}

class FakeRegistrationRepository implements InvestorRegistrationRepository {
  final changes = StreamController<String?>.broadcast();
  String? uid = 'provider-a';
  int registrations = 0;
  int googleCalls = 0;
  final googleResult = Completer<SessionAccount>();

  @override
  String? get currentIdentity => uid;

  @override
  Stream<String?> get identityChanges => changes.stream;

  @override
  Future<SessionAccount?> restore() async => throw RegistrationRequired(uid!);

  @override
  Future<SessionAccount> authenticate(String credential) async =>
      throw StateError('Unavailable');

  @override
  Future<String> freshCredential(SessionAccount account) async => 'synthetic';

  @override
  Future<SessionAccount> signInWithGoogle() {
    googleCalls++;
    return googleResult.future;
  }

  @override
  Future<SessionAccount> registerInvestor({
    required String providerUid,
    required String firstName,
    required String displayName,
  }) async {
    registrations++;
    return SessionAccount(accountId: 'registered', providerUid: providerUid);
  }

  @override
  Future<void> signOut() async {
    uid = null;
    changes.add(null);
  }
}

void main() {
  test('registration queued before restore cannot register against the replacement identity', () async {
    final repo = FakeRegistrationRepository();
    final bloc = AuthBloc(repo);
    addTearDown(repo.changes.close);
    final initial = bloc.stream.firstWhere(
      (state) => state is AuthRegistrationRequired,
    );
    bloc.add(const AuthRestoreRequested());
    await initial;
    final restored = bloc.stream.firstWhere(
      (state) => state is AuthRegistrationRequired,
    );
    bloc.add(const AuthRestoreRequested());
    bloc.add(
      const AuthRegistrationSubmitted(
        firstName: 'Old',
        displayName: 'Old Investor',
      ),
    );
    await restored;
    await Future<void>.delayed(Duration.zero);
    expect(repo.registrations, 0);
    final registered = bloc.stream.firstWhere(
      (state) => state is AuthAuthenticated,
    );
    bloc.add(
      const AuthRegistrationSubmitted(
        firstName: 'Current',
        displayName: 'Current Investor',
      ),
    );
    await registered;
    expect(repo.registrations, 1);
    await bloc.close();
  });

  test('duplicate interactive sign-in requests share one provider operation', () async {
    final repo = FakeRegistrationRepository();
    final bloc = AuthBloc(repo);
    addTearDown(repo.changes.close);
    final authenticated = bloc.stream.firstWhere(
      (state) => state is AuthAuthenticated,
    );
    bloc.add(const AuthGoogleRequested());
    bloc.add(const AuthGoogleRequested());
    repo.googleResult.complete(
      const SessionAccount(accountId: 'a', providerUid: 'provider-a'),
    );
    await authenticated;
    await Future<void>.delayed(Duration.zero);
    expect(repo.googleCalls, 1);
    await bloc.close();
  });

  test('restore without account is signed out', () async {
    final bloc = AuthBloc(FakeSessionRepository());
    final expected = expectLater(
      bloc.stream,
      emitsInOrder([isA<AuthLoading>(), isA<AuthSignedOut>()]),
    );
    bloc.add(const AuthRestoreRequested());
    await expected;
    await bloc.close();
  });

  test('authentication followed by logout is sequential', () async {
    final repo = FakeSessionRepository();
    final bloc = AuthBloc(repo);
    final expected = expectLater(
      bloc.stream,
      emitsInOrder([
        isA<AuthLoading>(),
        isA<AuthAuthenticated>(),
        isA<AuthLoading>(),
        isA<AuthSignedOut>(),
      ]),
    );
    final authenticated = bloc.stream.firstWhere(
      (state) => state is AuthAuthenticated,
    );
    bloc.add(const AuthCredentialSubmitted('test-token'));
    await authenticated;
    bloc.add(const AuthSignOutRequested());
    await expected;
    expect(repo.account, isNull);
    await bloc.close();
  });

  test(
    'logout queued before credential processing never publishes authentication',
    () async {
      final repo = FakeSessionRepository();
      final bloc = AuthBloc(repo);
      final expected = expectLater(
        bloc.stream,
        emitsInOrder([isA<AuthLoading>(), isA<AuthSignedOut>(), emitsDone]),
      );
      final signedOut = bloc.stream.firstWhere(
        (state) => state is AuthSignedOut,
      );
      bloc.add(const AuthCredentialSubmitted('test-token'));
      bloc.add(const AuthSignOutRequested());
      await signedOut;
      await bloc.close();
      await expected;
      expect(repo.account, isNull);
    },
  );

  test('rejected credential never authenticates', () async {
    final bloc = AuthBloc(FakeSessionRepository()..reject = true);
    final expected = expectLater(
      bloc.stream,
      emitsInOrder([isA<AuthLoading>(), isA<AuthFailure>()]),
    );
    bloc.add(const AuthCredentialSubmitted('invalid'));
    await expected;
    await bloc.close();
  });
}
