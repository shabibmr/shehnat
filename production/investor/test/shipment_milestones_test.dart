import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_investor/l10n/instant_format.dart';
import 'package:shehnat_investor/participation/data.dart';
import 'package:shehnat_investor/participation/shipment_timeline.dart';

void main() {
  test('shipment progress preserves server milestone order and timestamps', () {
    final shipment = ShipmentProgress.fromJson({
      'number': 2,
      'name': 'Second shipment',
      'plannedStartDays': 14,
      'stage': 3,
      'milestones': [
        {'stage': 0, 'recordedAt': '2026-01-02T10:30:00Z'},
        {'stage': 2, 'recordedAt': '2026-01-08T12:00:00Z'},
        {'stage': 3, 'recordedAt': '2026-01-10T09:15:00Z'},
      ],
    });

    expect(shipment.number, 2);
    expect(shipment.stage, 3);
    expect(shipment.milestones.map((event) => event.stage), [0, 2, 3]);
    expect(shipment.milestones.map((event) => event.recordedAt), [
      '2026-01-02T10:30:00Z',
      '2026-01-08T12:00:00Z',
      '2026-01-10T09:15:00Z',
    ]);
  });

  test(
    'multiple shipments remain distinct and collection stays independent',
    () {
      final progress = ListingProgress.fromJson({
        'listingId': 'listing-1',
        'listingVersionId': 'version-1',
        'stage': 3,
        'expectedCostCents': '10000',
        'expectedSaleCents': '12000',
        'paidExpenseCents': '0',
        'receivedSaleCents': '0',
        'shipments': [
          {
            'number': 1,
            'name': 'Shipment A',
            'plannedStartDays': 0,
            'stage': 3,
            'milestones': [
              {'stage': 1, 'recordedAt': '2026-01-01T00:00:00Z'},
            ],
          },
          {
            'number': 2,
            'name': 'Shipment B',
            'plannedStartDays': 10,
            'stage': 1,
            'milestones': [
              {'stage': 0, 'recordedAt': '2026-01-03T00:00:00Z'},
            ],
          },
        ],
      });

      expect(progress.shipments, hasLength(2));
      expect(progress.shipments.map((shipment) => shipment.number), [1, 2]);
      expect(progress.shipments.map((shipment) => shipment.name), [
        'Shipment A',
        'Shipment B',
      ]);
      expect(progress.shipments.first.collection, isNull);
      expect(progress.shipments.last.collection, isNull);
    },
  );

  test(
    'invalid milestone stage or missing recorded timestamp fails closed',
    () {
      expect(
        () => ShipmentMilestone.fromJson({'stage': '2', 'recordedAt': 'today'}),
        throwsFormatException,
      );
      expect(
        () => ShipmentMilestone.fromJson({'stage': 2}),
        throwsFormatException,
      );
    },
  );

  testWidgets(
    'timeline renders recorded milestones in API order and marks current stage',
    (tester) async {
      final shipment = ShipmentProgress.fromJson({
        'number': 1,
        'name': 'Primary shipment',
        'plannedStartDays': 0,
        'stage': 2,
        'milestones': [
          {'stage': 0, 'recordedAt': 'not-a-date-1'},
          {'stage': 2, 'recordedAt': 'not-a-date-2'},
        ],
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ShipmentMilestoneTimeline(
              shipment: shipment,
              labelForStage: (stage) => 'Stage $stage',
              emptyLabel: 'No recorded milestones',
            ),
          ),
        ),
      );

      expect(find.text('Stage 0\nnot-a-date-1'), findsOneWidget);
      expect(find.text('Stage 2\nnot-a-date-2'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Stage 2, not-a-date-2, current stage'),
        findsOneWidget,
      );
      expect(
        tester.getTopLeft(find.text('Stage 0\nnot-a-date-1')).dy,
        lessThan(tester.getTopLeft(find.text('Stage 2\nnot-a-date-2')).dy),
      );
    },
  );

  testWidgets('timeline displays the complete localized recorded instant', (
    tester,
  ) async {
    const recordedAt = '2026-01-10T09:15:00Z';
    final shipment = ShipmentProgress.fromJson({
      'number': 1,
      'name': 'Timestamp shipment',
      'plannedStartDays': 0,
      'stage': 3,
      'milestones': [
        {'stage': 3, 'recordedAt': recordedAt},
      ],
    });

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ShipmentMilestoneTimeline(
            shipment: shipment,
            labelForStage: (stage) => 'Stage $stage',
            emptyLabel: 'No recorded milestones',
          ),
        ),
      ),
    );

    final context = tester.element(find.byType(ShipmentMilestoneTimeline));
    final expectedInstant = formatInstantText(context, recordedAt);
    expect(find.text('Stage 3\n$expectedInstant'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Stage 3, $expectedInstant, current stage'),
      findsOneWidget,
    );
  });

  testWidgets(
    'timeline shows an explicit empty state without inventing events',
    (tester) async {
      final shipment = ShipmentProgress.fromJson({
        'number': 1,
        'name': 'Empty shipment',
        'plannedStartDays': 0,
        'stage': 0,
        'milestones': [],
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ShipmentMilestoneTimeline(
              shipment: shipment,
              labelForStage: (stage) => 'Stage $stage',
              emptyLabel: 'No recorded milestones',
            ),
          ),
        ),
      );

      expect(find.text('No recorded milestones'), findsOneWidget);
      expect(find.text('Current status: Stage 0'), findsOneWidget);
      expect(find.textContaining('Stage 0\n'), findsNothing);
    },
  );

  Future<void> pumpTimeline(
    WidgetTester tester,
    int current,
    List<int> stages,
  ) => tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: ShipmentMilestoneTimeline(
          shipment: ShipmentProgress.fromJson({
            'number': 1,
            'name': 'Contract shipment',
            'plannedStartDays': 0,
            'stage': current,
            'milestones': [
              for (final stage in stages)
                {'stage': stage, 'recordedAt': 'recorded-$stage'},
            ],
          }),
          labelForStage: (stage) => 'Stage $stage',
          emptyLabel: 'No recorded milestones',
        ),
      ),
    ),
  );

  testWidgets('a repeated stage marks only the last entry current', (
    tester,
  ) async {
    await pumpTimeline(tester, 3, [3, 3]);
    final current = find.bySemanticsLabel('Stage 3, recorded-3, current stage');
    expect(current, findsOneWidget);
    expect(find.text('Stage 3\nrecorded-3'), findsNWidgets(2));
    expect(
      tester.getTopLeft(current).dy,
      greaterThan(tester.getTopLeft(find.byType(ShipmentMilestoneTimeline)).dy),
    );
    expect(find.textContaining('Current status'), findsNothing);
  });

  testWidgets('a current stage with no event is stated without inventing one', (
    tester,
  ) async {
    await pumpTimeline(tester, 4, [0, 1]);
    expect(find.text('Current status: Stage 4'), findsOneWidget);
    expect(find.textContaining('Stage 4\n'), findsNothing);
    expect(find.textContaining('\nrecorded-'), findsNWidgets(2));
    expect(find.bySemanticsLabel(RegExp('current stage')), findsNothing);
  });
}
