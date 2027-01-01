import 'package:flutter/foundation.dart' show Key;
import 'package:flutter_test/flutter_test.dart';

import 'participation_fixtures.dart';
import 'participation_test.dart' show capture, reveal, start;

/// A $1,000 deal, fully sold for $1,200 against $950 of expenses.
InvestorFixture _sold({required bool closed}) => InvestorFixture()
  ..progressScheduleFields = {
    'expectedCostCents': '100000',
    'expectedSaleCents': '120000',
    'paidExpenseCents': '95000',
    'receivedSaleCents': closed ? '120000' : '60000',
    'shipments': [
      {
        'number': 1,
        'name': 'Consignment 1',
        'plannedStartDays': 0,
        'stage': 5,
        'milestones': <Object>[],
        'collection': {
          'collectionStatus': closed ? 'fully_paid' : 'partially_paid',
          'collectionClosed': closed,
          'expectedSaleCents': '120000',
          'invoiceAmountCents': '120000',
          'receivedCents': closed ? '120000' : '60000',
          'approvedShortfallCents': '0',
          'outstandingCents': closed ? '0' : '60000',
        },
      },
    ],
  };

Future<void> _open(WidgetTester tester, InvestorFixture f, String tab) async {
  final router = await start(tester, f);
  router.go('/portfolio/$fixtureListingId?versionId=version-1');
  await tester.pumpAndSettle();
  final target = find.byKey(Key('holding-tab-$tab'));
  await tester.ensureVisible(target);
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('financials put recorded figures beside the estimate', (tester) async {
    await _open(tester, _sold(closed: true), 'financials');
    await capture(tester, 'holding-financials');
    await reveal(tester, find.text('Expenses incurred'));
    expect(find.text(r'$950.00', skipOffstage: false), findsWidgets);
    // Actual: 1,200 - 950 = 250 gross, less the 12 fee.
    await reveal(tester, find.text('Profit Breakdown'));
    expect(find.text(r'$250.00', skipOffstage: false), findsOneWidget);
    expect(find.text(r'$238.00', skipOffstage: false), findsWidgets);
  });

  testWidgets('payouts work the recorded result down to this investor', (tester) async {
    await _open(tester, _sold(closed: true), 'payouts');
    await reveal(tester, find.text('Your payout'));
    await capture(tester, 'holding-breakup');
    expect(find.text(r'-$950.00', skipOffstage: false), findsOneWidget);
    expect(find.text('Your profit / loss', skipOffstage: false), findsOneWidget);
  });

  testWidgets('no actual profit is shown while sales are outstanding', (tester) async {
    await _open(tester, _sold(closed: false), 'payouts');
    await reveal(
      tester,
      find.text('Actual profit is worked out once all sales are collected.'),
    );
    expect(find.text('Your payout'), findsNothing);
    expect(find.textContaining(r'-$350', skipOffstage: false), findsNothing);
  });
}
