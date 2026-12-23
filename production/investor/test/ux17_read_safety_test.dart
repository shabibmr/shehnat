import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/authentication/domain/repositories/session_repository.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_bloc.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_event.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_state.dart';

Future<void> seed(ReadBloc<int> bloc) async {
  final ready = bloc.stream.firstWhere((s) => s is ReadReady<int>);
  bloc.add(const ReadRequested());
  expect((await ready as ReadReady<int>).value, 42);
}

void main() {
  final invalidating = <String, Object>{
    'revoked session': const SessionRevoked(),
    'unauthorized': ApiException(401, 'request_failed'),
    'forbidden': ApiException(403, 'request_failed'),
    'not found': ApiException(404, 'request_failed'),
    'invalid snapshot': const FormatException('invalid snapshot'),
    'invalid response': ApiException(200, 'invalid_response'),
    'version conflict': ApiException(409, 'portfolio_version_conflict'),
    'changed snapshot': ApiException(503, 'financial_snapshot_changed'),
    'unknown failure': StateError('unclassified read failure'),
  };
  for (final entry in invalidating.entries) {
    test('quiet refresh clears data: ${entry.key}', () async {
      var calls = 0;
      final bloc = ReadBloc<int>(() async {
        if (++calls == 1) return 42;
        if (calls == 2) throw entry.value;
        return 7;
      });
      addTearDown(bloc.close);
      await seed(bloc);
      final failed = bloc.stream.firstWhere((s) => s is ReadFailed<int>);
      bloc.add(const ReadRequested(silent: true));
      expect((await failed as ReadFailed<int>).error, same(entry.value));
      expect(bloc.state, isA<ReadFailed<int>>());
      final ready = bloc.stream.firstWhere((s) => s is ReadReady<int>);
      bloc.add(const ReadRequested());
      expect((await ready as ReadReady<int>).value, 7);
    });
  }

  final transient = <String, Object>{
    'timeout': TimeoutException('offline'),
    'transport': http.ClientException('offline'),
    'rate limit': ApiException(429, 'rate_limited'),
    'service unavailable': ApiException(503, 'request_failed'),
  };
  for (final entry in transient.entries) {
    test('quiet refresh retains data: ${entry.key}', () async {
      var calls = 0;
      final started = Completer<void>();
      final pending = Completer<int>();
      final bloc = ReadBloc<int>(() async {
        if (++calls == 1) return 42;
        started.complete();
        return pending.future;
      });
      addTearDown(bloc.close);
      await seed(bloc);
      final states = <ReadState<int>>[];
      final subscription = bloc.stream.listen(states.add);
      addTearDown(subscription.cancel);
      bloc.add(const ReadRequested(silent: true));
      await started.future;
      pending.completeError(entry.value);
      await Future<void>.delayed(Duration.zero);
      expect((bloc.state as ReadReady<int>).value, 42);
      expect(states, isEmpty);
    });
  }

  test('ordinary refresh still clears data for transient errors', () async {
    var calls = 0;
    final bloc = ReadBloc<int>(() async {
      if (++calls == 1) return 42;
      throw TimeoutException('offline');
    });
    addTearDown(bloc.close);
    await seed(bloc);
    final failed = bloc.stream.firstWhere((s) => s is ReadFailed<int>);
    bloc.add(const ReadRequested());
    await failed;
    expect(bloc.state, isA<ReadFailed<int>>());
  });

  test('older page cannot restore data after quiet denial', () async {
    var calls = 0;
    final page = Completer<int>();
    final bloc = ReadBloc<int>(() async {
      if (++calls == 1) return 42;
      throw ApiException(403, 'request_failed');
    }, loadMore: (_) => page.future);
    addTearDown(bloc.close);
    await seed(bloc);
    final loading = bloc.stream.firstWhere(
      (s) => s is ReadReady<int> && s.loadingMore,
    );
    bloc.add(const ReadMoreRequested());
    await loading;
    final failed = bloc.stream.firstWhere((s) => s is ReadFailed<int>);
    bloc.add(const ReadRequested(silent: true));
    await failed;
    page.complete(99);
    await Future<void>.delayed(Duration.zero);
    expect(bloc.state, isA<ReadFailed<int>>());
  });

  test('transient quiet refresh releases superseded pagination flag', () async {
    var calls = 0;
    final page = Completer<int>();
    final bloc = ReadBloc<int>(() async {
      if (++calls == 1) return 42;
      throw TimeoutException('offline');
    }, loadMore: (_) => page.future);
    addTearDown(bloc.close);
    await seed(bloc);
    final loading = bloc.stream.firstWhere(
      (s) => s is ReadReady<int> && s.loadingMore,
    );
    bloc.add(const ReadMoreRequested());
    await loading;
    final restored = bloc.stream.firstWhere(
      (s) => s is ReadReady<int> && !s.loadingMore,
    );
    bloc.add(const ReadRequested(silent: true));
    expect((await restored as ReadReady<int>).value, 42);
    page.complete(99);
    await Future<void>.delayed(Duration.zero);
    expect((bloc.state as ReadReady<int>).value, 42);
    expect((bloc.state as ReadReady<int>).loadingMore, isFalse);
  });
}
