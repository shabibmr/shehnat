import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/portfolio/domain/listing_group.dart';
import 'package:shehnat_investor/features/portfolio/presentation/holding_filter.dart';
import 'package:shehnat_investor/features/portfolio/presentation/portfolio_overview.dart';
import 'package:shehnat_investor/participation/data.dart';

import 'participation_fixtures.dart';
import 'information_assertions.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

Map<String, dynamic> row(String revision, String status, String gross, String refund) => {
  ...holdingFixture(),
  'listing_version_id': revision,
  'status': status,
  'contributed_cents': gross,
  'refunded_cents': refund,
};

final snapshot = List.filled(64, 'a').join();
final summary = {
  'contributedCents': '9007199254745993',
  'refundedCents': '102',
  'holdingCount': '2',
  'statusCounts': {'live': '1', 'completed': '0', 'other': '1'},
};

PortfolioData page(List<Map<String, dynamic>> rows, {required bool more,
    Map<String, dynamic>? totals, bool authoritative = true}) => PortfolioData.fromJson({
  'items': rows,
  'hasMore': more,
  if (authoritative) 'snapshot': snapshot,
  if (authoritative) 'summary': totals ?? summary,
});

void main() {
  final a = row('v1', 'live', '9007199254740993', '1');
  final b = row('v2', 'cancelled', '5000', '101');
  final stale = throwsA(isA<ApiException>().having(
    (error) => error.code, 'code', 'financial_snapshot_changed'));

  test('exact-cent version-aware account reconciliation across pages', () {
    final first = page([a], more: true)..validatePage(offset: 0);
    final next = page([b], more: false)..validatePage(offset: 1);
    final complete = first.append(next);
    expect(complete.loadedContributedCents, '9007199254745993');
    expect(complete.loadedRefundedCents, '102');
    expect(complete.items.first.netContributedCents, '9007199254740992');
    expect(complete.items.map((item) => item.versionId), ['v1', 'v2']);
  });

  test('duplicate first-page holding and contradictory totals fail closed', () {
    expect(() => page([a, a], more: false), stale);
    expect(() => page([a], more: false).validatePage(offset: 0), stale);
    expect(() => page([], more: true).validatePage(offset: 0), stale);
    expect(() => page([a], more: true, totals: {
      ...summary, 'contributedCents': '1000',
    }).validatePage(offset: 0), stale);
    expect(() => page([a], more: true, totals: {
      ...summary, 'statusCounts': {'live': '0', 'completed': '1', 'other': '1'},
    }).validatePage(offset: 0), stale);
    expect(() => page([a], more: true).append(
      page([row('v2', 'cancelled', '5000', '100')], more: false)), stale);
  });

  test('impossible holding and refund amounts are rejected', () {
    expect(() => Holding.fromJson(row('v1', 'live', '100', '101')), throwsFormatException);
    expect(() => Holding.fromJson(row('v1', 'live', '100', '-1')), throwsFormatException);
    expect(() => PortfolioSummary.fromJson({
      ...summary, 'contributedCents': '100', 'refundedCents': '101',
    }), throwsFormatException);
  });

  testWidgets('portfolio summary remains account-wide even when filter is selected', (tester) async {
    final first = page([a], more: true)..validatePage(offset: 0);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(
      child: Column(children: [
        PortfolioOverview(portfolio: first),
        HoldingFilter(portfolio: first, initialGroup: ListingGroup.completed,
          tile: (holding) => Text(holding.versionId!)),
      ]),
    ))));
    expect(find.text('Account-wide portfolio summary'), findsOneWidget);
    expect(find.text('Account holdings: 2'), findsOneWidget);
    expect(find.text('Holdings shown: 1'), findsOneWidget);
    expectMetric(tester, 'Cancelled and other listing statuses', '1', count: 1);
    final card = tester.widget<ShehnatSummaryCard>(find.byType(ShehnatSummaryCard));
    expect(card.primary.value, r'$90,071,992,547,458.91');
    expectMetric(tester, 'Recorded contributions', r'$90,071,992,547,459.93', count: 1);
    expectMetric(tester, 'Recorded refunds', r'$1.02', count: 1);
    expect(find.text('v1'), findsNothing);
    expect(ListingGroup.fromQuery('cancelled'), ListingGroup.completed);
    expect(ListingGroup.fromQuery('settled'), ListingGroup.ongoing);
  });

  testWidgets('legacy totals are explicitly loaded-only', (tester) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: PortfolioOverview(
      portfolio: page([b], more: false, authoritative: false),
    ))));
    expect(find.text('Loaded holdings summary'), findsOneWidget);
    expect(find.text('Loaded records only; account-wide totals are unavailable.'), findsNothing);
    expect(find.textContaining('Account holdings:'), findsNothing);
  });
}
