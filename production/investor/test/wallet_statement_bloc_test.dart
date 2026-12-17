import 'package:shehnat_investor/features/wallet_statement/domain/statement_period.dart';
import 'package:shehnat_investor/features/wallet_statement/domain/statement_totals.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/authentication/domain/repositories/session_repository.dart';
import 'package:shehnat_investor/features/wallet_statement/presentation/bloc/wallet_statement_bloc.dart';
import 'package:shehnat_investor/features/wallet_statement/presentation/bloc/wallet_statement_event.dart';
import 'package:shehnat_investor/features/wallet_statement/presentation/bloc/wallet_statement_state.dart';
import 'package:shehnat_investor/features/wallet_statement/presentation/wallet_statement_view.dart';
import 'package:shehnat_investor/models/records.dart';

String id(int n) => '00000000-0000-0000-0000-${n.toString().padLeft(12, '0')}';
WalletTransaction row(
  int n, {
  String amount = '-100',
  String kind = 'funding',
}) => WalletTransaction(
  id: id(n),
  kind: kind,
  postedAt: '2026-12-10T00:00:00Z',
  amountCents: amount,
  accountKind: 'wallet',
);
WalletTransactions page(List<WalletTransaction> items, {String? cursor}) =>
    WalletTransactions(items: items, nextCursor: cursor);

Future<WalletStatementState> settled(
  WalletStatementBloc bloc,
  WalletStatementEvent event,
) {
  final result = bloc.stream.firstWhere((s) => !s.loading && !s.loadingMore);
  bloc.add(event);
  return result;
}

