import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/authentication/domain/repositories/session_repository.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_errors.dart';

import '../../data/discovery_repository.dart';
import 'discovery_event.dart';
import 'discovery_state.dart';

final class DiscoveryBloc extends Bloc<DiscoveryEvent, DiscoveryState> {
  DiscoveryBloc(this.repository, {required this.isCurrent})
    : super(const DiscoveryState()) {
    on<DiscoveryRefreshRequested>(
      (event, emit) =>
          _load(state.filters, emit, quiet: event.silent && state.data != null),
    );
    on<DiscoveryFiltersChanged>((event, emit) async {
      final filters = event.filters;
      final trimmedQuery = filters.query.trim();
      final normalized = (
        query: String.fromCharCodes(trimmedQuery.runes.take(100)),
        category: filters.category,
        origin: filters.origin,
        destination: filters.destination,
      );
      if (normalized == state.filters) return;
      await _load(normalized, emit, filterChanged: true);
    });
    on<DiscoveryMoreRequested>(_more);
  }

  final DiscoveryRepository repository;
  final bool Function() isCurrent;
  int _generation = 0;

  bool _ownsRequest(int generation, Emitter<DiscoveryState> emit) =>
      !emit.isDone && isCurrent() && generation == _generation;

  Future<void> _load(
    DiscoveryFilters filters,
    Emitter<DiscoveryState> emit, {
    bool filterChanged = false,
    bool quiet = false,
  }) async {
    if (!isCurrent()) return;
    final generation = ++_generation;
    final options = state.options;
    if (!quiet) emit(DiscoveryState(filters: filters, options: options));
    if (filterChanged) {
      await Future<void>.delayed(const Duration(milliseconds: 250));
      if (!_ownsRequest(generation, emit)) return;
    }
    try {
      final result = await repository.load(
        filters: filters,
        cachedOptions: filterChanged ? options : null,
      );
      if (_ownsRequest(generation, emit)) {
        emit(
          DiscoveryState(
            filters: result.filters,
            options: result.options,
            data: result,
            loading: false,
          ),
        );
      }
    } catch (error) {
      if (!_ownsRequest(generation, emit)) return;
      if (!quiet || !canRetainQuietRead(error)) {
        emit(
          DiscoveryState(
            filters: filters,
            options: options,
            loading: false,
            failed: true,
            forbidden: error is ApiException && error.status == 403,
          ),
        );
      } else if (state.loadingMore) {
        // The refresh superseded that page request, so release its flag.
        emit(
          DiscoveryState(
            filters: state.filters,
            options: state.options,
            data: state.data,
            loading: false,
          ),
        );
      }
    }
  }

  Future<void> _more(
    DiscoveryMoreRequested event,
    Emitter<DiscoveryState> emit,
  ) async {
    final current = state.data;
    if (!isCurrent() ||
        current == null ||
        !current.hasMore ||
        state.loading ||
        state.loadingMore) {
      return;
    }
    final generation = ++_generation;
    emit(
      DiscoveryState(
        filters: current.filters,
        options: current.options,
        data: current,
        loading: false,
        loadingMore: true,
      ),
    );
    try {
      final data = await repository.loadMore(current);
      if (_ownsRequest(generation, emit)) {
        emit(
          DiscoveryState(
            filters: current.filters,
            options: current.options,
            data: data,
            loading: false,
          ),
        );
      }
    } catch (error) {
      if (_ownsRequest(generation, emit)) {
        final invalidate =
            error is FormatException ||
            error is SessionRevoked ||
            (error is ApiException &&
                (error.status == 401 ||
                    error.status == 403 ||
                    error.status == 404 ||
                    error.code == 'discovery_page_changed'));
        emit(
          DiscoveryState(
            filters: current.filters,
            options: current.options,
            data: invalidate ? null : current,
            loading: false,
            failed: invalidate,
            pageFailed: !invalidate,
            forbidden: error is ApiException && error.status == 403,
          ),
        );
      }
    }
  }
}
