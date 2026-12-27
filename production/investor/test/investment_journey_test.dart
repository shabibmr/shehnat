import 'package:shehnat_investor/widgets/shared.dart' show DetailKpiTile;
import 'package:shehnat_investor/features/portfolio/presentation/payout_figures.dart';
import 'dart:async';
import 'dart:convert';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_event.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_event.dart';
import 'package:shehnat_investor/features/investor_data/presentation/financial_scope.dart';
import 'package:shehnat_investor/participation/submission.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

import 'participation_fixtures.dart';
import 'participation_test.dart' show capture, click, reveal, review, start;

const _invest = '/shipments/$fixtureListingId/invest';

Future<void> _enter(WidgetTester tester, String amount) async {
  await tester.enterText(find.byType(TextFormField), amount);
  await click(tester, 'Review investment');
}

void main() {
  testWidgets('one step shows at a time, with loss beside profit before confirming', (tester) async {
    final f = InvestorFixture();
    final router = await start(tester, f);
    router.go(_invest);
    await tester.pumpAndSettle();
    expect(find.text('Step 1 of 2 · Choose your amount'), findsOneWidget);
    expect(find.textContaining('You may fund the exact remainder'), findsNothing);
    expect(find.byType(Checkbox), findsNothing);
    final portfolioArt = tester
        .widgetList<ShehnatIllustration>(
          find.descendant(
            of: find.byKey(const Key('screen-SHP-11')),
            matching: find.byType(ShehnatIllustration),
          ),
        )
        .where((widget) => widget.art == ShehnatArt.portfolio);
    expect(portfolioArt, isEmpty);
    await capture(tester, 'invest-1-amount');

    await _enter(tester, '50.00');
    expect(find.text('Step 1 of 2 · Choose your amount'), findsNothing);
    expect(find.text('Step 2 of 2 · Review and confirm'), findsOneWidget);
    expect(find.byType(TextFormField), findsNothing);
    await capture(tester, 'invest-2-review');
    const cards = [
      'Wallet balance', 'Your investment', 'Product', 'Quantity', 'Source',
      'Destination', 'Deal amount', 'Profit offered', 'Est. start date',
      'Completion date',
    ];
    final at = [for (final c in cards) tester.getTopLeft(find.text(c))];
    for (var i = 1; i < at.length; i++) {
      // Two to a row, in the order asked for.
      expect(
        i.isOdd ? at[i].dx > at[i - 1].dx : at[i].dy > at[i - 1].dy,
        isTrue,
        reason: cards[i],
      );
    }
    await reveal(tester, find.byType(Checkbox));
    expect(find.text('If the trade makes a profit'), findsOneWidget);
    expect(find.text('If the trade makes a loss'), findsOneWidget);
    final outcomes = tester
        .widgetList<ShehnatCallout>(find.byType(ShehnatCallout))
        .where((c) => c.lead?.startsWith('If the trade') ?? false);
    expect(outcomes.map((c) => c.tone).toSet(), hasLength(1));
    expect(f.postedKeys, isEmpty);
    await capture(tester, 'invest-2-consent');

    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    await click(tester, 'Confirm investment');
    expect(find.text('Investment confirmed'), findsOneWidget);
    await capture(tester, 'invest-3-recorded');
  });

  testWidgets('low balance, minimum and remainder limits stop the first step', (tester) async {
    final f = InvestorFixture()
      ..participationWalletOverrides = {'walletBalanceCents': '4999'};
    final router = await start(tester, f);
    router.go(_invest);
    await tester.pumpAndSettle();
    for (final (amount, message) in [
      ('50.00', 'The amount exceeds your available wallet balance.'),
      ('9.99', 'Meet the minimum investment amount, or fund the exact remaining balance.'),
    ]) {
      await _enter(tester, amount);
      expect(find.text(message), findsOneWidget, reason: amount);
      expect(find.byType(Checkbox), findsNothing);
    }
    // A third decimal is refused, never rounded.
    await _enter(tester, '49.985');
    expect(find.byType(Checkbox), findsNothing);
    await _enter(tester, '49.99');
    await reveal(tester, find.byType(Checkbox));
    expect(f.postedKeys, isEmpty);
  });

  testWidgets('a delayed response shows only processing and cannot be sent twice', (tester) async {
    final f = InvestorFixture()..contributionResponse = Completer<void>();
    final router = await start(tester, f);
    await review(tester, router);
    final confirm = find.text('Confirm investment');
    await reveal(tester, confirm);
    final at = tester.getCenter(confirm);
    await tester.tapAt(at);
    await tester.tapAt(at);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.textContaining('Sending your investment'), findsWidgets);
    for (final text in [
      'Unconfirmed submission',
      'Confirm investment',
      'Retry same investment',
      'Investment confirmed',
      'Edit amount',
    ]) {
      expect(find.text(text), findsNothing, reason: text);
    }
    expect(find.byType(Checkbox), findsNothing);
    await tester.tapAt(at);
    await tester.pump(const Duration(milliseconds: 50));
    expect(f.postedKeys, hasLength(1));
    expect(f.store.entries.values.single.key, f.postedKeys.single);

    f.contributionResponse!.complete();
    await tester.pumpAndSettle();
    expect(find.text('Investment confirmed'), findsOneWidget);
    expect(f.postedKeys, hasLength(1));
    expect(f.writes, 1);
    expect(f.store.entries, isEmpty);
  });

  testWidgets('changed terms clear consent even if the first terms return', (tester) async {
    final f = InvestorFixture();
    final router = await start(tester, f);
    await review(tester, router);
    final scope = tester.element(find.byType(Checkbox)).read<FinancialScope>();
    Future<void> refresh() async {
      scope.participation(fixtureListingId).add(const ReadRequested(silent: true));
      await tester.pumpAndSettle();
    }

    f.approvedVersion = 'version-2';
    await refresh();
    f.approvedVersion = 'version-1';
    await refresh();
    await reveal(tester, find.byType(Checkbox));
    expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isFalse);
    await click(tester, 'Confirm investment');
    expect(f.postedKeys, isEmpty);
  });

  testWidgets('a saved legacy request keeps its amount and key and stays closed', (tester) async {
    final f = InvestorFixture(enabled: false)..approvedVersion = 'version-2';
    await f.store.write(
      'account-1',
      fixtureListingId,
      const PendingContribution(amountCents: '5001', key: 'fixture-legacy'),
    );
    final router = await start(tester, f);
    router.go(_invest);
    await tester.pumpAndSettle();
    expect(find.text('Resolve your saved request'), findsOneWidget);
    expect(find.byType(TextFormField), findsNothing);
    await reveal(tester, find.text(r'$50.01'));
    await reveal(tester, find.byType(Checkbox));
    // The saved terms are unknown, so no share is quoted from today's terms.
    expect(find.textContaining('60.00% of the net profit'), findsNothing);
    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    await click(tester, 'Retry same investment');
    expect(find.text('Edit amount'), findsNothing);
    expect(f.postedKeys, isEmpty);
    expect(f.store.entries.values.single.key, 'fixture-legacy');
  });

  testWidgets('signing out during a request shows no receipt and keeps the intent', (tester) async {
    final f = InvestorFixture()..contributionResponse = Completer<void>();
    final router = await start(tester, f);
    await review(tester, router);
    final auth = tester.element(find.byType(Checkbox)).read<AuthBloc>();
    await reveal(tester, find.text('Confirm investment'));
    await tester.tap(find.text('Confirm investment'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(f.postedKeys, hasLength(1));
    auth.add(const AuthSignOutRequested());
    await tester.pumpAndSettle();
    f.contributionResponse!.complete();
    await tester.pumpAndSettle();
    expect(find.text('Investment confirmed'), findsNothing);
    expect(f.store.entries.keys.single, 'account-1:$fixtureListingId');
    expect(f.store.entries.values.single.key, f.postedKeys.single);
  });

  testWidgets('a holding shows settled loss once, apart from money invested', (tester) async {
    final f = InvestorFixture()..statementJourney = true;
    final router = await start(tester, f);
    router.go('/portfolio/$fixtureListingId?versionId=version-1');
    await tester.pumpAndSettle();
    await capture(tester, 'holding-top');
    final payoutsTab = find.byKey(const Key('holding-tab-payouts'));
    await tester.ensureVisible(payoutsTab);
    await tester.tap(payoutsTab);
    await tester.pumpAndSettle();
    await reveal(tester, find.text('Settled to you'));
    expect(find.text(r'$48.99'), findsOneWidget);
    expect(find.textContaining(r'Loss $1.01'), findsOneWidget);
    expect(find.text('Pending settlement'), findsNothing);
    await capture(tester, 'holding-settled');
  });

  testWidgets('a holding lists the shipment, then the money in it', (tester) async {
    final f = InvestorFixture();
    final router = await start(tester, f);
    router.go('/portfolio/$fixtureListingId?versionId=version-1');
    await tester.pumpAndSettle();
    await capture(tester, 'holding-overview');
    const cards = [
      'Product', 'Quantity', 'Deal amount', 'Sales amount', 'Source',
      'Destination', 'Invested', 'Invested date', 'Contribution',
      'Start date', 'Current stage', 'Cost till now', 'Health',
    ];
    final at = [
      for (final c in cards)
        tester.getTopLeft(
          find.descendant(
            of: find.byType(DetailKpiTile, skipOffstage: false),
            matching: find.text(c, skipOffstage: false),
            skipOffstage: false,
          ),
        ),
    ];
    for (var i = 1; i < at.length; i++) {
      // Two to a row in each group of cards, in the order asked for.
      final beside = i < 6 ? i.isOdd : (i - 6).isOdd;
      expect(
        beside ? at[i].dx > at[i - 1].dx : at[i].dy > at[i - 1].dy,
        isTrue,
        reason: cards[i],
      );
    }
    // $50 of a $2,500 deal.
    expect(find.text('2%', skipOffstage: false), findsOneWidget);
  });

  testWidgets('an unsettled holding is pending with no amount', (tester) async {
    final f = InvestorFixture();
    final router = await start(tester, f);
    router.go('/portfolio/$fixtureListingId?versionId=version-1');
    await tester.pumpAndSettle();
    final payoutsTab = find.byKey(const Key('holding-tab-payouts'));
    await tester.ensureVisible(payoutsTab);
    await tester.tap(payoutsTab);
    await tester.pumpAndSettle();
    await reveal(tester, find.text('Pending settlement'));
    expect(find.byType(PayoutFigures), findsNothing);
  });

  testWidgets('an unavailable holding shows no figures and offers a retry', (tester) async {
    final f = InvestorFixture()
      ..intercept = (r) async => r.url.path.startsWith('/api/v1/me/portfolio/')
          ? http.Response(jsonEncode({'code': 'unavailable'}), 503)
          : null;
    final router = await start(tester, f);
    router.go('/portfolio/$fixtureListingId?versionId=version-1');
    await tester.pumpAndSettle();
    expect(find.text('Total invested'), findsNothing);
    expect(find.text('Settled to you'), findsNothing);
    expect(find.textContaining(r'$50.00'), findsNothing);
    expect(find.textContaining(RegExp('Retry|Try again')), findsWidgets);
  });

  testWidgets('a recovery received after a shortfall stays a shipment record', (tester) async {
    final f = InvestorFixture()
      ..progressScheduleFields = {
        'stage': 5,
        'shipments': [
          {
            'number': 1,
            'name': 'Consignment 1',
            'plannedStartDays': 0,
            'stage': 5,
            'milestones': [
              {'stage': 5, 'recordedAt': '2026-12-05T10:00:00Z'},
            ],
            'collection': {
              'collectionStatus': 'closed_with_shortfall',
              'collectionClosed': true,
              'expectedSaleCents': '120000',
              'invoiceAmountCents': '120000',
              'receivedCents': '110001',
              'approvedShortfallCents': '9999',
              'outstandingCents': '0',
            },
          },
        ],
      };
    final router = await start(tester, f);
    router.go('/portfolio/$fixtureListingId?versionId=version-1');
    await tester.pumpAndSettle();
    // Money collected for the shipment is not the investor's settlement.
    final payoutsTab = find.byKey(const Key('holding-tab-payouts'));
    await tester.ensureVisible(payoutsTab);
    await tester.tap(payoutsTab);
    await tester.pumpAndSettle();
    expect(find.text('Pending settlement'), findsOneWidget);
    expect(find.byType(PayoutFigures), findsNothing);
    final trackingTab = find.byKey(const Key('holding-tab-tracking'));
    await tester.ensureVisible(trackingTab);
    await tester.tap(trackingTab);
    await tester.pumpAndSettle();
    await reveal(tester, find.text('Only recorded milestones are shown. This is not a live location.'));
    await reveal(tester, find.text(r'$1,100.01'));
    await reveal(tester, find.text(r'$99.99'));
  });

  for (final width in [320.0, 768.0, 1200.0]) {
    testWidgets('review step fits $width wide at double text size', (tester) async {
      final f = InvestorFixture();
      final router = await start(tester, f);
      router.go(_invest);
      await tester.pumpAndSettle();
      await _enter(tester, '50.00');
      tester.view.physicalSize = Size(width, 844);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpAndSettle();
      await reveal(tester, find.byType(Checkbox));
      expect(tester.takeException(), isNull);
    });
  }
}
