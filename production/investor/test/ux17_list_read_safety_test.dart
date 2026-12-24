import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/authentication/domain/repositories/session_repository.dart';
import 'package:shehnat_investor/features/discovery/data/discovery_repository.dart';
import 'package:shehnat_investor/features/discovery/presentation/bloc/discovery_bloc.dart';
import 'package:shehnat_investor/features/discovery/presentation/bloc/discovery_event.dart';
import 'package:shehnat_investor/features/discovery/presentation/bloc/discovery_state.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_bloc.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_event.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_state.dart';
import 'package:shehnat_investor/features/wallet_statement/presentation/bloc/wallet_statement_bloc.dart';
import 'package:shehnat_investor/features/wallet_statement/presentation/bloc/wallet_statement_event.dart';
import 'package:shehnat_investor/features/wallet_statement/presentation/bloc/wallet_statement_state.dart';
import 'package:shehnat_investor/models/records.dart';

import 'participation_fixtures.dart';

/// Serves the fixture until a test makes the next listing reads fail or wait.
class _Api extends InvestorApi {
  _Api() : super((InvestorFixture()..discoveryHasMore = true).client());

  Object? failure;
  Object? pageFailure;
  Completer<void>? holdPage;

  @override
  Future<Map<String, dynamic>> listings({
    int offset = 0,
    String query = '',
    String? categoryId,
    String? originCountryId,
    String? destinationCountryId,
  }) async {
    if (offset != 0) await holdPage?.future;
    if (offset == 0 && failure != null) throw failure!;
    if (offset != 0 && pageFailure != null) throw pageFailure!;
    return super.listings(
      offset: offset,
      query: query,
      categoryId: categoryId,
      originCountryId: originCountryId,
      destinationCountryId: destinationCountryId,
    );
  }
}

const _walletId = '00000000-0000-0000-0000-000000000002';

WalletTransactions _walletPage() => const WalletTransactions(
  items: [
    WalletTransaction(
      id: _walletId,
      kind: 'funding',
      postedAt: '2026-12-10T00:00:00Z',
      amountCents: '-100',
      accountKind: 'wallet',
    ),
  ],
  nextCursor: _walletId,
);

Future<void> _pump() => Future<void>.delayed(const Duration(milliseconds: 20));

