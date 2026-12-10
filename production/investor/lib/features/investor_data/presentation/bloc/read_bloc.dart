import 'package:flutter_bloc/flutter_bloc.dart';

import 'read_event.dart';
import 'read_state.dart';

/// Read-only feature loader. Latest request wins; obsolete results are ignored.
final class ReadBloc<T> extends Bloc<ReadEvent, ReadState<T>> {
  ReadBloc(this._load) : super(ReadLoading<T>()) {
    on<ReadRequested>(_onRead);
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
