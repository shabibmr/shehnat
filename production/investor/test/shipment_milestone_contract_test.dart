import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/participation/data.dart';
import 'package:shehnat_investor/participation/pages.dart'
    show ShipmentCollectionView;
import 'package:shehnat_investor/participation/shipment_timeline.dart';

// Contract: GET /api/v1/listings/{id}/progress (migrations 065 and 143) and
// docs/investor/SHIPMENT_MILESTONES_PHASE1_ARCHITECTURE.md.

Map<String, dynamic> event(
  int stage, [
  String at = '2026-01-02T10:30:00+00:00',
]) => {'stage': stage, 'recordedAt': at};

Map<String, dynamic> shipmentJson({
  required int stage,
  List<Map<String, dynamic>> milestones = const [],
  Map<String, dynamic>? collection,
}) => {
  'number': 1,
  'name': 'Shipment A',
  'plannedStartDays': 0,
  'stage': stage,
  'milestones': milestones,
  'collection': collection,
};

ListingProgress listingProgress(
  Map<String, dynamic> shipment, {
  String receivedSaleCents = '0',
}) => ListingProgress.fromJson({
  'listingId': 'listing-1',
  'listingVersionId': 'version-1',
  'stage': shipment['stage'],
  'expectedCostCents': '10000',
  'expectedSaleCents': '12000',
  'paidExpenseCents': '10000',
  'receivedSaleCents': receivedSaleCents,
  'shipments': [shipment],
});

Map<String, dynamic> confirmedCollection({
  required String status,
  required bool closed,
  required String received,
  required String outstanding,
}) => {
  'collectionStatus': status,
  'collectionClosed': closed,
  'expectedSaleCents': '12000',
  'invoiceAmountCents': '12000',
  'receivedCents': received,
  'approvedShortfallCents': '0',
  'outstandingCents': outstanding,
};

final partlyCollected = confirmedCollection(
  status: 'partially_paid',
  closed: false,
  received: '5000',
  outstanding: '7000',
);

final closedCollection = confirmedCollection(
  status: 'fully_paid',
  closed: true,
  received: '12000',
  outstanding: '0',
);

PostedReturns noReturns() =>
    PostedReturns.fromJson({'items': <Object>[], 'hasMore': false});

PostedReturns onePostedReturn() => PostedReturns.fromJson({
  'items': [
    {
      'allocation_id': 'allocation-1',
      'listing_id': 'listing-1',
      'listing_version_id': 'version-1',
      'contribution_id': 'contribution-1',
      'capital_cents': '1000',
      'profit_loss_cents': '-100',
      'payout_cents': '900',
      'posted_at': '2026-02-01T00:00:00+00:00',
    },
  ],
  'hasMore': false,
});

Widget host(Widget child) => MaterialApp(
  home: Scaffold(body: SingleChildScrollView(child: child)),
);

Widget timeline(ShipmentProgress shipment) => ShipmentMilestoneTimeline(
  shipment: shipment,
  labelForStage: const InvestorStrings().homeStage,
  emptyLabel: 'No recorded milestones',
);

