import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:http/http.dart' as http;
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

  // A denied, malformed or changed snapshot is not a usable cached read.
  static bool _invalidatesRead(Object error) =>
      error is FormatException ||
      error is SessionRevoked ||
      (error is ApiException &&
          (error.status == 401 ||
              error.status == 403 ||
              error.status == 404 ||
              error.code == 'invalid_response' ||
              error.code == 'portfolio_version_conflict' ||
              error.code == 'financial_snapshot_changed'));

  // Only recognized transport/service interruptions may retain a quiet read.
  // Unknown errors fail closed rather than assuming data is still authorized.
  static bool _canRetainQuietRead(Object error) {
    if (_invalidatesRead(error)) return false;
    return error is TimeoutException ||
        error is http.ClientException ||
        (error is ApiException &&
            (error.status == 408 ||
                error.status == 429 ||
                const {500, 502, 503, 504}.contains(error.status)));
  }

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
      if (!quiet || !_canRetainQuietRead(error)) {
        emit(ReadFailed<T>(error));
      } else if (current is ReadReady<T> && current.loadingMore) {
        // The refresh superseded that pagination generation. Release its
        // loading flag even when the transient refresh itself failed.
        emit(ReadReady<T>(current.value, pageError: current.pageError));
      }
    }
  }
}
