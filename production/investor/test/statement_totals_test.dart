import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'information_assertions.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/wallet_statement/domain/statement_period.dart';
import 'package:shehnat_investor/features/wallet_statement/presentation/bloc/wallet_statement_bloc.dart';
import 'package:shehnat_investor/features/wallet_statement/presentation/bloc/wallet_statement_event.dart';
import 'package:shehnat_investor/features/wallet_statement/presentation/statement_totals_panel.dart';
import 'package:shehnat_investor/models/records.dart';

import 'wallet_statement_bloc_test.dart' show id, row, settled;

final period = StatementPeriod.parse('2026-12-10', '2026-12-10')!;
final summary = <String, dynamic>{
  'from': period.from,
  'through': period.through,
  'currency': 'USD',
  'asOf': '2026-12-11T00:00:00Z',
  'openingCents': '9007199254740993',
  'creditsCents': '400',
  'debitsCents': '100',
  'closingCents': '9007199254741293',
  'withdrawalHoldCents': '5',
  'complianceHoldCents': '6',
  'journalCount': '2',
  'snapshot': 'a' * 64,
};
WalletTransactions read(Map<String, dynamic> changes) =>
    WalletTransactions.fromJson({
      'items': [],
      'nextCursor': null,
      'summary': {...summary, ...changes},
    });

