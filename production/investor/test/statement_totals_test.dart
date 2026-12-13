import 'package:flutter_test/flutter_test.dart';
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
    expect(find.text('USD 90071992547412.93'), findsOneWidget);
    expect(find.text('USD 0.05'), findsOneWidget);
    expect(find.text('USD 0.06'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
