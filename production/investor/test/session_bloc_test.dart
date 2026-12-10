import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_investor/session/session.dart';
import 'package:shehnat_investor/session/token_store.dart';

void main() {
  blocTest<SessionBloc, Session>(
    'restores signed out and accepts debug token',
    build: () => SessionBloc(MemoryTokenStore()),
    act: (bloc) => bloc.add(const SessionDebugSignInRequested(' test ')),
    expect: () => [
      isA<SessionSignedOut>().having((s) => s.restoring, 'restoring', false),
      isA<SessionSignedIn>().having((s) => s.token, 'token', 'test'),
    ],
  );
  blocTest<SessionBloc, Session>(
    'sign out clears stored token',
    build: () => SessionBloc(MemoryTokenStore()..value = 'test'),
    act: (bloc) => bloc.add(const SessionSignOutRequested()),
    expect: () => [isA<SessionSignedIn>(), isA<SessionSignedOut>()],
  );
}