void main() {
  final invalidating = <String, Object>{
    'revoked session': const SessionRevoked(),
    'forbidden': ApiException(403, 'request_failed'),
    'not found': ApiException(404, 'request_failed'),
    'invalid snapshot': const FormatException('invalid snapshot'),
    'invalid response': ApiException(200, 'invalid_response'),
    'changed snapshot': ApiException(503, 'financial_snapshot_changed'),
    'unknown failure': StateError('unclassified read failure'),
  };
  final transient = <String, Object>{
    'timeout': TimeoutException('offline'),
    'transport': http.ClientException('offline'),
    'service unavailable': ApiException(503, 'request_failed'),
  };

  group('read bloc', () {
    Future<ReadState<int>> failPage(Object error) async {
      final bloc = ReadBloc<int>(
        () async => 42,
        loadMore: (_) async => throw error,
      );
      addTearDown(bloc.close);
      final ready = bloc.stream.firstWhere((s) => s is ReadReady<int>);
      bloc.add(const ReadRequested());
      await ready;
      bloc.add(const ReadMoreRequested());
      await _pump();
      return bloc.state;
    }

    for (final entry in invalidating.entries) {
      test('load more clears data: ${entry.key}', () async {
        expect(await failPage(entry.value), isA<ReadFailed<int>>());
      });
    }

    for (final entry in transient.entries) {
      test('load more retains data: ${entry.key}', () async {
        final state = await failPage(entry.value) as ReadReady<int>;
        expect(state.value, 42);
        expect(state.pageError, same(entry.value));
        expect(state.loadingMore, isFalse);
      });
    }
  });

  group('discovery', () {
    late _Api api;
    late DiscoveryBloc bloc;

    setUp(() async {
      api = _Api();
      bloc = DiscoveryBloc(DiscoveryRepository(api), isCurrent: () => true);
      final ready = bloc.stream.firstWhere((s) => s.data != null);
      bloc.add(const DiscoveryRefreshRequested());
      await ready;
    });
    tearDown(() => bloc.close());

    Future<DiscoveryState> quietFailure(Object error) async {
      api.failure = error;
      bloc.add(const DiscoveryRefreshRequested(silent: true));
      await _pump();
      return bloc.state;
    }

    for (final entry in invalidating.entries) {
      test('quiet refresh clears listings: ${entry.key}', () async {
        final state = await quietFailure(entry.value);
        expect(state.data, isNull);
        expect(state.failed, isTrue);
        expect(state.loading, isFalse);
        expect(
          state.forbidden,
          entry.value is ApiException &&
              (entry.value as ApiException).status == 403,
        );
      });
    }

    for (final entry in transient.entries) {
      test('quiet refresh retains listings: ${entry.key}', () async {
        final before = bloc.state;
        final state = await quietFailure(entry.value);
        expect(state.data, same(before.data));
        expect(state.filters, before.filters);
        expect(state.options, same(before.options));
        // Kept results must be labelled as stale, never shown as fresh.
        expect(state.refreshFailed, isTrue);
        expect(state.failed, isFalse);
        expect(state.forbidden, isFalse);
        expect(state.loading, isFalse);
        expect(state.loadingMore, isFalse);
      });

      test('quiet refresh releases paging flag: ${entry.key}', () async {
        final page = api.holdPage = Completer<void>();
        final loading = bloc.stream.firstWhere((s) => s.loadingMore);
        bloc.add(const DiscoveryMoreRequested());
        await loading;
        final state = await quietFailure(entry.value);
        expect(state.loadingMore, isFalse);
        expect(state.data!.listings.length, 1);
        page.complete();
        await _pump();
        expect(bloc.state, same(state));
      });
    }

    Future<DiscoveryState> pageFailure(Object error) async {
      api.pageFailure = error;
      bloc.add(const DiscoveryMoreRequested());
      await _pump();
      return bloc.state;
    }

    for (final entry in invalidating.entries) {
      test('load more clears listings: ${entry.key}', () async {
        final state = await pageFailure(entry.value);
        expect(state.data, isNull);
        expect(state.failed, isTrue);
        expect(state.pageFailed, isFalse);
        expect(state.loadingMore, isFalse);
      });
    }

    for (final entry in transient.entries) {
      test('load more retains listings: ${entry.key}', () async {
        final state = await pageFailure(entry.value);
        expect(state.data!.listings.length, 1);
        expect(state.pageFailed, isTrue);
        expect(state.failed, isFalse);
        expect(state.loadingMore, isFalse);
      });
    }

    test('older page cannot restore listings after quiet denial', () async {
      final page = api.holdPage = Completer<void>();
      final loading = bloc.stream.firstWhere((s) => s.loadingMore);
      bloc.add(const DiscoveryMoreRequested());
      await loading;
      await quietFailure(ApiException(403, 'request_failed'));
      page.complete();
      await _pump();
      expect(bloc.state.data, isNull);
      expect(bloc.state.failed, isTrue);
    });
  });

  group('wallet statement', () {
    Object? failure;
    Completer<WalletTransactions>? holdPage;
    Object? pageFailure;
    late WalletStatementBloc bloc;

    setUp(() async {
      failure = null;
      holdPage = null;
      pageFailure = null;
      bloc = WalletStatementBloc(({
        limit,
        before,
        kind,
        direction,
        period,
      }) async {
        if (before != null) {
          if (pageFailure != null) throw pageFailure!;
          return holdPage!.future;
        }
        if (failure != null) throw failure!;
        return _walletPage();
      });
      final ready = bloc.stream.firstWhere((s) => !s.loading);
      bloc.add(const WalletStatementRefreshRequested());
      await ready;
    });
    tearDown(() => bloc.close());

    Future<WalletStatementState> quietFailure(Object error) async {
      failure = error;
      bloc.add(const WalletStatementRefreshRequested(silent: true));
      await _pump();
      return bloc.state;
    }

    Future<void> startPaging() async {
      holdPage = Completer<WalletTransactions>();
      final loading = bloc.stream.firstWhere((s) => s.loadingMore);
      bloc.add(const WalletStatementMoreRequested());
      await loading;
    }

    for (final entry in invalidating.entries) {
      test('quiet refresh clears transactions: ${entry.key}', () async {
        final state = await quietFailure(entry.value);
        expect(state.items, isEmpty);
        expect(state.totals, isNull);
        expect(state.nextCursor, isNull);
        expect(state.error, same(entry.value));
        expect(state.loading, isFalse);
      });
    }

    for (final entry in transient.entries) {
      test('quiet refresh retains transactions: ${entry.key}', () async {
        final before = bloc.state;
        expect(await quietFailure(entry.value), same(before));
      });

      test('quiet refresh releases paging flag: ${entry.key}', () async {
        await startPaging();
        final state = await quietFailure(entry.value);
        expect(state.loadingMore, isFalse);
        expect(state.items.single.id, _walletId);
        expect(state.nextCursor, _walletId);
        holdPage!.complete(_walletPage());
        await _pump();
        expect(bloc.state, same(state));
      });
    }

    Future<WalletStatementState> failPage(Object error) async {
      pageFailure = error;
      bloc.add(const WalletStatementMoreRequested());
      await _pump();
      return bloc.state;
    }

    for (final entry in invalidating.entries) {
      test('load more clears transactions: ${entry.key}', () async {
        final state = await failPage(entry.value);
        expect(state.items, isEmpty);
        expect(state.totals, isNull);
        expect(state.nextCursor, isNull);
        expect(state.error, same(entry.value));
        expect(state.pageError, isNull);
        expect(state.loadingMore, isFalse);
      });
    }

    for (final entry in transient.entries) {
      test('load more retains transactions: ${entry.key}', () async {
        final state = await failPage(entry.value);
        expect(state.items.single.id, _walletId);
        expect(state.nextCursor, _walletId);
        expect(state.pageError, same(entry.value));
        expect(state.error, isNull);
        expect(state.loadingMore, isFalse);
      });
    }

    test('older page cannot restore transactions after quiet denial', () async {
      await startPaging();
      await quietFailure(ApiException(403, 'request_failed'));
      holdPage!.complete(_walletPage());
      await _pump();
      expect(bloc.state.items, isEmpty);
      expect(bloc.state.error, isA<ApiException>());
    });
  });
}
