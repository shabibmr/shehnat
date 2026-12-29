import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/repositories/session_repository.dart';
import 'auth_event.dart';
import 'auth_state.dart';

/// Handles session events sequentially so restore cannot race with sign-out.
final class AuthBloc extends Bloc<AuthEvent, AuthState> {
  AuthBloc(this._repository, {this.beforeSignOut}) : super(const AuthInitial()) {
    on<AuthEvent>(
      _handle,
      transformer: (events, mapper) => events.asyncExpand(mapper),
    );
    final repository = _repository;
    if (repository is ObservableGoogleSessionRepository) {
      _observedIdentity = repository.currentIdentity;
      _identitySubscription = repository.identityChanges.listen((uid) {
        if (uid != _observedIdentity) {
          _observedIdentity = uid;
          _identityGeneration++;
        }
        if (!isClosed) add(AuthIdentityChanged(uid));
      });
    }
  }

  StreamSubscription<String?>? _identitySubscription;

  /// Runs while the credential still works. It never blocks sign-out for long.
  final Future<void> Function()? beforeSignOut;

  @override
  Future<void> close() async {
    await _identitySubscription?.cancel();
    await super.close();
  }

  final SessionRepository _repository;
  bool _registrationQueued = false;
  AuthRegistrationRequired? _registrationOrigin;
  int? _registrationGeneration;
  bool _interactiveQueued = false;

  /// Commands started by a tap. Only one may be queued or running at a time.
  static bool _interactive(AuthEvent event) => switch (event) {
    AuthGoogleRequested() ||
    AuthEmailSignInRequested() ||
    AuthEmailRegistrationRequested() ||
    AuthPasswordResetRequested() ||
    AuthEmailConfirmationChecked() ||
    AuthEmailConfirmationResent() => true,
    _ => false,
  };

  void _clearRegistrationIntent() {
    _registrationQueued = false;
    _registrationOrigin = null;
    _registrationGeneration = null;
  }

  bool _logoutPending = false;
  bool _logoutRequested = false;
  SessionAccount? _revocationPending;
  String? _observedIdentity;
  int _identityGeneration = 0;
  int _publishedGeneration = -1;

  bool isCurrentSession(SessionAccount account) =>
      _revocationPending == null && _matchesCurrentSession(account);

  bool _matchesCurrentSession(SessionAccount account) {
    final current = state;
    final repository = _repository;
    return !_logoutRequested && !_logoutPending && current is AuthAuthenticated && identical(current.account, account) &&
      _publishedGeneration == _identityGeneration &&
      (repository is! ObservableGoogleSessionRepository || repository.currentIdentity == account.providerUid);
  }

  bool _validOutcome(String? uid, int generation, {bool allowIdentityChange = false}) {
    if (_logoutRequested || _logoutPending || _revocationPending != null) return false;
    final repository = _repository;
    if (repository is! ObservableGoogleSessionRepository) return true;
    final delta = _identityGeneration - generation;
    return uid != null && repository.currentIdentity == uid &&
      (delta == 0 || (allowIdentityChange && delta == 1 && _observedIdentity == uid));
  }

  Future<void> _finishLogout(Emitter<AuthState> emit) async {
    _logoutPending = true;
    try {
      await _repository.signOut();
      _logoutPending = false;
      emit(const AuthSignedOut());
    } catch (_) {
      emit(AuthFailure(const InvestorStrings().signOutCouldNotBe, logoutPending: true));
    }
  }

  @override
  void add(AuthEvent event) {
    // Fence existing clients and in-flight sign-in outcomes immediately, not
    // only when the sequential event handler eventually reaches logout.
    if (event is AuthSignOutRequested) {
      if (_logoutRequested) return;
      _logoutRequested = true;
    }
    // A definitive rejection retires the exact active account immediately.
    // An old account's rejection must never fence a replacement session.
    if (event is AuthSessionRevoked && _matchesCurrentSession(event.account)) {
      if (identical(_revocationPending, event.account)) return;
      _revocationPending = event.account;
    }
    // A registration command is bound to the identity state that queued it.
    if (isClosed) return;
    if (_interactive(event)) {
      if (_interactiveQueued || _logoutRequested || _logoutPending) return;
      _interactiveQueued = true;
    }
    if (event is AuthRegistrationSubmitted) {
      final origin = state;
      if (_logoutRequested || _logoutPending || _registrationQueued || origin is! AuthRegistrationRequired ||
          !_validOutcome(origin.providerUid, _publishedGeneration)) {
        return;
      }
      _registrationQueued = true;
      _registrationOrigin = origin;
      _registrationGeneration = _identityGeneration;
    }
    super.add(event);
  }

  void _publishAccount(SessionAccount account, Emitter<AuthState> emit, int generation, {bool allowIdentityChange = false}) {
    if (!_validOutcome(account.providerUid, generation, allowIdentityChange: allowIdentityChange)) {
      emit(const AuthSignedOut());
      return;
    }
    _publishedGeneration = _identityGeneration;
    emit(AuthAuthenticated(account));
  }

