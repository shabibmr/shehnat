import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shehnat_investor/session/token_store.dart';
import 'session_event.dart';
import 'session_state.dart';

class SessionBloc extends Bloc<SessionEvent, Session> {
  SessionBloc(this._store) : super(const Session.signedOut(restoring: true)) {
    on<SessionEvent>(_handle, transformer: (events, mapper) => events.asyncExpand(mapper));
    add(const SessionRestoreRequested());
  }

  final TokenStore _store;

  Future<void> _handle(SessionEvent event, Emitter<Session> emit) async {
    switch (event) {
      case SessionRestoreRequested():
        try {
          final token = kDebugMode ? await _store.read() : null;
          emit(token == null || token.isEmpty
              ? const Session.signedOut()
              : Session.signedIn(token));
        } catch (_) {
          emit(const SessionFailure());
        }
      case SessionDebugSignInRequested(:final token):
        if (!kDebugMode || token.trim().isEmpty) return;
        try {
          await _store.write(token.trim());
          emit(Session.signedIn(token.trim()));
        } catch (_) {
          emit(const SessionFailure());
        }
      case SessionSignOutRequested():
        emit(const Session.signedOut());
        try {
          await _store.write(null);
        } catch (_) {
          emit(const SessionFailure());
        }
      case SessionEquityPreviewChanged(:final enabled):
        final token = state.token;
        if (kDebugMode && token != null) {
          emit(Session.signedIn(token, equityPreview: enabled));
        }
    }
  }
}
