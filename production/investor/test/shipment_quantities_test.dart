import 'package:flutter/widgets.dart' show ValueKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/participation/data.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

import 'participation_fixtures.dart';
import 'participation_test.dart' show start, review, reveal;

const mixed = [
  {
    'number': 1,
    'items': [
      {'quantity': '12.500001', 'unit': 'MT'},
      {'quantity': '400.000000', 'unit': 'cartons'},
      {'quantity': '8.250000', 'unit': 'pallets'},
      {'quantity': '30', 'unit': 'drums'},
    ],
  },
  {'number': 2, 'items': <Object>[]},
];

InvestorReadRepository repository(InvestorFixture fixture) =>
    InvestorReadRepository(InvestorApi(fixture.client()));

void main() {
  test('reads each quantity exactly as recorded, with its unit', () async {
    final result = await repository(
      InvestorFixture()..quantityShipments = mixed,
    ).quantities(fixtureListingId);
    expect(result.shipments.map((s) => s.number), [1, 2]);
    expect(
      result.shipments.first.items.map((i) => '${i.quantity} ${i.unit}'),
      [
        '12.500001 MT',
        '400.000000 cartons',
        '8.250000 pallets',
        '30 drums',
      ],
    );
    expect(result.shipments.last.items, isEmpty);
  });

  test('rejects another version than the one requested', () async {
    expect(
      repository(
        InvestorFixture()..quantitiesVersionId = 'version-1',
      ).quantities(
        fixtureListingId,
        versionId: 'version-2',
      ),
      throwsA(
        isA<ApiException>().having(
          (e) => e.code,
          'code',
          'portfolio_version_conflict',
        ),
      ),
    );
  });

  test('rejects a quantity that is not a decimal string', () async {
    final fixture = InvestorFixture()
      ..quantityShipments = [
        {
          'number': 1,
          'items': [
            {'quantity': 12.5, 'unit': 'MT'},
          ],
        },
      ];
    expect(
      repository(fixture).quantities(fixtureListingId),
      throwsFormatException,
    );
  });

  testWidgets('detail lists each shipment quantity and never a total', (
    tester,
  ) async {
    final router = await start(
      tester,
      InvestorFixture()..quantityShipments = mixed,
    );
    router.go('/shipments/$fixtureListingId/details');
    await tester.pumpAndSettle();
    await reveal(tester, find.text('12.500001 MT'));
    expect(find.text('400 cartons'), findsOneWidget);
    expect(find.text('8.25 pallets'), findsOneWidget);
    expect(find.text('30 drums'), findsOneWidget);
    expect(
      find.text('No quantities recorded for this shipment.'),
      findsOneWidget,
    );
    expect(find.textContaining('412'), findsNothing);
  });

  testWidgets('detail says when no quantities are recorded', (tester) async {
    final router = await start(tester, InvestorFixture());
    router.go('/shipments/$fixtureListingId/details');
    await tester.pumpAndSettle();
    await reveal(tester, find.text('No quantities recorded.'));
  });

  testWidgets('detail reports a failed quantity read, not an empty one', (
    tester,
  ) async {
    final router = await start(
      tester,
      InvestorFixture()..quantitiesStatus = 503,
    );
    router.go('/shipments/$fixtureListingId/details');
    await tester.pumpAndSettle();
    await reveal(tester, find.text('Unable to load'));
    expect(find.text('Unable to load'), findsOneWidget);
    expect(find.text('No quantities recorded.'), findsNothing);
  });

  ShehnatButton confirmButton(WidgetTester tester) => tester.widget(
    find.widgetWithText(ShehnatButton, 'Confirm investment'),
  );

  testWidgets('review shows the quantities of the reviewed version', (
    tester,
  ) async {
    final fixture = InvestorFixture()..quantityShipments = mixed;
    final router = await start(tester, fixture);
    await review(tester, router);
    expect(
      find.text('12.500001 MT', skipOffstage: false),
      findsOneWidget,
    );
    await reveal(tester, find.text('Confirm investment'));
    expect(confirmButton(tester).onPressed, isNotNull);
    expect(fixture.quantityRequests, [null]);
  });

  testWidgets('review blocks confirmation on another version', (tester) async {
    final router = await start(
      tester,
      InvestorFixture()
        ..quantityShipments = mixed
        ..quantitiesVersionId = 'version-2',
    );
    await review(tester, router);
    expect(find.text('12.500001 MT', skipOffstage: false), findsNothing);
    expect(
      find.textContaining('different version', skipOffstage: false),
      findsOneWidget,
    );
    await reveal(tester, find.text('Confirm investment'));
    expect(confirmButton(tester).onPressed, isNull);
  });

  testWidgets('review blocks confirmation when quantities fail to load', (
    tester,
  ) async {
    final router = await start(
      tester,
      InvestorFixture()..quantitiesStatus = 503,
    );
    await review(tester, router);
    await reveal(tester, find.text('Confirm investment'));
    expect(confirmButton(tester).onPressed, isNull);
  });

  testWidgets('holding reads the quantities of the version held', (
    tester,
  ) async {
    final fixture = InvestorFixture()
      ..quantityShipments = mixed
      ..participationListingOverrides = {'approved_version_id': 'version-2'};
    final router = await start(tester, fixture);
    fixture.quantityRequests.clear();
    router.go('/portfolio/$fixtureListingId');
    await tester.pumpAndSettle();
    await reveal(tester, find.text('12.500001 MT'));
    expect(fixture.quantityRequests, ['version-1']);
  });

  const cardLine = '12.500001 MT · 400 cartons · 8.25 pallets · +1 more';

  testWidgets('shipment cards show three items from one request', (
    tester,
  ) async {
    final fixture = InvestorFixture(invested: false)..quantityShipments = mixed;
    final router = await start(tester, fixture);
    router.go('/shipments');
    await tester.pumpAndSettle();
    await reveal(tester, find.text(cardLine));
    // Home and the list hold the same one card, so they share one read.
    expect(fixture.summaryRequests.where((asked) =>
        !(asked.single! as Map).containsKey('versionId')), hasLength(1));
  });

  testWidgets('portfolio card asks for the version held', (tester) async {
    final fixture = InvestorFixture()..quantityShipments = mixed;
    final router = await start(tester, fixture);
    router.go('/portfolio');
    await tester.pumpAndSettle();
    await reveal(tester, find.text(cardLine));
    // Home holds the same one holding, so the two share one read.
    expect(
      fixture.summaryRequests.where(
        (asked) => (asked.single! as Map).containsKey('versionId'),
      ),
      [
        [
          {'listingId': fixtureListingId, 'versionId': 'version-1'},
        ],
      ],
    );
  });

  testWidgets('a card left out by the server shows no quantity line', (
    tester,
  ) async {
    final router = await start(
      tester,
      InvestorFixture()
        ..quantityShipments = mixed
        ..quantitiesVersionId = 'version-2',
    );
    router.go('/portfolio');
    await tester.pumpAndSettle();
    await reveal(tester, holdingRows());
    expect(find.text(cardLine), findsNothing);
    expect(find.text('No quantities recorded.'), findsNothing);
  });

  testWidgets('home preview leaves deal amount and quantities to Investments', (
    tester,
  ) async {
    final router = await start(
      tester,
      InvestorFixture()..quantityShipments = mixed,
    );
    final row = find.byKey(
      const ValueKey('dashboard-operational-$fixtureListingId'),
    );
    await reveal(tester, row);
    const lines = [
      'Deal Amount (total planned trade cost) \$2,500.00',
      cardLine,
    ];
    for (final line in lines) {
      expect(
        find.descendant(of: row, matching: find.text(line)),
        findsNothing,
      );
    }
    router.go('/portfolio');
    await tester.pumpAndSettle();
    await reveal(
      tester,
      find.text('Deal Amount (total planned trade cost) \$2,500.00'),
    );
    await reveal(tester, find.text(cardLine));
  });
}
