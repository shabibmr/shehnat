import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/participation/data.dart';

import 'participation_fixtures.dart';
import 'participation_test.dart' show start, reveal;

const mixed = [
  {
    'number': 1,
    'items': [
      {'quantity': '12.500001', 'unit': 'MT'},
      {'quantity': '400', 'unit': 'cartons'},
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
      ['12.500001 MT', '400 cartons'],
    );
    expect(result.shipments.last.items, isEmpty);
  });

  test('rejects another version than the one requested', () async {
    expect(
      repository(InvestorFixture()).quantities(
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
    router.go('/shipments/$fixtureListingId');
    await tester.pumpAndSettle();
    await reveal(tester, find.text('12.500001 MT'));
    expect(find.text('400 cartons'), findsOneWidget);
    expect(
      find.text('No quantities recorded for this shipment.'),
      findsOneWidget,
    );
    expect(find.textContaining('412'), findsNothing);
  });

  testWidgets('detail says when no quantities are recorded', (tester) async {
    final router = await start(tester, InvestorFixture());
    router.go('/shipments/$fixtureListingId');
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
    router.go('/shipments/$fixtureListingId');
    await tester.pumpAndSettle();
    await reveal(tester, find.text('Shipment quantities'));
    expect(find.text('Unable to load'), findsOneWidget);
    expect(find.text('No quantities recorded.'), findsNothing);
  });
}
