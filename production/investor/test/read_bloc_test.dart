import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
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
