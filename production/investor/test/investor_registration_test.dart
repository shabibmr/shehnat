import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_investor/features/authentication/domain/repositories/session_repository.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_event.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_state.dart';
import 'google_auth_bloc_test.dart' show FakeGoogleRepository;

class RegistrationRepo extends FakeGoogleRepository implements InvestorRegistrationRepository {
  int calls = 0;
  final started = Completer<void>();
  final result = Completer<SessionAccount>();
  @override
  Future<SessionAccount> registerInvestor({required String providerUid, required String firstName, required String displayName}) {
    calls++;
    expect(providerUid, 'google-user');
    expect(firstName, 'Ada');
    expect(displayName, 'Ada A');
    if (!started.isCompleted) started.complete();
    return result.future;
  }
}

Future<AuthBloc> ready(RegistrationRepo repo) async {
  repo.failure = const RegistrationRequired('google-user');
  final bloc = AuthBloc(repo);
  final state = bloc.stream.firstWhere((s) => s is AuthRegistrationRequired);
  bloc.add(const AuthGoogleRequested());
  await state;
  return bloc;
}
const submit = AuthRegistrationSubmitted(firstName: ' Ada ', displayName: 'Ada A');
const account = SessionAccount(accountId: 'customer', credential: 'token', providerUid: 'google-user');

void main() {
  test('duplicate queued registration is suppressed even on ambiguous failure', () async {
    final repo = RegistrationRepo();
    final bloc = await ready(repo);
    final failed = bloc.stream.firstWhere((s) => s is AuthRegistrationRequired && s.error != null);
    bloc.add(submit);
    bloc.add(submit);
    await repo.started.future;
    repo.result.completeError(StateError('network'));
    await failed;
    await bloc.close();
    expect(repo.calls, 1);
    await repo.changes.close();
  });
  test('identity switch during registration cannot authenticate old account', () async {
    final repo = RegistrationRepo();
    final bloc = await ready(repo);
    final signedOut = bloc.stream.firstWhere((s) => s is AuthSignedOut);
    bloc.add(submit);
    await repo.started.future;
    repo.uid = 'different';
    repo.changes.add(repo.uid);
    repo.result.complete(account);
    await signedOut;
    await bloc.close();
    expect(bloc.state, isA<AuthSignedOut>());
    await repo.changes.close();
  });
  test('invalid names do not invoke backend registration', () async {
    final repo = RegistrationRepo();
    final bloc = await ready(repo);
    final failed = bloc.stream.firstWhere((s) => s is AuthRegistrationRequired && s.error != null);
    bloc.add(const AuthRegistrationSubmitted(firstName: ' ', displayName: 'Ada'));
    await failed;
    await bloc.close();
    expect(repo.calls, 0);
    await repo.changes.close();
  });
  test('verified response authenticates only the matching identity', () async {
    final repo = RegistrationRepo();
    final bloc = await ready(repo);
    final authenticated = bloc.stream.firstWhere((s) => s is AuthAuthenticated);
    bloc.add(submit);
    await repo.started.future;
    repo.result.complete(account);
    expect((await authenticated as AuthAuthenticated).account, same(account));
    await bloc.close();
    await repo.changes.close();
  });
}
