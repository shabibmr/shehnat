import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/wallet_statement/presentation/bloc/wallet_statement_bloc.dart';
import 'package:shehnat_investor/features/wallet_statement/presentation/bloc/wallet_statement_event.dart';
import 'package:shehnat_investor/features/wallet_statement/presentation/bloc/wallet_statement_state.dart';
import 'package:shehnat_investor/models/records.dart';

String id(int n) => '00000000-0000-0000-0000-${n.toString().padLeft(12, '0')}';
WalletTransaction row(int n, {String amount = '-100', String kind = 'funding'}) =>
  WalletTransaction(id: id(n), kind: kind, postedAt: '2026-12-10T00:00:00Z',
    amountCents: amount, accountKind: 'wallet');
WalletTransactions page(List<WalletTransaction> items, {String? cursor}) =>
  WalletTransactions(items: items, nextCursor: cursor);

Future<WalletStatementState> settled(WalletStatementBloc bloc, WalletStatementEvent event) {
  final result = bloc.stream.firstWhere((s) => !s.loading && !s.loadingMore);
  bloc.add(event);
  return result;
}

void main() {
  test('wallet API sends exact filter and cursor query parameters with bearer token', () async {
    final client = ApiClient(baseUrl: 'https://test.invalid', token: 'test',
      httpClient: MockClient((request) async {
        expect(request.method, 'GET');
        expect(request.url.path, '/api/v1/me/wallet/transactions');
        expect(request.headers['Authorization'], 'Bearer test');
        expect(request.url.queryParameters, {
          'limit': '50', 'before': id(2), 'kind': 'funding', 'direction': 'debit',
        });
        return http.Response('{"items":[],"nextCursor":null}', 200);
      }));
    addTearDown(client.close);
    await InvestorApi(client).walletTransactions(limit: 50, before: id(2), kind: 'funding', direction: 'debit');
  });

  test('loads cursor pages, deduplicates overlapping ids and preserves signed exact cents', () async {
    final bloc = WalletStatementBloc(({limit, before, kind, direction}) async {
      expect(limit, 50);
      return before == null
        ? page([row(3, amount: '-9007199254740993'), row(2)], cursor: id(2))
        : page([row(2), row(1)]);
    });
    addTearDown(bloc.close);
    final first = await settled(bloc, const WalletStatementRefreshRequested());
    expect(first.nextCursor, id(2));
    final next = await settled(bloc, const WalletStatementMoreRequested());
    expect(next.items.map((x) => x.id), [id(3), id(2), id(1)]);
    expect(next.items.first.amountCents, '-9007199254740993');
    expect(next.nextCursor, isNull);
  });

  test('filter reset discards stale page response and clears cursor', () async {
    final latePage = Completer<WalletTransactions>();
    final bloc = WalletStatementBloc(({limit, before, kind, direction}) async {
      if (before != null) return latePage.future;
      if (direction == 'credit') {
        expect(kind, 'deposit');
        return page([row(4, kind: 'deposit', amount: '100')]);
      }
      return page([row(3)], cursor: id(3));
    });
    addTearDown(bloc.close);
    await settled(bloc, const WalletStatementRefreshRequested());
    final loading = bloc.stream.firstWhere((s) => s.loadingMore);
    bloc.add(const WalletStatementMoreRequested());
    await loading;
    final changed = await settled(bloc, const WalletStatementFilterChanged(kind: ' deposit ', direction: 'credit'));
    expect(changed.items.single.id, id(4));
    expect(changed.nextCursor, isNull);
    latePage.complete(page([row(2)]));
    await Future<void>.delayed(Duration.zero);
    expect(bloc.state.items.single.id, id(4));
  });

  test('page failure retains records and retry succeeds; authorization failure clears records', () async {
    var attempt = 0;
    final bloc = WalletStatementBloc(({limit, before, kind, direction}) async {
      if (before == null) return page([row(3)], cursor: id(3));
      switch (++attempt) {
        case 1: throw StateError('network');
        case 2: return page([row(2)], cursor: id(2));
        default: throw ApiException(403, 'forbidden');
      }
    });
    addTearDown(bloc.close);
    await settled(bloc, const WalletStatementRefreshRequested());
    final failure = await settled(bloc, const WalletStatementMoreRequested());
    expect(failure.items.single.id, id(3));
    expect(failure.pageError, isNotNull);
    final recovered = await settled(bloc, const WalletStatementMoreRequested());
    expect(recovered.items.length, 2);
    final denied = await settled(bloc, const WalletStatementMoreRequested());
    expect(denied.items, isEmpty);
    expect(denied.error, isA<ApiException>());
    expect(denied.nextCursor, isNull);
  });

  test('non-advancing cursor fails closed instead of looping', () async {
    final bloc = WalletStatementBloc(({limit, before, kind, direction}) async =>
      page([row(3)], cursor: id(3)));
    addTearDown(bloc.close);
    await settled(bloc, const WalletStatementRefreshRequested());
    final result = await settled(bloc, const WalletStatementMoreRequested());
    expect(result.pageError, isA<FormatException>());
    expect(result.items.single.id, id(3));
  });
}
