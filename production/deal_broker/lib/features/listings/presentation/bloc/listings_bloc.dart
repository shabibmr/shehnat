import 'package:flutter_bloc/flutter_bloc.dart';
import '../../data/listings_repository.dart';
import 'listings_event.dart';
import 'listings_state.dart';

final class ListingsBloc extends Bloc<ListingsEvent, ListingsState> {
  ListingsBloc(this.repository) : super(const ListingsLoading()) {
    on<ListingsRequested>((event, emit) async {
      if (_creating) return;
      final generation = ++_generation;
      emit(const ListingsLoading());
      try {
        final snapshot = await repository.load();
        if (generation == _generation && !emit.isDone) emit(ListingsReady(snapshot));
      } catch (_) {
        if (generation == _generation && !emit.isDone) emit(const ListingsFailure());
      }
    });
    on<ListingDraftRequested>((event, emit) async {
      if (_creating || state is! ListingsReady) return;
      _creating = true;
      final generation = ++_generation;
      emit(const ListingsCreating());
      try {
        final draft = await repository.createDraft();
        final snapshot = await repository.load();
        if (generation == _generation && !emit.isDone) {
          emit(ListingsReady(snapshot, created: draft));
        }
      } catch (_) {
        if (generation == _generation && !emit.isDone) {
          emit(const ListingsFailure(uncertainCreate: true));
        }
      } finally {
        _creating = false;
      }
    });
  }
  final ListingsRepository repository;
  int _generation = 0;
  bool _creating = false;
}
