import 'package:flutter/foundation.dart' show Key;
import 'package:shehnat_investor/l10n/instant_format.dart';
import 'package:flutter_test/flutter_test.dart';

import 'participation_fixtures.dart';
import 'information_assertions.dart';
import 'participation_test.dart' show start, reveal;

void main() {
  testWidgets(
    'opportunity shows authorized operational plan separately from approved review',
    (tester) async {
      final f = InvestorFixture()
        ..progressScheduleFields = {
          'originalCycleDays': 30,
          'effectiveCycleDays': 45,
          'schedule': {
            'originalCycleDays': 30,
            'effectiveCycleDays': 45,
            'fundedAt': '2026-10-01T00:00:00Z',
            'revisedExpectedAt': '2026-11-15T00:00:00Z',
            'late': true,
          },
          'shipments': [
            {
              'number': 1,
              'name': 'Approved operational shipment',
              'plannedStartDays': 0,
              'stage': 1,
              'milestones': [
                {'stage': 1, 'recordedAt': '2026-10-02T00:00:00Z'},
              ],
            },
          ],
        };
      final router = await start(tester, f);
      router.go('/shipments/$fixtureListingId');
      await tester.pumpAndSettle();
      await openTracking(tester);
      expect(
        find.text(
          'Current operational information is read separately from the investment review. It does not establish the reviewed terms revision or a settlement date.',
        ),
        findsNothing,
      );
      expect(find.text('The shipment is overdue.'), findsOneWidget);
      expect(
        find.text(
          'Operational completion is not a settlement or payment date.',
        ),
        findsNothing,
      );
      expect(
        find.text(
          'Expected operational completion · ${formatDateText('2026-11-15T00:00:00Z')}',
        ),
        findsOneWidget,
      );
      expect(find.text('Collection information unavailable.'), findsOneWidget);
      expect(find.text('Approved operational shipment'), findsOneWidget);
      expect(
        find.text('Goods purchased\n${shown(tester, '2026-10-02T00:00:00Z')}'),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('opportunity-tab-financials')));
      await tester.pumpAndSettle();
      expectMetric(tester, 'Estimated Net Profit', r'$188.00', count: 1);
      await reveal(tester, find.text('Profit Breakdown'));
      await reveal(tester, find.text('Gross Profit'));
      expect(find.text('Gross Profit'), findsOneWidget);
      expect(find.text(r'$200.00'), findsWidgets);
      expect(find.text('Estimated Service Fee'), findsOneWidget);
      expect(find.text(r'$12.00'), findsOneWidget);
      expect(find.text('Whole shipment'), findsNothing);
      expect(f.postedKeys, isEmpty);
    },
  );

  testWidgets('opportunity does not infer an unfunded forecast or milestones', (
    tester,
  ) async {
    final f = InvestorFixture()
      ..progressScheduleFields = {
        'originalCycleDays': 30,
        'effectiveCycleDays': 45,
        'schedule': {
          'originalCycleDays': 30,
          'effectiveCycleDays': 45,
          'fundedAt': null,
          'revisedExpectedAt': null,
          'late': false,
        },
        'shipments': [
          {
            'number': 1,
            'name': 'Unfunded shipment',
            'plannedStartDays': 0,
            'stage': 0,
            'milestones': [],
          },
        ],
      };
    final router = await start(tester, f);
    router.go('/shipments/$fixtureListingId');
    await tester.pumpAndSettle();
    await openTracking(tester);
    expect(
      find.text('Funding-based shipment forecast unavailable.'),
      findsOneWidget,
    );
    expect(
      find.textContaining('Expected operational completion'),
      findsNothing,
    );
    expect(
      find.text('No recorded milestones for this shipment.'),
      findsOneWidget,
    );
    expect(f.postedKeys, isEmpty);
  });

  testWidgets('an investor sees shipment tracking before the terms', (
    tester,
  ) async {
    final f = InvestorFixture()
      ..progressScheduleFields = {
        'shipments': [
          {
            'number': 1,
            'name': 'Tracked shipment',
            'plannedStartDays': 0,
            'stage': 1,
            'milestones': [
              {'stage': 1, 'recordedAt': '2026-10-02T00:00:00Z'},
            ],
          },
        ],
      };
    final router = await start(tester, f);
    router.go('/shipments/$fixtureListingId');
    await tester.pumpAndSettle();
    await reveal(tester, find.text('Shipment tracking'));
    expect(find.text('Tracked shipment'), findsNothing);
    expect(find.text('Shipment tracking'), findsOneWidget);
    expect(find.text('Deal Amount'), findsNothing);
    await tester.tap(find.byKey(const Key('opportunity-tab-financials')));
    await tester.pumpAndSettle();
    expect(find.text('Deal Amount'), findsOneWidget);
    expect(f.postedKeys, isEmpty);
  });

  testWidgets('someone not invested sees only that a shipment is overdue', (
    tester,
  ) async {
    final f = InvestorFixture(invested: false)
      ..progressScheduleFields = {
        'schedule': {
          'originalCycleDays': 30,
          'effectiveCycleDays': 45,
          'fundedAt': '2026-10-01T00:00:00Z',
          'revisedExpectedAt': '2026-11-15T00:00:00Z',
          'late': true,
        },
      };
    final router = await start(tester, f);
    router.go('/shipments/$fixtureListingId');
    await tester.pumpAndSettle();
    await reveal(tester, find.text('The shipment is overdue.'));
    expect(find.text('Shipment tracking'), findsNothing);
    expect(find.textContaining('Expected operational completion'), findsNothing);
  });
}

Future<void> openTracking(WidgetTester tester) async {
  await reveal(tester, find.text('Shipment tracking'));
  await tester.tap(find.text('Shipment tracking'));
  await tester.pumpAndSettle();
}
