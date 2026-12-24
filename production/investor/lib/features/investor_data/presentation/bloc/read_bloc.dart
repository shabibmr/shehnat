import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/authentication/domain/repositories/session_repository.dart';

import 'read_event.dart';
import 'read_state.dart';

/// Read-only feature loader. Latest request wins; obsolete results are ignored.
final class ReadBloc<T> extends Bloc<ReadEvent, ReadState<T>> {
  ReadBloc(this._load, {this.loadMore}) : super(ReadLoading<T>()) {
    on<ReadRequested>(_onRead);
    on<ReadMoreRequested>(_onMore);
  }

  final Future<T> Function(T)? loadMore;

  Future<void> _onMore(ReadMoreRequested event, Emitter<ReadState<T>> emit) async {
    final current = state;
    final load = loadMore;
    if (load == null || current is! ReadReady<T> || current.loadingMore) return;
    final generation = ++_generation;
    emit(ReadReady<T>(current.value, loadingMore: true));
    try {
      final value = await load(current.value);
      if (!emit.isDone && generation == _generation) emit(ReadReady<T>(value));
    } catch (error) {
      if (!emit.isDone && generation == _generation) {
        // A denied or no-longer-owned page must not preserve previously visible financial records.
        if (_invalidatesRead(error)) {
          emit(ReadFailed<T>(error));
        } else {
          emit(ReadReady<T>(current.value, pageError: error));
        }
      }
    }
  }

  // An access denial, revoked session, or contradictory projection must
  // invalidate visible records even when refreshing silently in the background.
  bool _invalidatesRead(Object error) =>
      error is FormatException ||
      error is SessionRevoked ||
      (error is ApiException &&
          (error.status == 401 || error.status == 403 || error.status == 404 ||
              error.code == 'portfolio_version_conflict' ||
              error.code == 'financial_snapshot_changed'));

  final Future<T> Function() _load;
  int _generation = 0;

  Future<void> _onRead(ReadRequested event, Emitter<ReadState<T>> emit) async {
    final generation = ++_generation;
    final quiet = event.silent && state is ReadReady<T>;
    if (!quiet) emit(ReadLoading<T>());
    try {
      final value = await _load();
      if (!emit.isDone && generation == _generation) {
        emit(ReadReady<T>(value));
      }
    } catch (error) {
      if ((!quiet || _invalidatesRead(error)) &&
          !emit.isDone && generation == _generation) {
        emit(ReadFailed<T>(error));
      }
    }
  }
}