void main() {
  group('recorded events', () {
    // The database forbids this (unique shipment_id, stage_id). If it ever
    // arrives, the client must not silently drop or reorder a recorded event.
    test('a repeated stage keeps every entry and timestamp', () {
      final shipment = ShipmentProgress.fromJson(
        shipmentJson(
          stage: 3,
          milestones: [
            event(3, '2026-01-02T10:30:00+00:00'),
            event(3, '2026-01-09T10:30:00+00:00'),
          ],
        ),
      );

      expect(shipment.milestones.map((m) => m.stage), [3, 3]);
      expect(shipment.milestones.map((m) => m.recordedAt), [
        '2026-01-02T10:30:00+00:00',
        '2026-01-09T10:30:00+00:00',
      ]);
    });

    testWidgets('missing intermediate stages are not filled in', (
      tester,
    ) async {
      // A zero write-off records stage 5 without stages 2 to 4.
      final shipment = ShipmentProgress.fromJson(
        shipmentJson(stage: 5, milestones: [event(0), event(1), event(5)]),
      );
      expect(shipment.milestones.map((m) => m.stage), [0, 1, 5]);

      await tester.pumpWidget(host(timeline(shipment)));

      for (final absent in ['Loaded', 'At sea', 'Customs cleared']) {
        expect(find.textContaining(absent), findsNothing);
      }
      expect(find.textContaining('Goods purchased'), findsOneWidget);
      expect(find.textContaining('Goods sold'), findsOneWidget);
    });

    testWidgets('an unknown stage is preserved and shown by number', (
      tester,
    ) async {
      final shipment = ShipmentProgress.fromJson(
        shipmentJson(stage: 7, milestones: [event(7)]),
      );
      expect(shipment.stage, 7);
      expect(shipment.milestones.single.stage, 7);

      await tester.pumpWidget(host(timeline(shipment)));

      expect(find.textContaining('Stage 7\n'), findsOneWidget);
    });

    testWidgets('a current stage with no event gains no event', (tester) async {
      final shipment = ShipmentProgress.fromJson(
        shipmentJson(stage: 4, milestones: [event(0), event(1)]),
      );
      expect(shipment.stage, 4);
      expect(
        shipment.milestones.where((m) => m.stage == shipment.stage),
        isEmpty,
      );

      await tester.pumpWidget(host(timeline(shipment)));

      expect(find.text('Current status: Customs cleared'), findsOneWidget);
      expect(find.textContaining('Customs cleared\n'), findsNothing);
      expect(find.bySemanticsLabel(RegExp('current stage')), findsNothing);
    });

    test('a current stage with an empty history stays authoritative', () {
      final shipment = ShipmentProgress.fromJson(shipmentJson(stage: 2));

      expect(shipment.stage, 2);
      expect(shipment.milestones, isEmpty);
    });
  });

  group('movement, sale, collection, settlement and returns stay distinct', () {
    test('goods sold does not imply collection or a posted return', () {
      final progress = listingProgress(
        shipmentJson(
          stage: 5,
          milestones: [event(5)],
          collection: partlyCollected,
        ),
        receivedSaleCents: '5000',
      );
      final shipment = progress.shipments.single;

      expect(shipment.stage, 5);
      expect(shipment.collection!.status, 'partially_paid');
      expect(shipment.collection!.closed, isFalse);
      expect(shipment.collection!.outstandingCents, '7000');
      expect(noReturns().items, isEmpty);
      expect(noReturns().loadedPayoutCents, '0');
    });

    test('closed collection is neither settlement nor a posted return', () {
      final shipment = listingProgress(
        shipmentJson(
          stage: 5,
          milestones: [event(5)],
          collection: closedCollection,
        ),
        receivedSaleCents: '12000',
      ).shipments.single;

      expect(shipment.collection!.closed, isTrue);
      expect(shipment.stage, 5);
      expect(shipment.milestones.map((m) => m.stage), isNot(contains(6)));
      expect(noReturns().items, isEmpty);
    });

    test('posted return amounts come only from posted allocations', () {
      final progress = listingProgress(
        shipmentJson(
          stage: 5,
          milestones: [event(5)],
          collection: partlyCollected,
        ),
        receivedSaleCents: '5000',
      );
      final returns = onePostedReturn();

      expect(returns.loadedPayoutCents, '900');
      expect(returns.loadedProfitLossCents, '-100');
      expect(progress.receivedSaleCents, '5000');
      expect(progress.shipments.single.collection!.receivedCents, '5000');
      expect(progress.shipments.single.stage, 5);
    });

    test('a settled stage carries no investor amounts of its own', () {
      final shipment = listingProgress(
        shipmentJson(stage: 6, milestones: [event(5), event(6)]),
      ).shipments.single;

      expect(shipment.stage, 6);
      expect(shipment.collection, isNull);
      expect(noReturns().loadedPayoutCents, '0');
    });

    test(
      'write-off reaches stage 5 while collection says nothing was paid',
      () {
        final shipment = listingProgress(
          shipmentJson(
            stage: 5,
            milestones: [event(5)],
            collection: {
              'collectionStatus': 'written_off',
              'collectionClosed': true,
              'receivedCents': '0',
            },
          ),
        ).shipments.single;

        expect(shipment.stage, 5);
        expect(shipment.collection!.status, 'written_off');
        expect(shipment.collection!.receivedCents, '0');
        expect(shipment.collection!.invoiceAmountCents, isNull);
      },
    );

    testWidgets('timeline and collection section report separate facts', (
      tester,
    ) async {
      final shipment = ShipmentProgress.fromJson(
        shipmentJson(
          stage: 5,
          milestones: [event(5)],
          collection: partlyCollected,
        ),
      );

      await tester.pumpWidget(
        host(
          Column(
            children: [
              timeline(shipment),
              ShipmentCollectionView(collection: shipment.collection),
            ],
          ),
        ),
      );

      expect(find.textContaining('Goods sold'), findsOneWidget);
      expect(find.textContaining('Partially collected'), findsOneWidget);
      expect(find.textContaining('Settled'), findsNothing);
      expect(find.textContaining('Fully paid'), findsNothing);
    });
  });
}
