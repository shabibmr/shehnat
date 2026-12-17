import 'package:flutter_bloc/flutter_bloc.dart';
import '../../domain/account_access.dart';
import '../../domain/account_session.dart';
import 'account_entry_event.dart';
import 'account_entry_state.dart';

/// Google sign-in and shared account creation (DBR-009/010). Serialized: a
/// second request while one is in flight is ignored, never replayed.
final class AccountEntryBloc extends Bloc<AccountEntryEvent, AccountEntryState> {
  AccountEntryBloc(AccountSessionActions actions)
      : _signIn = SignInWithGoogle(actions), _create = CreateBrokerAccount(actions),
        super(const AccountEntryState()) {
    on<AccountEntryGoogleRequested>(_google);
    on<AccountEntryCreateRequested>(_createAccount);
  }
  final SignInWithGoogle _signIn;
  final CreateBrokerAccount _create;

  Future<void> _google(AccountEntryGoogleRequested event, Emitter<AccountEntryState> emit) async {
    if (state.submitting) return;
    emit(const AccountEntryState(status: AccountEntryStatus.submitting));
    try {
      final outcome = await _signIn();
      if (emit.isDone) return;
      emit(AccountEntryState(status: outcome == SignInOutcome.cancelled
          ? AccountEntryStatus.cancelled : AccountEntryStatus.idle));
    } catch (_) {
      if (!emit.isDone) emit(const AccountEntryState(status: AccountEntryStatus.failed));
    }
  }

  Future<void> _createAccount(AccountEntryCreateRequested event, Emitter<AccountEntryState> emit) async {
    if (state.submitting) return;
    final error = validateAccountName(event.firstName, event.displayName);
    if (error != null) {
      emit(AccountEntryState(nameError: error));
      return;
    }
    emit(const AccountEntryState(status: AccountEntryStatus.submitting));
    try {
      await _create(event.firstName, event.displayName);
      if (!emit.isDone) emit(const AccountEntryState());
    } catch (_) {
      if (!emit.isDone) emit(const AccountEntryState(status: AccountEntryStatus.failed));
    }
  }
}
