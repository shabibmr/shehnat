import 'package:flutter_bloc/flutter_bloc.dart';

import 'read_event.dart';
import 'read_state.dart';

/// Read-only feature loader. Latest request wins; obsolete results are ignored.
final class ReadBloc<T> extends Bloc<ReadEvent, ReadState<T>> {
  ReadBloc(this._load, {Future<T> Function(T)? loadMore}) :
    _loadMore = loadMore, super(ReadLoading<T>()) {
    on<ReadRequested>(_onRead);
    on<ReadMoreRequested>(_onMore);
  }

  final Future<T> Function(T)? _loadMore;

  Future<void> _onMore(ReadMoreRequested event, Emitter<ReadState<T>> emit) async {
    final current = state;
    final load = _loadMore;
    if (load == null || current is! ReadReady<T> || current.loadingMore) return;
    final generation = ++_generation;
    emit(ReadReady<T>(current.value, loadingMore: true));
    try {
      final value = await load(current.value);
      if (!emit.isDone && generation == _generation) emit(ReadReady<T>(value));
    } catch (error) {
      if (!emit.isDone && generation == _generation) {
        emit(ReadReady<T>(current.value, pageError: error));
      }
    }
  }

  final Future<T> Function() _load;
  int _generation = 0;

  Future<void> _onRead(ReadRequested event, Emitter<ReadState<T>> emit) async {
    final generation = ++_generation;
    emit(ReadLoading<T>());
    try {
      final value = await _load();
      if (!emit.isDone && generation == _generation) {
        emit(ReadReady<T>(value));
      }
    } catch (error) {
      if (!emit.isDone && generation == _generation) {
        emit(ReadFailed<T>(error));
      }
    }
  }
}
