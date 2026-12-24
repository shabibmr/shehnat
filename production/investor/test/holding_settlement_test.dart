import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/features/portfolio/presentation/holding_filter.dart';
import 'package:shehnat_investor/features/portfolio/presentation/holding_settlement.dart';
import 'package:shehnat_investor/features/portfolio/presentation/posted_statement.dart';
import 'package:shehnat_investor/participation/data.dart';
import 'package:shehnat_investor/theme/shehnat_theme.dart';

import 'information_assertions.dart';
import 'participation_fixtures.dart';

String _token(String digit) => List.filled(64, digit).join();

Holding _holding({String status = 'live', String refunded = '0', String? version = 'version-1'}) =>
    Holding.fromJson({
      ...holdingFixture(),
      'status': status,
      'refunded_cents': refunded,
      'listing_version_id': version,
    });

Map<String, dynamic> _row(String id, String profit, {String? version = 'version-1'}) => {
  'allocation_id': id,
  'listing_id': fixtureListingId,
  'listing_version_id': version,
  'contribution_id': 'contribution-$id',
  'capital_cents': '5000',
  'profit_loss_cents': profit,
  'payout_cents': '${5000 + int.parse(profit)}',
  'posted_at': '2026-12-10T10:00:00Z',
};

PostedReturns _returns(List<Map<String, dynamic>> rows, {bool more = false}) =>
    PostedReturns.fromJson({'items': rows, 'hasMore': more, 'snapshot': _token('a')});

PostedReturnsSummary _summary(List<Map<String, dynamic>> rows, {int unloaded = 0, String digit = 'a'}) {
  int sum(String key) => rows.fold(0, (t, r) => t + int.parse(r[key] as String));
  return PostedReturnsSummary.fromJson({
    'allocationCount': '${rows.length + unloaded}',
    'capitalCents': '${sum('capital_cents') + 5000 * unloaded}',
    'profitLossCents': '${sum('profit_loss_cents')}',
    'payoutCents': '${sum('payout_cents') + 5000 * unloaded}',
    'snapshot': _token(digit),
  });
}

Future<void> _show(WidgetTester tester, Widget child) => tester.pumpWidget(
  MaterialApp(
    theme: shehnatLightTheme(),
    home: Scaffold(body: SingleChildScrollView(child: child)),
  ),
);

Future<void> _settlement(
  WidgetTester tester,
  Holding holding,
  List<Map<String, dynamic>> rows, {
  bool more = false,
  String digit = 'a',
}) => _show(
  tester,
  HoldingSettlement(
    holding: holding,
    summary: _summary(rows, unloaded: more ? 1 : 0, digit: digit),
    returns: _returns(rows, more: more),
  ),
);

void main() {
  testWidgets('settled profit and loss keep exact cents and are named alike', (tester) async {
    await _settlement(tester, _holding(status: 'completed'), [_row('a', '-101'), _row('b', '202')]);
    expectMetric(tester, 'Recorded payout', r'$48.99', count: 1);
    expectMetric(tester, 'Recorded payout', r'$52.02', count: 1);
    expect(find.text('Loss'), findsOneWidget);
    expect(find.text('Profit'), findsOneWidget);
    // Rows are never added up on the device.
    expect(find.text(r'$101.01'), findsNothing);
  });

  testWidgets('active, completed and cancelled holdings without a settlement', (tester) async {
    await _settlement(tester, _holding(), []);
    expect(find.text('Pending settlement'), findsOneWidget);
    for (final status in ['completed', 'cancelled']) {
      await _settlement(tester, _holding(status: status, refunded: '5000'), []);
      expect(find.text('No settlement has been posted for this investment.'), findsOneWidget);
      expect(find.text('Pending settlement'), findsNothing);
    }
    expect(find.textContaining(r'$'), findsNothing);
  });

  testWidgets('nothing is called unsettled unless the whole history agrees', (tester) async {
    await _settlement(tester, _holding(), [_row('a', '5', version: 'version-2')], more: true);
    expect(find.textContaining('Not found in the settlement records loaded so far'), findsOneWidget);
    // Another revision settled; this one did not.
    await _settlement(tester, _holding(), [_row('a', '5', version: 'version-2')]);
    expect(find.text('Pending settlement'), findsOneWidget);
    // A record or holding with no revision cannot be matched.
    for (final (holding, version) in [(_holding(), null), (_holding(version: null), 'version-1')]) {
      await _settlement(tester, holding, [_row('a', '5', version: version)]);
      expect(find.textContaining('can’t confirm whether this investment'), findsOneWidget);
      expect(find.textContaining(r'$'), findsNothing);
    }
  });

  testWidgets('a changed snapshot hides the holding figures', (tester) async {
    await _settlement(tester, _holding(), [_row('a', '-101')], digit: 'b');
    expect(find.textContaining('do not match your statement yet'), findsOneWidget);
    expect(find.textContaining(r'$'), findsNothing);
  });

  testWidgets('posted history opens the exact revision; drift keeps only the summary loss', (tester) async {
    final opened = <(String, String?)>[];
    final rows = [_row('a', '-101', version: 'version-old')];
    Widget view(String digit) => PostedSettlementView(
      summary: _summary(rows, digit: digit),
      returns: _returns(rows),
      showHistory: true,
      onOpenHolding: (id, version) => opened.add((id, version)),
    );
    await _show(tester, view('a'));
    final open = find.text('View contribution').last;
    await tester.ensureVisible(open);
    await tester.tap(open);
    expect(opened, [(fixtureListingId, 'version-old')]);
    await _show(tester, view('b'));
    expectMetric(tester, 'Posted profit / loss', r'-$1.01', count: 1);
    expect(find.text('Loss'), findsOneWidget);
    expect(find.text('View contribution'), findsNothing);
  });

  testWidgets('filters state the server total and say when the list is partial', (tester) async {
    Map<String, dynamic> item(String status) => {
      ...holdingFixture(), 'status': status, 'listing_version_id': status,
    };
    PortfolioData page(List<String> statuses, {required bool more}) => PortfolioData.fromJson({
      'items': statuses.map(item).toList(),
      'hasMore': more,
      'snapshot': _token('a'),
      'summary': {
        'contributedCents': '20000',
        'refundedCents': '0',
        'holdingCount': '4',
        'statusCounts': {'live': '2', 'completed': '1', 'other': '1'},
      },
    });
    Widget filter(PortfolioData data) =>
        HoldingFilter(portfolio: data, tile: (h) => Text('row-${h.versionId}'));
    await _show(tester, filter(page(['live', 'completed'], more: true)));
    expect(find.text('Showing 2 of 4'), findsOneWidget);
    expect(find.text('This list is only partly loaded: 2 of 4. Load more to see the rest.'), findsOneWidget);
    await tester.tap(find.text('Active'));
    await tester.pumpAndSettle();
    expect(find.text('Showing 1 of 2'), findsOneWidget);
    await tester.tap(find.text('Completed'));
    await tester.pumpAndSettle();
    expect(find.text('Showing 1 of 1'), findsOneWidget);
    // The server has one joint count for these two, so no total is claimed.
    await tester.tap(find.text('Cancelled'));
    await tester.pumpAndSettle();
    expect(find.text('Showing 0'), findsOneWidget);
  });
}