void main() {
  test('dated statement without authoritative totals fails closed', () async {
    final bloc = WalletStatementBloc(({limit, before, kind, direction, period}) async =>
      WalletTransactions(items: [row(3)], nextCursor: null));
    addTearDown(bloc.close);
    final result = await settled(bloc, WalletStatementFilterChanged(period: period));
    expect(result.items, isEmpty);
    expect(result.totals, isNull);
    expect(result.error, isA<ApiException>());
  });

  test('exact cents, date, count, snapshot and hold fields are validated', () {
    expect(read({}).totals!.closing, '9007199254741293');
    for (final invalid in <Map<String, dynamic>>[
      {'currency': 'AED'},
      {'creditsCents': 400},
      {'closingCents': '9007199254741294'},
      {'journalCount': '0'},
      {'snapshot': 'bad'},
      {'withdrawalHoldCents': '-1'},
      {'from': '2026-02-30'},
      {'asOf': '2026-12-10'},
    ]) {
      expect(() => read(invalid), throwsFormatException);
    }
  });
  test('terminal reconciliation fails closed on changed snapshot, vanished page or mismatched journal sums', () async {
    for (final scenario in ['valid', 'changed', 'missing', 'amount']) {
      final bloc = WalletStatementBloc(({
        limit,
        before,
        kind,
        direction,
        period,
      }) async {
        if (before == null) {
          return WalletTransactions(
            items: [row(3)],
            nextCursor: id(3),
            totals: read({}).totals,
          );
        }
        return WalletTransactions(
          items: [
            if (scenario != 'missing')
              row(2, amount: scenario == 'amount' ? '399' : '400'),
          ],
          nextCursor: null,
          totals: read({
            'asOf': '2026-12-12T00:00:00Z',
            if (scenario == 'changed') 'snapshot': 'b' * 64,
          }).totals,
        );
      });
      addTearDown(bloc.close);
      final first = await settled(
        bloc,
        WalletStatementFilterChanged(period: period),
      );
      expect(first.totals!.count, '2');
      final next = await settled(bloc, const WalletStatementMoreRequested());
      if (scenario == 'valid') {
        expect(next.items.length, 2);
        expect(next.totals!.closing, '9007199254741293');
      } else {
        expect(next.items, isEmpty);
        expect(next.totals, isNull);
        expect(next.error, isA<ApiException>());
      }
    }
  });
  test(
    'filtered debit rows preserve whole-period totals and denial clears them',
    () async {
      final bloc = WalletStatementBloc(({
        limit,
        before,
        kind,
        direction,
        period,
      }) async {
        if (direction == null) throw ApiException(403, 'denied');
        return WalletTransactions(
          items: [row(3)],
          nextCursor: null,
          totals: read({}).totals,
        );
      });
      addTearDown(bloc.close);
      final filtered = await settled(
        bloc,
        WalletStatementFilterChanged(period: period, direction: 'debit'),
      );
      expect(filtered.totals!.credits, '400');
      final denied = await settled(
        bloc,
        WalletStatementFilterChanged(period: period),
      );
      expect(denied.totals, isNull);
      expect(denied.items, isEmpty);
    },
  );
  test('filtered and partial pages cannot exceed period credit or debit totals', () async {
    for (final scenario in ['credit', 'debit', 'kind', 'partial']) {
      final bloc = WalletStatementBloc(({
        limit,
        before,
        kind,
        direction,
        period,
      }) async {
        final rows = switch (scenario) {
          'credit' => [row(3, amount: '401')],
          'debit' => [row(3, amount: '-101')],
          'kind' => [row(3, amount: '401')],
          _ => [row(3, amount: '401')],
        };
        return WalletTransactions(
          items: rows,
          nextCursor: scenario == 'partial' ? id(3) : null,
          totals: read({}).totals,
        );
      });
      addTearDown(bloc.close);
      final result = await settled(
        bloc,
        WalletStatementFilterChanged(
          period: period,
          kind: scenario == 'kind' ? 'funding' : null,
          direction: scenario == 'credit' || scenario == 'debit'
              ? scenario
              : null,
        ),
      );
      expect(result.items, isEmpty, reason: scenario);
      expect(result.totals, isNull);
      expect(result.error, isA<ApiException>());
    }
  });

  test('filtered accumulation and direction-only completion reconcile exactly', () async {
    for (final scenario in ['valid', 'exceeds', 'missing']) {
      final bloc = WalletStatementBloc(({
        limit,
        before,
        kind,
        direction,
        period,
      }) async {
        if (before == null) {
          return WalletTransactions(
            items: [row(3, amount: '200')],
            nextCursor: id(3),
            totals: read({}).totals,
          );
        }
        return WalletTransactions(
          items: [row(2, amount: switch (scenario) {
            'exceeds' => '201',
            'missing' => '199',
            _ => '200',
          })],
          nextCursor: null,
          totals: read({}).totals,
        );
      });
      addTearDown(bloc.close);
      final first = await settled(
        bloc,
        WalletStatementFilterChanged(period: period, direction: 'credit'),
      );
      expect(first.items.length, 1);
      final result = await settled(bloc, const WalletStatementMoreRequested());
      if (scenario == 'valid') {
        expect(result.items.length, 2);
        expect(result.error, isNull);
      } else {
        expect(result.items, isEmpty, reason: scenario);
        expect(result.totals, isNull);
        expect(result.error, isA<ApiException>());
      }
    }
  });

  test('dated pages reject non-descending ids and overlapping cursor boundaries', () async {
    for (final scenario in ['unordered', 'overlap', 'above']) {
      final bloc = WalletStatementBloc(({
        limit,
        before,
        kind,
        direction,
        period,
      }) async {
        if (scenario == 'unordered') {
          return WalletTransactions(
            items: [row(2, amount: '400'), row(3)],
            nextCursor: null,
            totals: read({}).totals,
          );
        }
        if (before == null) {
          return WalletTransactions(
            items: [row(3)],
            nextCursor: id(3),
            totals: read({}).totals,
          );
        }
        return WalletTransactions(
          items: [row(scenario == 'overlap' ? 3 : 4, amount: '400')],
          nextCursor: null,
          totals: read({}).totals,
        );
      });
      addTearDown(bloc.close);
      final first = await settled(
        bloc,
        WalletStatementFilterChanged(period: period),
      );
      final result = scenario == 'unordered'
          ? first
          : await settled(bloc, const WalletStatementMoreRequested());
      expect(result.items, isEmpty, reason: scenario);
      expect(result.nextCursor, isNull);
      expect(result.totals, isNull);
      expect(result.error, isA<ApiException>());
    }
  });

  testWidgets('period panel separates holds and wraps on compact screens', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: SizedBox(
              width: 300,
              child: StatementTotalsPanel(totals: read({}).totals!),
            ),
          ),
        ),
      ),
    );
    final card = tester.widget<ShehnatSummaryCard>(find.byType(ShehnatSummaryCard));
    expect(card.primary.label, 'Closing balance to date');
    expect(card.primary.value, r'$90,071,992,547,412.93');
    expectMetric(tester, 'Withdrawal holds', r'$0.05', count: 1);
    expectMetric(tester, 'Compliance holds', r'$0.06', count: 1);
    expect(find.text(read({}).totals!.snapshot, findRichText: true), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
