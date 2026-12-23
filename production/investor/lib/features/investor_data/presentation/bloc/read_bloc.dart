import 'package:flutter_bloc/flutter_bloc.dart';

import 'read_errors.dart';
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
        if (invalidatesRead(error)) {
          emit(ReadFailed<T>(error));
        } else {
          emit(ReadReady<T>(current.value, pageError: error));
        }
      }
    }
  }

  final Future<T> Function() _load;
  int _generation = 0;

  Future<void> _onRead(ReadRequested event, Emitter<ReadState<T>> emit) async {
    final generation = ++_generation;
    final current = state;
    final quiet = event.silent && current is ReadReady<T>;
    if (!quiet) emit(ReadLoading<T>());
    try {
      final value = await _load();
      if (!emit.isDone && generation == _generation) {
        emit(ReadReady<T>(value));
      }
    } catch (error) {
      if (emit.isDone || generation != _generation) return;
      if (!quiet || !canRetainQuietRead(error)) {
        emit(ReadFailed<T>(error));
      } else if (current.loadingMore) {
        // The refresh superseded that pagination generation. Release its
        // loading flag even when the transient refresh itself failed.
        emit(ReadReady<T>(current.value, pageError: current.pageError));
      }
    }
  }
}
