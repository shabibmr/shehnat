import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/portfolio/presentation/holding_filter.dart';
import 'package:shehnat_investor/participation/data.dart';

import 'participation_fixtures.dart';

PortfolioData page(List<String> statuses, {bool more = false}) =>
    PortfolioData.fromJson({
      'items': [
        for (final status in statuses)
          {...holdingFixture(), 'status': status, 'listing_version_id': status},
      ],
      'hasMore': more,
    });

void main() {
  final stale = throwsA(
    isA<ApiException>().having(
      (e) => e.code,
      'code',
      'financial_snapshot_changed',
    ),
  );

  test('same listing with distinct revisions remains separate, gaps and overlaps invalidate pagination', () {
    final first = page(['live'], more: true);
    expect(first.append(page(['completed'])).items.length, 2);
    expect(() => first.append(page(['live'])), stale);
    expect(() => first.append(page([])), stale);
    expect(() => first.append(page(['completed', 'completed'])), stale);
  });

  test('repeated contribution and missing continuation require refresh', () {
    final first = HoldingData.fromJson({...holdingFixture(), 'hasMore': true});
    expect(() => first.append(HoldingData.fromJson(holdingFixture())), stale);
    expect(
      () => first.append(
        HoldingData.fromJson({...holdingFixture(), 'contributions': []}),
      ),
      stale,
    );
  });

  testWidgets(
    'listing filters survive pagination and never classify unfamiliar states as settlement',
    (tester) async {
      Widget view(PortfolioData portfolio) => MaterialApp(
        home: Scaffold(
          body: HoldingFilter(
            portfolio: portfolio,
            tile: (holding) => Text('row-${holding.status}'),
          ),
        ),
      );
      final first = page(['live', 'completed', 'unknown'], more: true);
      await tester.pumpWidget(view(first));
      await tester.tap(find.text('Cancelled'));
      await tester.pumpAndSettle();
      expect(find.textContaining('No matching holdings'), findsOneWidget);
      expect(find.textContaining('Filters apply'), findsOneWidget);
      await tester.pumpWidget(view(first.append(page(['cancelled']))));
      expect(find.text('row-cancelled'), findsOneWidget);
      expect(find.text('row-live'), findsNothing);
      for (final entry in {
        'Active': 'live',
        'Completed': 'completed',
        'Other': 'unknown',
      }.entries) {
        await tester.tap(find.text(entry.key));
        await tester.pumpAndSettle();
        expect(find.text('row-${entry.value}'), findsOneWidget);
        expect(find.textContaining('row-'), findsOneWidget);
      }
      await tester.tap(find.text('All'));
      await tester.pumpAndSettle();
      expect(find.textContaining('row-'), findsNWidgets(4));
    },
  );
}
