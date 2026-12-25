import 'package:shehnat_investor/l10n/instant_format.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Key;

import 'participation_fixtures.dart';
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
      // Someone invested follows the shipment on its tracking page.
      expect(
        router.routeInformationProvider.value.uri.path,
        '/portfolio/$fixtureListingId',
      );
      await reveal(tester, find.text('The shipment is overdue.'));
      await reveal(
        tester,
        find.text(
          'Revised expected shipment completion · ${formatDateText('2026-11-15T00:00:00Z')}',
        ),
      );
      await reveal(tester, find.text('Approved operational shipment'));
      await reveal(
        tester,
        find.text('Goods purchased\n${shown(tester, '2026-10-02T00:00:00Z')}'),
      );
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
    await reveal(tester, find.text('Funding-based forecast unavailable.'));
    expect(
      find.textContaining('Revised expected shipment completion'),
      findsNothing,
    );
    await reveal(
      tester,
      find.text('No milestones recorded for this shipment.'),
    );
    expect(f.postedKeys, isEmpty);
  });

  testWidgets('an investor lands on tracking and can invest more from there', (
    tester,
  ) async {
    final f = InvestorFixture();
    final router = await start(tester, f);
    router.go('/shipments/$fixtureListingId');
    await tester.pumpAndSettle();
    expect(
      router.routeInformationProvider.value.uri.path,
      '/portfolio/$fixtureListingId',
    );
    await reveal(tester, find.text('Invest more'));
    await tester.tap(find.text('Invest more'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('participation-amount')), findsOneWidget);
    // The Explore tab was put back on its list, not left on this shipment.
    router.go('/shipments');
    await tester.pumpAndSettle();
    expect(router.routeInformationProvider.value.uri.path, '/shipments');
    expect(f.postedKeys, isEmpty);
  });

  testWidgets('tracking offers no more investing once funding is closed', (
    tester,
  ) async {
    final f = InvestorFixture()
      ..participationListingOverrides = {
        'remaining_cents': '0',
        'raised_cents': '100000',
      };
    final router = await start(tester, f);
    router.go('/portfolio/$fixtureListingId');
    await tester.pumpAndSettle();
    expect(find.text('Invest more', skipOffstage: false), findsNothing);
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
    expect(
      find.textContaining('Revised expected shipment completion'),
      findsNothing,
    );
  });
}