void main() {
  test(
    'statement periods validate calendar dates and exact UTC boundaries',
    () {
      expect(StatementPeriod.parse('2026-02-29', '2026-03-01'), isNull);
      expect(StatementPeriod.parse('2026-02-10', '2026-02-09'), isNull);
      final period = StatementPeriod.parse('2024-02-29', '2024-02-29')!;
      expect(period.contains('2024-02-29T04:00:00+04:00'), isTrue);
      expect(period.contains('2024-03-01T03:59:59.999+04:00'), isTrue);
      expect(period.contains('2024-03-01T04:00:00+04:00'), isFalse);
      expect(period.contains('2024-02-29T01:00:00'), isFalse);
    },
  );

  test(
    'period persists on continuation and refresh, rejects out-of-range pages',
    () async {
      final requested = StatementPeriod.parse('2026-12-10', '2026-12-10')!;
      final observed = <StatementPeriod?>[];
      final bloc = WalletStatementBloc(({
        limit,
        before,
        kind,
        direction,
        period,
      }) async {
        observed.add(period);
        return WalletTransactions(
          items: [before == null ? row(3) : row(2)],
          nextCursor: before == null ? id(3) : null,
          totals: period == null ? null : StatementTotals(
            period: period,
            asOf: DateTime.utc(2026,12,13),
            snapshot: 'a' * 64,
            opening: '200', credits: '0', debits: '200', closing: '0',
            withdrawal: '0', compliance: '0', count: '2',
          ),
        );
      });
      addTearDown(bloc.close);
      final first = await settled(bloc, WalletStatementFilterChanged(period: requested));
      expect(first.error, isNull);
      expect(first.nextCursor, id(3));
      expect(first.totals!.count, '2');
      final continued = await settled(bloc, const WalletStatementMoreRequested());
      expect(continued.error, isNull);
      expect(continued.items.length, 2);
      expect(continued.totals!.closing, '0');
      await settled(bloc, const WalletStatementRefreshRequested());
      expect(observed, [requested, requested, requested]);
      final denied = await settled(
        bloc,
        WalletStatementFilterChanged(
          period: StatementPeriod.parse('2026-12-11', '2026-12-12'),
        ),
      );
      expect(denied.error, isA<FormatException>());
      expect(denied.items, isEmpty);
      expect(
        (await settled(bloc, const WalletStatementFilterChanged())).period,
        isNull,
      );
    },
  );

  test('wallet API sends exact filter and cursor query parameters with bearer token', () async {
    final client = ApiClient(
      baseUrl: 'https://test.invalid',
      token: 'test',
      httpClient: MockClient((request) async {
        expect(request.method, 'GET');
        expect(request.url.path, '/api/v1/me/wallet/transactions');
        expect(request.headers['Authorization'], 'Bearer test');
        expect(request.url.queryParameters, {
          'limit': '50',
          'before': id(2),
          'kind': 'funding',
          'direction': 'debit',
          'from': '2026-01-01',
          'through': '2026-01-31',
        });
        return http.Response('{"items":[],"nextCursor":null}', 200);
      }),
    );
    addTearDown(client.close);
    await InvestorApi(client).walletTransactions(
      limit: 50,
      before: id(2),
      kind: 'funding',
      direction: 'debit',
      from: '2026-01-01',
      through: '2026-01-31',
    );
  });

  test('loads cursor pages, deduplicates overlapping ids and preserves signed exact cents', () async {
    final bloc = WalletStatementBloc(({
      limit,
      before,
      kind,
      direction,
      period,
    }) async {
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

  test('contradictory overlapping journal invalidates the entire statement', () async {
    final bloc = WalletStatementBloc(({
      limit, before, kind, direction, period,
    }) async => before == null
      ? page([row(3), row(2)], cursor: id(2))
      : page([row(2, amount: '-101'), row(1)]));
    addTearDown(bloc.close);
    await settled(bloc, const WalletStatementRefreshRequested());
    final result = await settled(bloc, const WalletStatementMoreRequested());
    expect(result.items, isEmpty);
    expect(result.nextCursor, isNull);
    expect(result.error, isA<ApiException>());
    expect((result.error as ApiException).code, 'financial_snapshot_changed');
  });

  test('filter reset discards stale page response and clears cursor', () async {
    final latePage = Completer<WalletTransactions>();
    final bloc = WalletStatementBloc(({
      limit,
      before,
      kind,
      direction,
      period,
    }) async {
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
    final changed = await settled(
      bloc,
      const WalletStatementFilterChanged(
        kind: ' deposit ',
        direction: 'credit',
      ),
    );
    expect(changed.items.single.id, id(4));
    expect(changed.nextCursor, isNull);
    latePage.complete(page([row(2)]));
    await Future<void>.delayed(Duration.zero);
    expect(bloc.state.items.single.id, id(4));
  });

  test('page failure retains records and retry succeeds; authorization failure clears records', () async {
    var attempt = 0;
    final bloc = WalletStatementBloc(({
      limit,
      before,
      kind,
      direction,
      period,
    }) async {
      if (before == null) return page([row(3)], cursor: id(3));
      switch (++attempt) {
        case 1:
          throw StateError('network');
        case 2:
          return page([row(2)], cursor: id(2));
        default:
          throw ApiException(403, 'forbidden');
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
    final bloc = WalletStatementBloc(
      ({limit, before, kind, direction, period}) async =>
          page([row(3)], cursor: id(3)),
    );
    addTearDown(bloc.close);
    await settled(bloc, const WalletStatementRefreshRequested());
    final result = await settled(bloc, const WalletStatementMoreRequested());
    expect(result.pageError, isA<FormatException>());
    expect(result.items.single.id, id(3));
  });

  test('session revocation clears records and cursor', () async {
    final bloc = WalletStatementBloc(({
      limit,
      before,
      kind,
      direction,
      period,
    }) async {
      if (before == null) return page([row(3)], cursor: id(3));
      throw const SessionRevoked();
    });
    addTearDown(bloc.close);
    await settled(bloc, const WalletStatementRefreshRequested());
    final result = await settled(bloc, const WalletStatementMoreRequested());
    expect(result.items, isEmpty);
    expect(result.nextCursor, isNull);
    expect(result.error, isA<SessionRevoked>());
  });

  test('rows that contradict the requested filter are rejected', () async {
    final bloc = WalletStatementBloc(
      ({limit, before, kind, direction, period}) async =>
          page([row(3, kind: 'funding', amount: '-100')]),
    );
    addTearDown(bloc.close);
    final wrongDirection = await settled(
      bloc,
      const WalletStatementFilterChanged(direction: 'credit'),
    );
    expect(wrongDirection.items, isEmpty);
    expect(wrongDirection.error, isA<FormatException>());
    final wrongKind = await settled(
      bloc,
      const WalletStatementFilterChanged(kind: 'deposit'),
    );
    expect(wrongKind.items, isEmpty);
    expect(wrongKind.error, isA<FormatException>());
  });

  testWidgets('invalid UTC date input cannot replace the applied statement filters', (tester) async {
    final requests=<StatementPeriod?>[];
    final bloc=WalletStatementBloc(({limit,before,kind,direction,period}) async {
      requests.add(period);
      return page([row(3)]);
    });
    addTearDown(bloc.close);
    await tester.pumpWidget(MaterialApp(home:Scaffold(
      body:SingleChildScrollView(child:WalletStatementView(bloc:bloc)),
    )));
    bloc.add(const WalletStatementRefreshRequested());
    await tester.pumpAndSettle();
    final from=find.byKey(const Key('statement-from'));
    final through=find.byKey(const Key('statement-through'));
    await tester.ensureVisible(from);
    await tester.enterText(from,'2026-12-10');
    await tester.ensureVisible(through);
    await tester.enterText(through,'2026-12-09');
    final apply=find.text('Apply filters');
    await tester.ensureVisible(apply);
    await tester.tap(apply);
    await tester.pumpAndSettle();
    expect(requests,[null]);
    expect(bloc.state.period,isNull);
    expect(find.textContaining('Enter both dates'),findsOneWidget);
    await tester.enterText(through,'2026-12-10');
    await tester.ensureVisible(apply);
    await tester.tap(apply);
    await tester.pumpAndSettle();
    expect(requests.length,2);
    expect(requests.last?.from,'2026-12-10');
    expect(bloc.state.period?.through,'2026-12-10');
    expect(find.textContaining('Enter both dates'),findsNothing);
  });

  testWidgets('statement identifies applied filters separately from typed input', (tester) async {
    final bloc=WalletStatementBloc(({limit,before,kind,direction,period}) async => page([]));
    addTearDown(bloc.close);
    await tester.pumpWidget(MaterialApp(home:Scaffold(
      body:SingleChildScrollView(child:WalletStatementView(bloc:bloc)),
    )));
    bloc.add(const WalletStatementRefreshRequested());
    await tester.pumpAndSettle();
    final summary=find.byKey(const Key('statement-applied-filters'));
    expect(tester.widget<Text>(summary).data, 'Applied filters: All directions; all transaction types');
    final kind=find.byKey(const Key('wallet-kind-filter'));
    await tester.ensureVisible(kind);
    await tester.enterText(kind,'funding');
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(summary).data, 'Applied filters: All directions; all transaction types');
    final apply=find.text('Apply filters');
    await tester.ensureVisible(apply);
    await tester.tap(apply);
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(summary).data, 'Applied filters: All directions; funding');
    expect(find.text('Transactions are paged by journal reference, not posting date.'),findsOneWidget);
    final clear=find.text('Clear filters');
    await tester.ensureVisible(clear);
    await tester.tap(clear);
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(summary).data, 'Applied filters: All directions; all transaction types');
  });

  testWidgets('view shows rows, load-more and filtered-empty states', (
    tester,
  ) async {
    final bloc = WalletStatementBloc(
      ({limit, before, kind, direction, period}) async => direction == 'credit'
          ? page([])
          : page([row(3, amount: '-12345')], cursor: id(3)),
    );
    addTearDown(bloc.close);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(child: WalletStatementView(bloc: bloc)),
        ),
      ),
    );
    bloc.add(const WalletStatementRefreshRequested());
    await tester.pumpAndSettle();
    expect(find.text('Load older transactions'), findsOneWidget);
    expect(find.text('Download CSV'), findsNothing);
    expect(find.textContaining('Ledger ${id(3)}'), findsOneWidget);
    await tester.ensureVisible(find.text('Transaction details'));
    await tester.tap(find.text('Transaction details'));
    await tester.pumpAndSettle();
    expect(find.text('Wallet debit'), findsOneWidget);
    expect(find.text('Ledger code · funding'), findsOneWidget);
    expect(find.text('Journal reference · ${id(3)}'), findsOneWidget);
    bloc.add(const WalletStatementFilterChanged(direction: 'credit'));
    await tester.pumpAndSettle();
    expect(find.text('No matching transactions'), findsOneWidget);
    expect(find.text('Journal reference · ${id(3)}'), findsNothing);
    expect(find.text('Load more transactions'), findsNothing);
  });

  StatementTotals reconciled(StatementPeriod period, {required String count}) =>
      StatementTotals(
        period: period,
        asOf: DateTime.utc(2026, 12, 10),
        snapshot: 'a' * 64,
        opening: '100',
        credits: '0',
        debits: '100',
        closing: '0',
        withdrawal: '0',
        compliance: '0',
        count: count,
      );

  test('statement download keeps the server file and its digest', () async {
    final sha = 'ab' * 32;
    var rejected = false;
    var calls = 0;
    final client = ApiClient(
      baseUrl: 'https://test.invalid',
      token: 'test',
      onSessionRejected: () => rejected = true,
      httpClient: MockClient((request) async {
        expect(request.method, 'GET');
        expect(request.headers['Authorization'], 'Bearer test');
        expect(request.url.path, '/api/v1/me/wallet/statement');
        final format = request.url.queryParameters['format'];
        expect(request.url.queryParameters['from'], '2026-12-01');
        expect(request.url.queryParameters['through'], '2026-12-31');
        calls++;
        if (calls == 1) {
          expect(format, 'csv');
          return http.Response.bytes(
            [9, 8, 7],
            200,
            headers: {'x-statement-sha256': sha},
          );
        }
        if (calls == 2) {
          expect(format, 'pdf');
          return http.Response('{"code":"statement_too_large"}', 422);
        }
        expect(format, 'csv');
        return http.Response('', 401);
      }),
    );
    addTearDown(client.close);
    final api = InvestorApi(client);
    expect(
      await api.walletStatement(
        from: '2026-12-01',
        through: '2026-12-31',
        format: 'csv',
      ),
      [9, 8, 7],
    );
    await expectLater(
      api.walletStatement(
        from: '2026-12-01',
        through: '2026-12-31',
        format: 'pdf',
      ),
      throwsA(
        isA<ApiException>().having(
          (error) => error.code,
          'code',
          'statement_too_large',
        ),
      ),
    );
    await expectLater(
      api.walletStatement(
        from: '2026-12-01',
        through: '2026-12-31',
        format: 'csv',
      ),
      throwsA(
        isA<ApiException>().having((error) => error.status, 'status', 401),
      ),
    );
    expect(rejected, isTrue);
    await expectLater(
      api.walletStatement(
        from: '2026-12-01',
        through: '2026-12-31',
        format: 'zip',
      ),
      throwsArgumentError,
    );
  });

  test(
    'statement download rejects a digest that is not lowercase hex',
    () async {
      final client = ApiClient(
        baseUrl: 'https://test.invalid',
        token: 'test',
        httpClient: MockClient(
          (request) async => http.Response.bytes(
            [1],
            200,
            headers: {'x-statement-sha256': 'AB' * 32},
          ),
        ),
      );
      addTearDown(client.close);
      await expectLater(
        InvestorApi(client).walletStatement(
          from: '2026-12-01',
          through: '2026-12-31',
          format: 'csv',
        ),
        throwsA(
          isA<ApiException>().having(
            (error) => error.code,
            'code',
            'statement_unavailable',
          ),
        ),
      );
    },
  );

  testWidgets('download is offered only for a reconciled unfiltered period', (
    tester,
  ) async {
    final period = StatementPeriod.parse('2026-12-10', '2026-12-10')!;
    var complete = true;
    String? forcedKind;
    final bloc = WalletStatementBloc(({
      limit,
      before,
      kind,
      direction,
      period,
    }) async {
      final filtered = kind != null || direction != null;
      return WalletTransactions(
        items: [row(3, amount: '-100')],
        nextCursor: complete || filtered ? null : id(3),
        totals: period == null
            ? null
            : reconciled(period, count: complete || filtered ? '1' : '2'),
      );
    });
    addTearDown(bloc.close);
    var calls = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: WalletStatementView(
              bloc: bloc,
              onExport: (from, through, format) async {
                calls++;
                expect(from, period.from);
                expect(through, period.through);
                expect(format, 'csv');
                throw ApiException(422, 'statement_too_large');
              },
            ),
          ),
        ),
      ),
    );
    expect(find.text('Download CSV'), findsNothing);
    bloc.add(WalletStatementFilterChanged(period: period));
    await tester.pumpAndSettle();
    expect(find.text('Download CSV'), findsOneWidget);
    expect(find.text('Download PDF'), findsOneWidget);
    expect(
      find.textContaining('server statement for the whole period'),
      findsOneWidget,
    );
    await tester.ensureVisible(find.text('Download CSV'));
    await tester.tap(find.text('Download CSV'));
    await tester.pumpAndSettle();
    expect(calls, 1);
    expect(
      find.text('This period is too large to download in one file.'),
      findsOneWidget,
    );
    complete = false;
    bloc.add(const WalletStatementRefreshRequested());
    await tester.pumpAndSettle();
    expect(find.text('Download CSV'), findsNothing);
    expect(
      find.text(
        'Load the remaining journals before downloading the statement.',
      ),
      findsOneWidget,
    );
    forcedKind = 'funding';
    bloc.add(WalletStatementFilterChanged(period: period, kind: forcedKind));
    await tester.pumpAndSettle();
    expect(find.text('Download CSV'), findsNothing);
    expect(
      find.text(
        'Load the remaining journals before downloading the statement.',
      ),
      findsNothing,
    );
  });
}