  /// Retry only read-only verification, once, against the original identity.
  Future<SessionAccount?> _restoreOnceWithRetry(int generation) async {
    try {
      return await _repository.restore();
    } on TransientSessionRestoreFailure {
      if (_logoutRequested ||
          _logoutPending ||
          _revocationPending != null ||
          generation != _identityGeneration) {
        return null;
      }
      return await _repository.restore();
    }
  }

  Future<void> _handle(AuthEvent event, Emitter<AuthState> emit) async {
    try {
      await _handleEvent(event, emit);
    } finally {
      if (_interactive(event)) _interactiveQueued = false;
      if (event is AuthRegistrationSubmitted) _clearRegistrationIntent();
    }
  }

  Future<void> _handleEvent(AuthEvent event, Emitter<AuthState> emit) async {
    final generation = _identityGeneration;
    if (event is AuthSignOutRequested) {
      _logoutRequested = false;
      try {
        await beforeSignOut?.call().timeout(const Duration(seconds: 3));
      } on Object {
        // Sign-out goes ahead regardless.
      }
      emit(const AuthLoading());
      await _finishLogout(emit);
      return;
    }
    if ((_logoutRequested || _revocationPending != null) &&
        event is! AuthIdentityChanged && event is! AuthSessionRevoked) {
      return;
    }
    if (_logoutPending && event is! AuthIdentityChanged && event is! AuthSessionRevoked) {
      // A failed explicit sign-out must never be followed by automatic restore.
      if (event is AuthRestoreRequested) {
        emit(const AuthLoading());
        await _finishLogout(emit);
      }
      return;
    }
    if (event is AuthSessionRevoked) {
      final current = state;
      if (identical(_revocationPending, event.account)) _revocationPending = null;
      if (current is AuthAuthenticated && identical(current.account, event.account)) {
        final cleanupCurrent = _matchesCurrentSession(event.account);
        emit(const AuthSignedOut());
        // A delayed rejection must not sign out a new provider generation,
        // including a replacement session with the same UID.
        if (!cleanupCurrent) return;
        await _finishLogout(emit);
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
        AuthEmailConfirmationRequired(:final providerUid) => providerUid,
        _ => null,
      };
      if (expected != null && (repository.currentIdentity != expected || _publishedGeneration != _identityGeneration)) {
        emit(const AuthSignedOut());
      }
      return;
    }
    if (event is AuthRegistrationSubmitted) {
      final current = state;
      final repository = _repository;
      if (current is! AuthRegistrationRequired || repository is! InvestorRegistrationRepository ||
          !identical(current, _registrationOrigin) || generation != _registrationGeneration) {
        return;
      }
      if (!_validOutcome(current.providerUid, _publishedGeneration)) {
        emit(const AuthSignedOut());
        return;
      }
      final first = event.firstName.trim();
      final display = event.displayName.trim();
      if (first.isEmpty || first.length > 100 || display.isEmpty || display.length > 200) {
        emit(AuthRegistrationRequired(current.providerUid, error: InvestorStrings().enterValidNames));
        return;
      }
      emit(AuthRegistrationRequired(current.providerUid, submitting: true));
      try {
        final account = await repository.registerInvestor(providerUid: current.providerUid, firstName: first, displayName: display);
        if (!_validOutcome(current.providerUid, generation) || account.providerUid != current.providerUid) {
          emit(const AuthSignedOut());
          return;
        }
        _publishAccount(account, emit, generation);
      } on SessionRevoked {
        emit(const AuthSignedOut());
      } catch (_) {
        if (!_validOutcome(current.providerUid, generation)) {
          emit(const AuthSignedOut());
        } else {
          emit(AuthRegistrationRequired(current.providerUid, error: InvestorStrings().registrationCouldNotBeConfirmed));
        }
      }
      return;
    }
    if (event is AuthEmailConfirmationChecked || event is AuthEmailConfirmationResent) {
      await _handleConfirmation(event, emit, generation);
      return;
    }
    emit(const AuthLoading());
    try {
      switch (event) {
        case AuthRestoreRequested():
          final account = await _restoreOnceWithRetry(generation);
          if (account == null) {
            emit(const AuthSignedOut());
          } else {
            _publishAccount(account, emit, generation, allowIdentityChange: true);
          }
        case AuthCredentialSubmitted(:final credential):
          if (credential.trim().isEmpty) {
            emit(AuthFailure(const InvestorStrings().signInCredentialIsMissing));
            return;
          }
          final account = await _repository.authenticate(credential);
          _publishAccount(account,emit,generation);
        case AuthGoogleRequested():
          final repository = _repository;
          if (repository is! GoogleSessionRepository) {
            emit(AuthFailure(const InvestorStrings().googleSignInIsNot));
            return;
          }
          _publishAccount(await repository.signInWithGoogle(),emit,generation,allowIdentityChange:true);
        case AuthEmailSignInRequested(:final email, :final password):
          final repository = _repository;
          if (repository is! EmailSessionRepository) {
            throw const SignInFailure(SignInFailureReason.methodUnavailable);
          }
          _publishAccount(
            await repository.signInWithEmail(email: email.trim(), password: password),
            emit, generation, allowIdentityChange: true);
        case AuthEmailRegistrationRequested(:final email, :final password):
          final repository = _repository;
          if (repository is! EmailSessionRepository) {
            throw const SignInFailure(SignInFailureReason.methodUnavailable);
          }
          await repository.registerWithEmail(email: email.trim(), password: password);
          emit(const AuthSignedOut());
        case AuthPasswordResetRequested(:final email):
          final repository = _repository;
          if (repository is! EmailSessionRepository) {
            throw const SignInFailure(SignInFailureReason.methodUnavailable);
          }
          await repository.sendPasswordReset(email.trim());
          emit(const AuthPasswordResetSent());
        case AuthEmailConfirmationChecked():
          return;
        case AuthEmailConfirmationResent():
          return;
        case AuthRegistrationSubmitted():
          return;
        case AuthSessionRevoked():
          return;
        case AuthIdentityChanged():
          return;
        case AuthEquityPreviewChanged():
          return;
        case AuthSignOutRequested():
          return;
      }
    } on PendingSessionLogoutRecovery {
      // A persisted logout must never be treated as ordinary signed-out
      // entry while its cleanup is unresolved. Preserve the existing fence.
      _logoutPending = true;
      emit(AuthFailure(
        const InvestorStrings().signOutCouldNotBe,
        logoutPending: true,
      ));
    } on SessionRevoked {
      // A tap that ends in a refused login needs an explanation; an automatic
      // restore or a requested sign-out does not.
      emit(_interactive(event) && !_logoutRequested
        ? AuthFailure(const InvestorStrings().signInEnded)
        : const AuthSignedOut());
      // A provider may have switched while an old credential was checked.
      // Do not sign out a different provider identity on a stale exception.
      if(_repository is! ObservableGoogleSessionRepository) {
        try { await _repository.signOut(); } catch (_) {}
      }
    } on GoogleSignInCancelled {
      emit(const AuthSignedOut());
    } on RegistrationRequired catch (registration) {
      _publishRegistration(registration, emit, generation);
    } on EmailConfirmationRequired catch (required) {
      if (!_validOutcome(required.providerUid, generation, allowIdentityChange: true)) {
        emit(const AuthSignedOut());
      } else {
        _publishedGeneration = _identityGeneration;
        emit(AuthEmailConfirmationRequired(required.providerUid, required.email,
          error: required.sendFailed ? const InvestorStrings().confirmationNotSent : null));
      }
    } catch (error) {
      // A failed restore never authenticates or needs a manual retry.
      // Pending logout and verified registration are handled separately.
      if (event is AuthRestoreRequested) {
        emit(const AuthSignedOut());
      } else if (_logoutRequested) {
        emit(const AuthSignedOut());
      } else {
        emit(AuthFailure(_failureMessage(error)));
      }
    }
  }

