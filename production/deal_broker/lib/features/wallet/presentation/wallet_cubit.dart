import 'package:flutter_bloc/flutter_bloc.dart';
import '../data/wallet_repository.dart';

enum WalletNotice { none, requested, refused, unresolved, moreFailed, unavailable }

enum WalletList { banks, withdrawals, entries, topUps }

class WalletState {
  const WalletState({this.snapshot, this.pending, this.busy = true, this.notice = WalletNotice.none});
  /// Null while loading for the first time, or when loading failed.
  final WalletSnapshot? snapshot;
  /// A request whose result is not yet known.
  final PendingWithdrawal? pending;
  final bool busy;
  final WalletNotice notice;
}

class WalletCubit extends Cubit<WalletState> {
  WalletCubit(this.repository) : super(const WalletState());
  final WalletRepository repository;

  void _emit(WalletState next) {
    if (!isClosed) emit(next);
  }

  Future<void> load({WalletNotice notice = WalletNotice.none}) async {
    _emit(const WalletState());
    PendingWithdrawal? pending;
    var readable = true;
    try {
      pending = await repository.pending();
    } catch (_) {
      // Without the saved request it is unsafe to start another.
      readable = false;
    }
    try {
      final snapshot = await repository.load();
      if (!repository.isCurrent) throw StateError('Session changed');
      _emit(WalletState(snapshot: snapshot, pending: pending, busy: false,
        notice: readable ? notice : WalletNotice.unavailable));
    } catch (_) {
      _emit(const WalletState(busy: false));
    }
  }

  Future<void> more(WalletList list) async {
    final current = state.snapshot;
    if (current == null || state.busy) return;
    final before = state;
    _emit(WalletState(snapshot: current, pending: before.pending, notice: before.notice));
    try {
      final next = switch (list) {
        WalletList.banks => current.copyWith(
          banks: current.banks.append(await repository.banks(current.banks.next))),
        WalletList.withdrawals => current.copyWith(
          withdrawals: current.withdrawals.append(await repository.withdrawals(int.parse(current.withdrawals.next!)))),
        WalletList.entries => current.copyWith(
          entries: current.entries.append(await repository.entries(current.entries.next))),
        WalletList.topUps => current.copyWith(
          topUps: current.topUps.append(await repository.topUps(current.topUps.next))),
      };
      if (!repository.isCurrent) throw StateError('Session changed');
      _emit(WalletState(snapshot: next, pending: before.pending, busy: false, notice: before.notice));
    } catch (_) {
      _emit(WalletState(snapshot: current, pending: before.pending, busy: false, notice: WalletNotice.moreFailed));
    }
  }

  Future<void> request(PayoutBank bank, BigInt amount) async {
    final current = state.snapshot;
    if (current == null || state.busy || state.pending != null ||
        state.notice == WalletNotice.unavailable || !current.canRequest) {
      return;
    }
    _emit(WalletState(snapshot: current));
    final PendingWithdrawal intent;
    try {
      intent = await repository.prepare(bank, amount);
    } catch (_) {
      await load(notice: WalletNotice.unavailable);
      return;
    }
    await _send(intent, first: true);
  }

  Future<void> retry() async {
    final intent = state.pending;
    if (intent == null || state.busy) return;
    _emit(WalletState(snapshot: state.snapshot, pending: intent));
    await _send(intent, first: false);
  }

  Future<void> _send(PendingWithdrawal intent, {required bool first}) async {
    if (!repository.isCurrent) return;
    try {
      await repository.send(intent, first: first);
      await load(notice: WalletNotice.requested);
    } catch (_) {
      // Reading the store again shows whether the request was discarded or kept.
      PendingWithdrawal? saved = intent;
      try {
        saved = await repository.pending();
      } catch (_) {}
      await load(notice: saved == null ? WalletNotice.refused : WalletNotice.unresolved);
    }
  }
}
