import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shehnat_investor/config.dart';
import 'package:shehnat_investor/features/authentication/data/repositories/api_session_repository.dart';
import 'package:shehnat_investor/features/authentication/domain/repositories/session_repository.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_event.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_state.dart';
import 'package:shehnat_investor/session/token_store.dart';

final tokenStoreProvider = Provider<TokenStore>((ref) => SecureTokenStore());

final sessionRepositoryProvider = Provider<SessionRepository>((ref) =>
    ApiSessionRepository(baseUrl: apiBaseUrl, tokenStore: ref.watch(tokenStoreProvider)));

final authBlocProvider = Provider<AuthBloc>((ref) {
  final bloc = AuthBloc(ref.watch(sessionRepositoryProvider));
  ref.onDispose(() => unawaited(bloc.close()));
  return bloc;
});

// Temporary compatibility projection for existing Riverpod feature consumers.
// AuthBloc is the sole authority for the authenticated session.
final sessionProvider = NotifierProvider<SessionController, Session>(
  SessionController.new,
);

class Session {
  const Session({
    required this.token,
    required this.restoring,
    required this.equityPreview,
  });

  const Session.signedOut({this.restoring = false})
    : token = null,
      equityPreview = false;

  const Session.signedIn(this.token, {this.equityPreview = false})
    : restoring = false;

  final String? token;
  final bool restoring;
  final bool equityPreview;

  bool get signedIn => token != null && token!.isNotEmpty;
  bool get equityAccess => signedIn && equityPreview;
}

class SessionController extends Notifier<Session> {
  @override
  Session build() {
    final bloc = ref.watch(authBlocProvider);
    final subscription = bloc.stream.listen((value) {
      state = _project(value);
    });
    ref.onDispose(() => unawaited(subscription.cancel()));
    if (bloc.state is AuthInitial) {
      bloc.add(const AuthRestoreRequested());
    }
    return _project(bloc.state);
  }

  Session _project(AuthState value) => switch (value) {
    AuthAuthenticated(:final account) when account.credential.isNotEmpty =>
      Session.signedIn(account.credential),
    AuthInitial() || AuthLoading() => const Session.signedOut(restoring: true),
    _ => const Session.signedOut(),
  };

  Future<void> signIn(String token) async {
    final bloc = ref.read(authBlocProvider);
    final result = bloc.stream.firstWhere(
      (value) => value is AuthAuthenticated || value is AuthFailure,
    );
    bloc.add(AuthCredentialSubmitted(token));
    if (await result is AuthFailure) {
      throw StateError('Session validation failed');
    }
  }

  Future<void> signOut() async {
    final bloc = ref.read(authBlocProvider);
    final result = bloc.stream.firstWhere(
      (value) => value is AuthSignedOut || value is AuthFailure,
    );
    bloc.add(const AuthSignOutRequested());
    await result;
  }

  void setEquityPreview(bool value) {
    if (!kDebugMode || !state.signedIn) return;
    state = Session.signedIn(state.token, equityPreview: value);
  }
}
