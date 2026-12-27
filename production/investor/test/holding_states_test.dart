import 'package:shehnat_investor/widgets/shared.dart' show DetailKpiTile;
import 'package:flutter/foundation.dart' show Key;
import 'package:shehnat_investor/features/portfolio/presentation/payout_figures.dart';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'information_assertions.dart';
import 'investor_states.dart';
import 'participation_fixtures.dart';
import 'participation_test.dart' show start;

const _holdingPath = '/api/v1/me/portfolio/$fixtureListingId';
const _route = '/portfolio/$fixtureListingId?versionId=version-1';

http.Response _json(Object body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json'},
);

InvestorFixture _fixture(Map<String, Object> changes, int? profit) {
  final rows = [
    if (profit != null)
      {
        'allocation_id': 'allocation-1',
        'listing_id': fixtureListingId,
        'listing_version_id': 'version-1',
        'contribution_id': 'contribution-1',
        'capital_cents': '5000',
        'profit_loss_cents': '$profit',
        'payout_cents': '${5000 + profit}',
        'posted_at': '2026-12-10T10:00:00Z',
      },
  ];
  final fixture = InvestorFixture()
    ..returnsSummary = {
      'allocationCount': '${rows.length}',
      'capitalCents': '${5000 * rows.length}',
      'profitLossCents': '${profit ?? 0}',
      'payoutCents': '${profit == null ? 0 : 5000 + profit}',
      'snapshot': emptyReturnsSnapshot,
    };
  return fixture
    ..intercept = (r) async => switch (r.url.path) {
      _holdingPath => _json({...holdingFixture(), ...changes}),
      '/api/v1/me/returns' => _json({
        'items': rows,
        'hasMore': false,
        'snapshot': emptyReturnsSnapshot,
      }),
      _ => null,
    };
}

void main() {
  for (final MapEntry(key: name, value: state) in holdingStates.entries) {
    testWidgets('investment page: $name', (tester) async {
      final router = await start(
        tester,
        _fixture(state.holding, state.profitCents),
      );
      router.go(_route);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expectMetric(
        tester,
        'Recorded refunds',
        name == 'cancelled and refunded' ? r'$50.00' : r'$0.00',
        count: 1,
      );
      final payoutsTab = find.byKey(const Key('holding-tab-payouts'));
      await tester.ensureVisible(payoutsTab);
      await tester.tap(payoutsTab);
      await tester.pumpAndSettle();

      final pending = find.text('Pending settlement', skipOffstage: false);
      final none = find.text(
        'No settlement has been posted for this investment.',
        skipOffstage: false,
      );
      expect(pending, name == 'active' ? findsOneWidget : findsNothing);
      expect(
        none,
        name == 'cancelled and refunded' ? findsOneWidget : findsNothing,
      );
      switch (state.profitCents) {
        case 202:
          expect(find.text(r'$52.02', skipOffstage: false), findsOneWidget);
          expect(
            find.textContaining(r'Profit $2.02', skipOffstage: false),
            findsOneWidget,
          );
          expect(
            find.textContaining(r'Loss $', skipOffstage: false),
            findsNothing,
          );
        case -101:
          expect(find.text(r'$48.99', skipOffstage: false), findsOneWidget);
          expect(
            find.textContaining(r'Loss $1.01', skipOffstage: false),
            findsOneWidget,
          );
          expect(
            find.textContaining(r'Profit $', skipOffstage: false),
            findsNothing,
          );
        default:
          expect(
            find.byType(PayoutFigures, skipOffstage: false),
            findsNothing,
          );
      }
    });
  }

  for (final MapEntry(key: name, value: failure) in failedReads.entries) {
    testWidgets('investment page: $name shows no figures', (tester) async {
      var broken = true;
      final fixture = InvestorFixture()
        ..intercept = (r) async => broken && r.url.path == _holdingPath
            ? _json({'code': failure.code}, failure.status)
            : null;
      final router = await start(tester, fixture);
      router.go(_route);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(
        find.widgetWithText(DetailKpiTile, 'Invested', skipOffstage: false),
        findsNothing,
      );

      broken = false;
      final retry = find.text('Try again').first;
      await tester.ensureVisible(retry);
      await tester.tap(retry);
      await tester.pumpAndSettle();
      expect(
        find.widgetWithText(DetailKpiTile, 'Invested', skipOffstage: false),
        findsOneWidget,
      );
    });
  }
}