  void _publishRegistration(RegistrationRequired registration, Emitter<AuthState> emit, int generation) {
    if (!_validOutcome(registration.providerUid, generation, allowIdentityChange: true)) {
      emit(const AuthSignedOut());
      return;
    }
    _publishedGeneration = _identityGeneration;
    emit(AuthRegistrationRequired(registration.providerUid));
  }

  static String _failureMessage(Object error) {
    const copy = InvestorStrings();
    return error is SignInFailure
        ? copy.signInFailure(error.reason.name)
        : copy.unableToCompleteTheSession;
  }

  /// Check and resend keep the confirmation screen and its exact identity.
  Future<void> _handleConfirmation(AuthEvent event, Emitter<AuthState> emit, int generation) async {
    final current = state;
    final repository = _repository;
    if (current is! AuthEmailConfirmationRequired || repository is! EmailSessionRepository) return;
    final uid = current.providerUid;
    if (!_validOutcome(uid, _publishedGeneration)) {
      emit(const AuthSignedOut());
      return;
    }
    const copy = InvestorStrings();
    void show({String? notice, String? error}) => emit(
      _validOutcome(uid, generation)
        ? AuthEmailConfirmationRequired(uid, current.email, notice: notice, error: error)
        : const AuthSignedOut());
    emit(AuthEmailConfirmationRequired(uid, current.email, submitting: true));
    try {
      if (event is AuthEmailConfirmationResent) {
        await repository.resendEmailConfirmation(uid);
        show(notice: copy.confirmationSentAgain);
      } else {
        _publishAccount(await repository.checkEmailConfirmation(uid), emit, generation);
      }
    } on RegistrationRequired catch (registration) {
      _publishRegistration(registration, emit, generation);
    } on EmailConfirmationRequired {
      show(error: copy.emailStillUnconfirmed);
    } on SessionRevoked {
      emit(_logoutRequested ? const AuthSignedOut() : AuthFailure(copy.signInEnded));
    } catch (error) {
      show(error: _failureMessage(error));
    }
  }
}
