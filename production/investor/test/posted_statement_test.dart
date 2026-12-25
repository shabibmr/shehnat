import 'package:shehnat_investor/features/portfolio/presentation/posted_allocation_figures.dart';
import 'package:shehnat_investor/features/portfolio/presentation/payout_figures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/portfolio/presentation/posted_statement.dart';
import 'package:shehnat_investor/participation/data.dart';
import 'package:shehnat_investor/theme/shehnat_theme.dart';

import 'participation_fixtures.dart';

String _token(String digit) => List.filled(64, digit).join();

Map<String, dynamic> _row({String id = 'allocation-1'}) => {
  'allocation_id': id,
  'listing_id': fixtureListingId,
  'listing_version_id': 'version-1',
  'contribution_id': 'contribution-1',
  'capital_cents': '5000',
  'profit_loss_cents': '-101',
  'payout_cents': '4899',
  'posted_at': '2026-12-10T10:00:00Z',
};

PostedReturnsSummary _summary({
  String count = '1',
  String capital = '5000',
  String profit = '-101',
  String payout = '4899',
  String digit = 'a',
}) => PostedReturnsSummary.fromJson({
  'allocationCount': count,
  'capitalCents': capital,
  'profitLossCents': profit,
  'payoutCents': payout,
  'snapshot': _token(digit),
});

PostedReturns _page({
  bool hasMore = false,
  String? digit = 'a',
  List<Map<String, dynamic>>? items,
}) => PostedReturns.fromJson({
  'items': items ?? [_row()],
  'hasMore': hasMore,
  if (digit != null) 'snapshot': _token(digit),
});

