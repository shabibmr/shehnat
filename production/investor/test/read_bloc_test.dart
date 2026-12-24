import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/authentication/domain/repositories/session_repository.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_bloc.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_event.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_state.dart';

void main() {
  test('loads typed data', () async {
    final bloc = ReadBloc<int>(() async => 42);
    final ready = bloc.stream.firstWhere((s) => s is ReadReady<int>);
    bloc.add(const ReadRequested());
    expect((await ready as ReadReady<int>).value, 42);
    await bloc.close();
  });

  test('failed read can be retried', () async {
    var calls = 0;
    final bloc = ReadBloc<int>(() async {
      if (++calls == 1) throw StateError('offline');
      return 42;
    });
    final failed = bloc.stream.firstWhere((s) => s is ReadFailed<int>);
    bloc.add(const ReadRequested());
    await failed;
    final ready = bloc.stream.firstWhere((s) => s is ReadReady<int>);
    bloc.add(const ReadRequested());
    expect((await ready as ReadReady<int>).value, 42);
    await bloc.close();
  });

  for (final error in <Object>[
    ApiException(401, 'unauthorized'),
    ApiException(403, 'forbidden'),
    ApiException(404, 'not_found'),
    ApiException(409, 'financial_snapshot_changed'),
    const SessionRevoked(),
    const FormatException('contradictory projection'),
  ]) {
    test('silent refresh removes previous data after ${error.runtimeType} $error', () async {
      var calls = 0;
      final bloc = ReadBloc<int>(() async {
        if (++calls == 1) return 42;
        throw error;
      });
      final ready = bloc.stream.firstWhere((s) => s is ReadReady<int>);
      bloc.add(const ReadRequested());
      await ready;
      final failed = bloc.stream.firstWhere((s) => s is ReadFailed<int>);
      bloc.add(const ReadRequested(silent: true));
      expect((await failed as ReadFailed<int>).error, same(error));
      expect(bloc.state, isA<ReadFailed<int>>());
      await bloc.close();
    });
  }

  test('older response cannot replace newer data', () async {
    final first = Completer<int>();
    final second = Completer<int>();
    final started = Completer<void>();
    var calls = 0;
    final bloc = ReadBloc<int>(() {
      if (++calls == 1) return first.future;
      started.complete();
      return second.future;
    });
    bloc.add(const ReadRequested());
    bloc.add(const ReadRequested());
    await started.future;
    final ready = bloc.stream.firstWhere((s) => s is ReadReady<int>);
    second.complete(2);
    await ready;
    first.complete(1);
    await bloc.close();
    expect((bloc.state as ReadReady<int>).value, 2);
  });
}
