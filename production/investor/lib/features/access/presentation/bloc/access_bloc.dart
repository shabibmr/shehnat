import 'package:flutter_bloc/flutter_bloc.dart';
import 'access_event.dart';
import 'access_state.dart';

final class AccessBloc extends Bloc<AccessEvent,AccessState> {
  AccessBloc(this.load,{required this.isCurrent}):super(const AccessLoading()) {
    on<AccessRefreshRequested>(_refresh);
  }
  final Future<AccessReady> Function() load;
  final bool Function() isCurrent;
  int _generation=0;
  Future<void> _refresh(AccessRefreshRequested event,Emitter<AccessState> emit) async {
    if(!isCurrent()) return;
    final generation=++_generation;
    emit(const AccessLoading());
    try {
      final result=await load();
      if(!emit.isDone&&generation==_generation&&isCurrent()) emit(result);
    } catch (_) {
      if(!emit.isDone&&generation==_generation&&isCurrent()) emit(const AccessUnavailable());
    }
  }
}
