import 'package:flutter_bloc/flutter_bloc.dart';
import '../../domain/access_repository.dart';
import 'access_event.dart';
import 'access_state.dart';

class AccessBloc extends Bloc<AccessEvent, AccessState> {
  AccessBloc(this.repository) : super(const AccessLocked()) {
    on<AccessRequested>((event, emit) async {
      final generation = ++_generation;
      emit(const AccessLoading());
      try {
        final result = await repository.currentAccess();
        if (generation != _generation || emit.isDone) return;
        emit(result == BrokerAccess.approved
            ? const AccessApproved() : const AccessLocked());
      } catch (_) {
        if (generation == _generation && !emit.isDone) emit(const AccessLocked());
      }
    });
    on<AccessInvalidated>((event, emit) {
      ++_generation;
      emit(const AccessLocked());
    });
  }
  final AccessRepository repository;
  int _generation = 0;
}
