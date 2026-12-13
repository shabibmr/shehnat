import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/data/api_client.dart';
import '../data/bank_account_repository.dart';

enum BankNotice { none, submitted, removed, moreFailed, addFailed, removeFailed }

class BankAccountsState {
  const BankAccountsState({this.snapshot, this.busy = true, this.notice = BankNotice.none, this.code});
  /// Null while loading for the first time, or when loading failed.
  final BankAccountsSnapshot? snapshot;
  final bool busy;
  final BankNotice notice;
  /// Server error code behind a failed command.
  final String? code;
}

class BankAccountsCubit extends Cubit<BankAccountsState> {
  BankAccountsCubit(this.repository) : super(const BankAccountsState());
  final BankAccountRepository repository;

  void _emit(BankAccountsState next) {
    if (!isClosed) emit(next);
  }

  Future<void> load({BankNotice notice = BankNotice.none, String? code}) async {
    _emit(const BankAccountsState());
    try {
      final snapshot = await repository.load();
      if (!repository.isCurrent) throw StateError('Session changed');
      _emit(BankAccountsState(snapshot: snapshot, busy: false, notice: notice, code: code));
    } catch (_) {
      _emit(const BankAccountsState(busy: false));
    }
  }

  Future<void> more() async {
    final current = state.snapshot, after = current?.nextCursor;
    if (current == null || after == null || state.busy) return;
    _emit(BankAccountsState(snapshot: current));
    try {
      final (accounts, next) = await repository.page(after);
      if (!repository.isCurrent) throw StateError('Session changed');
      _emit(BankAccountsState(
        snapshot: BankAccountsSnapshot([...current.accounts, ...accounts], next, current.countries),
        busy: false,
      ));
    } catch (_) {
      _emit(BankAccountsState(snapshot: current, busy: false, notice: BankNotice.moreFailed));
    }
  }

  Future<bool> add(NewBankAccount account) async {
    final current = state.snapshot;
    if (current == null || state.busy) return false;
    _emit(BankAccountsState(snapshot: current));
    try {
      await repository.add(account);
    } catch (error) {
      // Keep the form on screen so the details can be corrected.
      _emit(BankAccountsState(snapshot: current, busy: false, notice: BankNotice.addFailed,
        code: error is ApiFailure ? error.code : null));
      return false;
    }
    await load(notice: BankNotice.submitted);
    return true;
  }

  Future<void> remove(BankAccount account) async {
    final current = state.snapshot;
    if (current == null || state.busy) return;
    _emit(BankAccountsState(snapshot: current));
    try {
      await repository.remove(account);
      await load(notice: BankNotice.removed);
    } catch (error) {
      await load(notice: BankNotice.removeFailed, code: error is ApiFailure ? error.code : null);
    }
  }
}