void main() {
  test('a complete posted page agrees with the account statement', () {
    expect(
      postedStatementAgreement(_summary(), _page()),
      PostedStatementAgreement.matches,
    );
  });

  test('a missing snapshot or a partial page is not the account statement', () {
    expect(
      postedStatementAgreement(_summary(), _page(digit: null)),
      PostedStatementAgreement.partial,
    );
    expect(
      postedStatementAgreement(
        _summary(count: '2', capital: '10000', profit: '-202', payout: '9798'),
        _page(hasMore: true),
      ),
      PostedStatementAgreement.partial,
    );
  });

  test(
    'a changed snapshot or a complete mismatch hides reliance on the page',
    () {
      expect(
        postedStatementAgreement(_summary(), _page(digit: 'b')),
        PostedStatementAgreement.conflict,
      );
      expect(
        postedStatementAgreement(
          _summary(capital: '6000', profit: '-101', payout: '5899'),
          _page(),
        ),
        PostedStatementAgreement.conflict,
      );
    },
  );

  test('posted statement identity fails closed', () {
    expect(
      () => _summary(count: '0', capital: '1', profit: '-1', payout: '0'),
      throwsFormatException,
    );
    expect(
      () => PostedReturnsSummary.fromJson({
        'allocationCount': 1,
        'capitalCents': '5000',
        'profitLossCents': '-101',
        'payoutCents': '4899',
        'snapshot': _token('a'),
      }),
      throwsFormatException,
    );
    expect(() => _summary(payout: '4898'), throwsFormatException);
    final empty = _summary(count: '0', capital: '0', profit: '0', payout: '0');
    expect(empty.allocationCount, '0');
    expect(
      postedStatementAgreement(
        empty,
        _page(items: const <Map<String, dynamic>>[]),
      ),
      PostedStatementAgreement.matches,
    );
  });

  test(
    'repository summary matches the posted page and rejects a stale snapshot',
    () async {
      final journey = InvestorFixture()..statementJourney = true;
      final journeyClient = journey.client();
      addTearDown(journeyClient.close);
      final posted = InvestorReadRepository(InvestorApi(journeyClient));
      final summary = await posted.postedReturnsSummary();
      final page = await posted.postedReturns();
      expect(summary.allocationCount, '1');
      expect(summary.profitLossCents, '-101');
      expect(
        postedStatementAgreement(summary, page),
        PostedStatementAgreement.matches,
      );
      await expectLater(
        posted.postedReturnsSummary(snapshot: _token('c')),
        throwsA(
          isA<ApiException>().having(
            (error) => error.code,
            'code',
            'financial_snapshot_changed',
          ),
        ),
      );

      final emptyFixture = InvestorFixture();
      final emptyClient = emptyFixture.client();
      addTearDown(emptyClient.close);
      final emptyRepo = InvestorReadRepository(InvestorApi(emptyClient));
      final emptySummary = await emptyRepo.postedReturnsSummary();
      final emptyPage = await emptyRepo.postedReturns();
      expect(emptySummary.capitalCents, '0');
      expect(emptySummary.profitLossCents, '0');
      expect(emptySummary.payoutCents, '0');
      expect(
        postedStatementAgreement(emptySummary, emptyPage),
        PostedStatementAgreement.matches,
      );
    },
  );

  testWidgets('matched history shows posted rows and a conflict hides them', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        PostedSettlementView(
          summary: _summary(),
          returns: _page(),
          showHistory: true,
        ),
      ),
    );
    // The total and the one row.
    expect(find.text(r'Capital $50.00 · Loss $1.01'), findsNWidgets(2));
    expect(find.text(r'$48.99'), findsNWidgets(2));
    expect(find.text('10-12-2026'), findsOneWidget);
    expect(find.byType(PostedAllocationFigures), findsOneWidget);

    await tester.pumpWidget(
      _wrap(
        PostedSettlementView(
          summary: _summary(digit: 'b'),
          returns: _page(),
          showHistory: true,
        ),
      ),
    );
    expect(
      find.text(
        'These records do not match your statement yet. Refresh before relying on them.',
      ),
      findsOneWidget,
    );
    expect(find.text(r'Capital $50.00 · Loss $1.01'), findsOneWidget);
    expect(find.text(r'$48.99'), findsOneWidget);
    expect(find.byType(PostedAllocationFigures), findsNothing);
  });

  testWidgets('authoritative allocations survive an empty legacy page',(tester)async{
    await tester.pumpWidget(_wrap(PostedSettlementView(
      summary:_summary(),returns:_page(digit:null,items:[]),showHistory:true)));
    expect(find.text('No posted settlements'),findsNothing);
    expect(find.text(r'Capital $50.00 · Loss $1.01'), findsOneWidget);
    expect(find.text(r'$48.99'), findsOneWidget);
    expect(find.byType(PostedAllocationFigures), findsNothing);
    expect(tester.takeException(),isNull);
  });

  testWidgets('an empty posted statement does not invent zero amounts', (
    tester,
  ) async {
    final summary = _summary(
      count: '0',
      capital: '0',
      profit: '0',
      payout: '0',
    );
    Widget view({required bool showEmpty}) => _wrap(
      PostedSettlementView(
        summary: summary,
        returns: _page(items: const <Map<String, dynamic>>[]),
        showHistory: true,
        showEmpty: showEmpty,
      ),
    );
    // Nothing to show takes no space, except on the screen opened for it.
    await tester.pumpWidget(view(showEmpty: false));
    expect(find.byType(Text), findsNothing);
    await tester.pumpWidget(view(showEmpty: true));
    expect(find.text('No posted settlements'), findsOneWidget);
    expect(find.textContaining('\$0.00'), findsNothing);
  });

  testWidgets('a result with no profit or loss names only the capital', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        const PayoutFigures(
          payoutCents: '5000',
          capitalCents: '5000',
          profitLossCents: '0',
        ),
      ),
    );
    expect(find.text(r'Capital $50.00'), findsOneWidget);
  });
}

Widget _wrap(Widget child) => MaterialApp(
  theme: shehnatLightTheme(),
  home: Scaffold(body: SingleChildScrollView(child: child)),
);
