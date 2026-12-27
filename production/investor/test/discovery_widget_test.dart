import 'package:shehnat_investor/features/portfolio/presentation/payout_figures.dart';
import 'package:shehnat_investor/widgets/opportunity_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shehnat_investor/features/discovery/presentation/bloc/discovery_bloc.dart';
import 'package:shehnat_investor/features/discovery/presentation/bloc/discovery_event.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/widgets/investor_hero_art.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_event.dart';

import 'participation_fixtures.dart';
import 'participation_test.dart' show start, review, click, reveal;

import 'information_assertions.dart';

void main() {
  testWidgets('illustrated detail retains approved financial facts and no writes', (
    tester,
  ) async {
    final f = InvestorFixture();
    final router = await start(tester, f);
    router.go('/shipments/$fixtureListingId');
    await tester.pumpAndSettle();
    final art = find.byKey(const Key('opportunity-detail-art'));
    expect(art, findsOneWidget);
    expect(tester.widget<InvestorHeroArt>(art).illustration,
      InvestorIllustration.goods);
    expect(find.byKey(const Key('opportunity-overview')), findsOneWidget);
    expect(find.byKey(const Key('opportunity-stages')), findsOneWidget);
    expect(find.text('Shipment stages'), findsOneWidget);
    expect(find.text('Funding open'), findsWidgets);
    expect(find.text('Settled'), findsOneWidget);
    expect(find.text('Understand the risk'), findsNothing);
    expect(find.text('Opportunity Details'), findsOneWidget);
    expect(find.byKey(const Key('opportunity-deal-amount')), findsOneWidget);
    expect(find.text('Investor profit share'), findsOneWidget);
    expect(find.byIcon(Icons.refresh), findsNothing);
    await tester.tap(find.byKey(const Key('opportunity-tab-calculator')));
    await tester.pumpAndSettle();
    await reveal(tester, find.text('How it’s worked out'));
    expect(find.byKey(const Key('investment-calculator')), findsOneWidget);
    await reveal(tester, find.byKey(const Key('opportunity-tab-documents')));
    await tester.tap(find.byKey(const Key('opportunity-tab-documents')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('opportunity-documents')), findsOneWidget);
    expect(
      find.text('Shipment documents are not available in the app yet.'),
      findsOneWidget,
    );
    expect(f.writes, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('opportunity page reads again when pulled down', (tester) async {
    final f = InvestorFixture();
    var reads = 0;
    f.intercept = (r) async {
      if (r.url.path.endsWith('/progress')) reads++;
      return null;
    };
    final router = await start(tester, f);
    router.go('/shipments/$fixtureListingId');
    await tester.pumpAndSettle();
    final before = reads;
    await tester.fling(
      find.byKey(const Key('opportunity-overview')),
      const Offset(0, 400),
      1000,
    );
    await tester.pumpAndSettle();
    expect(reads, greaterThan(before));
  });

  for (final (status, remaining, reason) in [
    ('live', '0', 'Funding is full.'),
    ('expired', '80000', 'The funding period has expired.'),
    ('cancelled', '80000', 'This opportunity was cancelled.'),
    ('sold', '80000', 'Goods have been sold; funding is closed.'),
  ]) {
    testWidgets('closed listing $status/$remaining exposes reason without action', (tester) async {
      final f = InvestorFixture()
        ..participationListingOverrides = {
          'status': status,
          'remaining_cents': remaining,
          if (remaining == '0') 'raised_cents': '100000',
        };
      final router = await start(tester, f);
      router.go('/shipments/$fixtureListingId');
      await tester.pumpAndSettle();
      expect(find.text(reason), findsWidgets);
      expect(find.byKey(const Key('open-investment-calculator')), findsNothing);
      expect(f.writes, 0);
    });
  }

  testWidgets('explore card drops repeated lines and pulls to refresh', (
    tester,
  ) async {
    final f = InvestorFixture(invested: false);
    final router = await start(tester, f);
    router.go('/shipments');
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.refresh), findsNothing);
    expect(find.textContaining('opportunities shown'), findsNothing);
    expect(find.text('Capital is at risk.'), findsNothing);
    expect(find.text('No quantities recorded.'), findsNothing);
    expect(find.text('45 days'), findsOneWidget);
    expect(find.textContaining(r'/$1,000'), findsOneWidget);
    for (final gone in ['Target', 'Minimum', 'Est. margin']) {
      expect(find.text(gone), findsNothing);
    }
    expect(find.text('View opportunity'), findsNothing);
    expect(find.bySemanticsLabel(RegExp('View opportunity')), findsOneWidget);
    final reads = f.discoveryQueries.length;
    await tester.fling(
      find.byType(OpportunityCard),
      const Offset(0, 400),
      1000,
    );
    await tester.pumpAndSettle();
    expect(f.discoveryQueries.length, greaterThan(reads));
  });
  testWidgets(
    'discovery searches beyond the first page without manually loading it',
    (tester) async {
      final fixture = InvestorFixture()..discoveryHasMore = true;
      final router = await start(tester, fixture);
      router.go('/shipments');
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Search and filters'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('discovery-search')),
        'Second',
      );
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();
      expect(find.text('Second opportunity'), findsOneWidget);
      expect(find.text('Agricultural goods'), findsNothing);
      expect(find.byType(OpportunityCard), findsOneWidget);
      expect(fixture.discoveryQueries.last, {'q': 'Second'});
    },
  );
  testWidgets('silent discovery refresh invalidates forbidden cached reads', (tester) async {
    final f = InvestorFixture()..discoveryHasMore = true;
    final router = await start(tester, f);
    router.go('/shipments');
    await tester.pumpAndSettle();
    final control = find.byKey(const Key('discovery-filters'));
    final bloc = tester.element(control).read<DiscoveryBloc>();
    expect(bloc.state.data, isNotNull);
    f.intercept = (request) async => request.url.path == '/api/v1/listings'
        ? http.Response('{"code":"forbidden"}', 403)
        : null;
    bloc.add(const DiscoveryRefreshRequested(silent: true));
    await tester.pumpAndSettle();
    expect(bloc.state.data, isNull);
    expect(bloc.state.forbidden, isTrue);
    expect(bloc.state.loadingMore, isFalse);
    expect(find.text('Agricultural goods'), findsNothing);
    expect(f.writes, 0);
  });

  testWidgets('transient silent refresh exposes retry and blocks stale paging', (tester) async {
    final f = InvestorFixture()..discoveryHasMore = true;
    final router = await start(tester, f);
    router.go('/shipments');
    await tester.pumpAndSettle();
    final bloc = tester.element(find.byKey(const Key('discovery-filters'))).read<DiscoveryBloc>();
    f.listingsFailure = true;
    bloc.add(const DiscoveryRefreshRequested(silent: true));
    await tester.pumpAndSettle();
    expect(bloc.state.refreshFailed, isTrue);
    expect(bloc.state.data, isNotNull);
    final reads = f.listingReads;
    bloc.add(const DiscoveryMoreRequested());
    await tester.pumpAndSettle();
    expect(f.listingReads, reads);
    f.listingsFailure = false;
    bloc.add(const DiscoveryRefreshRequested());
    await tester.pumpAndSettle();
    expect(bloc.state.refreshFailed, isFalse);
    expect(bloc.state.data, isNotNull);
    expect(f.writes, 0);
  });

  testWidgets('dashboard shows exact loaded totals and partial-page warning', (
    tester,
  ) async {
    final f = InvestorFixture()..portfolioHasMore = true;
    await start(tester, f);
    expectMetric(tester, 'In active shipments', r'$50.00');
    expectMetric(tester, 'Invested', r'$50.00');
    expect(find.text('Recorded refunds'), findsNothing);
    expect(find.text('Showing part of your holdings.'), findsOneWidget);
    expect(find.text('Withdrawal holds'), findsNothing);
  });
  testWidgets(
    'Investments leads with the account-wide net invested, without counts',
    (tester) async {
      final f = InvestorFixture()
        ..portfolioHasMore = true
        ..portfolioSummary = {
          'contributedCents': '15000',
          'refundedCents': '0',
          'holdingCount': '5',
          'statusCounts': {'live': '2', 'completed': '2', 'other': '1'},
        };
      final router = await start(tester, f);
      expect(find.text('Other'), findsNothing);
      router.go('/portfolio');
      await tester.pumpAndSettle();
      expect(find.text('Net invested'), findsOneWidget);
      expect(find.text(r'$150.00'), findsOneWidget);
      expect(find.textContaining('Active holdings'), findsNothing);
    },
  );
  testWidgets('dashboard distinguishes posted loss from projected proceeds', (
    tester,
  ) async {
    final f = InvestorFixture()..statementJourney = true;
    await start(tester, f);
    // Home gives the result once; the rest is on the settlement page.
    expectMetric(tester, 'Posted profit / loss', r'-$1.01', count: 1);
    expect(find.text('Posted capital'), findsNothing);
    final link = find.byTooltip('View posted settlements');
    await tester.ensureVisible(link);
    await tester.pumpAndSettle();
    await tester.tap(link);
    await tester.pumpAndSettle();
    expect(find.byType(PayoutFigures), findsWidgets);
    expect(find.text(r'Capital $50.00 · Loss $1.01'), findsWidgets);
    expect(find.text(r'$48.99'), findsWidgets);
    expect(
      find.text(
        'All posted allocations in this statement are loaded. Expected returns are not included. Recorded payout is not proof of external payment.',
      ),
      findsNothing,
    );
  });
  testWidgets(
    'discovery search keeps focus, combines filters and clears them',
    (tester) async {
      final f = InvestorFixture(invested: false);
      final router = await start(tester, f);
      router.go('/shipments');
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Search and filters'));
      await tester.pumpAndSettle();
      final search = find.byKey(const Key('discovery-search'));
      await tester.enterText(search, 'missing');
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();
      expect(find.text('No matching opportunities'), findsOneWidget);
      final editable = find.descendant(
        of: search,
        matching: find.byType(EditableText),
      );
      expect(tester.widget<EditableText>(editable).focusNode.hasFocus, isTrue);
      await tester.enterText(search, 'India');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();
      expect(find.byType(OpportunityCard), findsOneWidget);
      final fields = find.byType(DropdownButtonFormField<String>);
      expect(fields, findsNWidgets(3));
      await tester.ensureVisible(fields.at(0));
      await tester.tap(fields.at(0));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Food').last);
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();
      await tester.ensureVisible(fields.at(1));
      await tester.tap(fields.at(1));
      await tester.pumpAndSettle();
      await tester.tap(find.text('India').last);
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();
      await tester.ensureVisible(fields.at(2));
      await tester.tap(fields.at(2));
      await tester.pumpAndSettle();
      await tester.tap(find.text('United Arab Emirates').last);
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();
      expect(find.byType(OpportunityCard), findsOneWidget);
      await tester.ensureVisible(find.text('Clear filters'));
      await tester.tap(find.text('Clear filters'));
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();
      expect(tester.widget<TextFormField>(search).controller!.text, isEmpty);
      expect(find.byType(OpportunityCard), findsOneWidget);
    },
  );
  testWidgets(
    'discovery failure retries and session replacement resets search',
    (tester) async {
      final f = InvestorFixture(invested: false);
      final router = await start(tester, f);
      f.listingsFailure = true;
      router.go('/shipments');
      await tester.pumpAndSettle();
      expect(find.text('Unable to load'), findsOneWidget);
      f.listingsFailure = false;
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text('Agricultural goods'), findsOneWidget);
      await tester.tap(find.byTooltip('Search and filters'));
      await tester.pumpAndSettle();
      final search = find.byKey(const Key('discovery-search'));
      await tester.enterText(search, 'missing');
      await tester.pumpAndSettle();
      final auth = BlocProvider.of<AuthBloc>(tester.element(search));
      auth.add(const AuthSignOutRequested());
      await tester.pumpAndSettle();
      auth.add(const AuthCredentialSubmitted('new'));
      await tester.pumpAndSettle();
      router.go('/shipments');
      await tester.pumpAndSettle();
      expect(find.text('Agricultural goods'), findsOneWidget);
    },
  );
  testWidgets(
    'shipment detail separates expected from recorded financial values',
    (tester) async {
      final f = InvestorFixture();
      final router = await start(tester, f);
      router.go('/shipments/$fixtureListingId');
      await tester.pumpAndSettle();
      await reveal(tester, find.text('Shipment tracking'));
      await tester.tap(find.text('Shipment tracking'));
      await tester.pumpAndSettle();
      expectMetric(tester, 'Expected cost', r'$1,000.00');
      expectMetric(tester, 'Recorded paid expenses', r'$10.00');
      // Nothing received shows nothing.
      expect(find.text('Recorded received sales'), findsNothing);
      expect(f.writes, 0);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('confirmed contribution refreshes previously loaded discovery', (
    tester,
  ) async {
    final f = InvestorFixture(invested: false)..hideFundedListing = true;
    final router = await start(tester, f);
    router.go('/shipments');
    await tester.pumpAndSettle();
    expect(find.text('Agricultural goods'), findsOneWidget);
    final before = f.listingReads;
    await review(tester, router);
    await click(tester, 'Confirm investment');
    expect(f.writes, 1);
    router.go('/shipments');
    await tester.pumpAndSettle();
    expect(f.listingReads, greaterThan(before));
    expect(find.text('No opportunities available'), findsOneWidget);
  });

  testWidgets('Explore leaves out what the investor already holds', (
    tester,
  ) async {
    final f = InvestorFixture();
    final router = await start(tester, f);
    router.go('/shipments');
    await tester.pumpAndSettle();
    expect(find.text('Agricultural goods'), findsNothing);
    expect(find.text('No opportunities available'), findsOneWidget);
    expect(f.postedKeys, isEmpty);
  });
}
