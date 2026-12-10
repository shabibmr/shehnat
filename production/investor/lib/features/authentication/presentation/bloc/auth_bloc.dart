import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/repositories/session_repository.dart';
import 'auth_event.dart';
import 'auth_state.dart';

/// Handles session events sequentially so restore cannot race with sign-out.
final class AuthBloc extends Bloc<AuthEvent, AuthState> {
  AuthBloc(this._repository) : super(const AuthInitial()) {
    on<AuthEvent>(
      _handle,
      transformer: (events, mapper) => events.asyncExpand(mapper),
    );
    final repository = _repository;
    if (repository is ObservableGoogleSessionRepository) {
      _identitySubscription = repository.identityChanges.listen((uid) {
        if (!isClosed) add(AuthIdentityChanged(uid));
      });
    }
  }

  StreamSubscription<String?>? _identitySubscription;

  @override
  Future<void> close() async {
    await _identitySubscription?.cancel();
    await super.close();
  }

  final SessionRepository _repository;
  bool _registrationQueued = false;

  @override
  void add(AuthEvent event) {
    // Suppress repeated clicks while a registration command is queued or running.
    if (event is AuthRegistrationSubmitted) {
      if (_registrationQueued || state is! AuthRegistrationRequired) return;
      _registrationQueued = true;
    }
    super.add(event);
  }

  void _publishAccount(SessionAccount account, Emitter<AuthState> emit) {
    final repository = _repository;
    if (repository is ObservableGoogleSessionRepository &&
        (account.providerUid == null || repository.currentIdentity != account.providerUid)) {
      emit(const AuthSignedOut());
      return;
    }
    emit(AuthAuthenticated(account));
  }

  Future<void> _handle(AuthEvent event, Emitter<AuthState> emit) async {
    if (event is AuthSessionRevoked) {
      final current = state;
      if (current is AuthAuthenticated && identical(current.account, event.account)) {
        emit(const AuthSignedOut());
        final repository=_repository;
        if(repository is ObservableGoogleSessionRepository && repository.currentIdentity!=event.account.providerUid) return;
        try { await _repository.signOut(); } catch (_) {
          // Keep protected routes closed even if provider cleanup fails.
        }
      }
      return;
    }
    if (event is AuthEquityPreviewChanged) {
      final current = state;
      if (kDebugMode && current is AuthAuthenticated) {
        emit(AuthAuthenticated(current.account, equityPreview: event.enabled));
      }
      return;
    }
    if (event is AuthIdentityChanged) {
      final repository = _repository;
      if (repository is! ObservableGoogleSessionRepository) return;
      final current = state;
      final expected = switch (current) {
        AuthAuthenticated(:final account) => account.providerUid,
        AuthRegistrationRequired(:final providerUid) => providerUid,
        _ => null,
      };
      if (expected != null && repository.currentIdentity != expected) {
        emit(const AuthSignedOut());
      }
      return;
    }
    if (event is AuthRegistrationSubmitted) {
      try {
      final current = state;
      final repository = _repository;
      if (current is! AuthRegistrationRequired || repository is! InvestorRegistrationRepository) return;
      if (repository.currentIdentity != current.providerUid) {
        emit(const AuthSignedOut());
        return;
      }
      final first = event.firstName.trim();
      final display = event.displayName.trim();
      if (first.isEmpty || first.length > 100 || display.isEmpty || display.length > 200) {
        emit(AuthRegistrationRequired(current.providerUid, error: 'Enter valid names.'));
        return;
      }
      emit(AuthRegistrationRequired(current.providerUid, submitting: true));
      try {
        final account = await repository.registerInvestor(providerUid: current.providerUid, firstName: first, displayName: display);
        if (repository.currentIdentity != current.providerUid || account.providerUid != current.providerUid) {
          emit(const AuthSignedOut());
          return;
        }
        emit(AuthAuthenticated(account));
      } on SessionRevoked {
        emit(const AuthSignedOut());
      } catch (_) {
        if (repository.currentIdentity != current.providerUid) {
          emit(const AuthSignedOut());
        } else {
          emit(AuthRegistrationRequired(current.providerUid, error: 'Registration could not be confirmed. Please retry or sign in again.'));
        }
      }
      return;
      } finally { _registrationQueued = false; }
    }
    emit(const AuthLoading());
    try {
      switch (event) {
        case AuthRestoreRequested():
          final account = await _repository.restore();
          if (account == null) {
            emit(const AuthSignedOut());
          } else {
            _publishAccount(account, emit);
          }
        case AuthCredentialSubmitted(:final credential):
          if (credential.trim().isEmpty) {
            emit(const AuthFailure('Sign-in credential is missing.'));
            return;
          }
          final account = await _repository.authenticate(credential);
          _publishAccount(account,emit);
        case AuthGoogleRequested():
          final repository = _repository;
          if (repository is! GoogleSessionRepository) {
            emit(const AuthFailure('Google sign-in is not configured.'));
            return;
          }
          _publishAccount(await repository.signInWithGoogle(),emit);
        case AuthRegistrationSubmitted():
          return;
        case AuthSessionRevoked():
          return;
        case AuthIdentityChanged():
          return;
        case AuthEquityPreviewChanged():
          return;
        case AuthSignOutRequested():
          await _repository.signOut();
          emit(const AuthSignedOut());
      }
    } on SessionRevoked {
      emit(const AuthSignedOut());
      // A provider may have switched while an old credential was checked.
      // Do not sign out a different provider identity on a stale exception.
      if(_repository is! ObservableGoogleSessionRepository) {
        try { await _repository.signOut(); } catch (_) {}
      }
    } on GoogleSignInCancelled {
      emit(const AuthSignedOut());
    } on RegistrationRequired catch (registration) {
      final repository = _repository;
      if (repository is ObservableGoogleSessionRepository && repository.currentIdentity != registration.providerUid) {
        emit(const AuthSignedOut());
      } else {
        emit(AuthRegistrationRequired(registration.providerUid));
      }
    } catch (_) {
      // Never expose credentials or raw provider exceptions to the UI.
      emit(const AuthFailure('Unable to complete the session operation.'));
    }
  }
}
