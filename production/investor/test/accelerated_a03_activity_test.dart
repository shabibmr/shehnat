import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/features/activity/presentation/account_activity_panel.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/activity/data/account_activity.dart';
import 'package:shehnat_investor/features/discovery/data/discovery_repository.dart';
import 'package:shehnat_investor/participation/data.dart';

import 'participation_fixtures.dart';
import 'participation_test.dart' show start, reveal;

const walletEvent = {
  'id': '00000000-0000-4000-8000-000000000001',
  'kind': 'wallet',
  'amount_cents': '-5000',
  'occurred_at': '2026-12-13T10:00:00Z',
};
const inboxEvent = {
  'id': '00000000-0000-4000-8000-000000000002',
  'kind': 'inbox',
  'amount_cents': null,
  'occurred_at': '2026-12-13T09:00:00Z',
};

class _MalformedCatalogue extends InvestorFixture {
  @override
  Map<String, dynamic> disclosedListing() => {
    ...super.disclosedListing(),
    'minimum_investment_cents': '100001',
  };
}

class _ReferencedCatalogue extends InvestorFixture {
  @override
  Map<String, dynamic> disclosedListing() => {
    ...super.disclosedListing(),
    'listing_number': 'SHP-001',
  };
}

void main() {
  testWidgets('activity source filters only loaded events and keeps navigation read-only',
      (tester) async {
    final fixture = InvestorFixture()..accountEvents = [walletEvent, inboxEvent];
    final router = await start(tester, fixture);
    router.go('/profile');
    await tester.pumpAndSettle();
    await reveal(tester, find.text('2 of 2 recent events shown'));
    final activityTiles = find.descendant(of:find.byType(AccountActivityPanel),matching:find.byType(ShehnatTransactionTile));
    final tile = tester.widget<ShehnatTransactionTile>(activityTiles);
    expect(tile.title,'Wallet entry posted');
    expect(tile.amount,r'-$50.00');
    expect(find.text('Request status is not proof of external payment. Refer to the wallet ledger for posted balances.'),findsNothing);
    final filter = find.byKey(const ValueKey('activity-source-inbox'));
    await reveal(tester, filter);
    await tester.tap(filter);
    await tester.pumpAndSettle();
    expect(find.text('1 of 2 recent events shown'), findsOneWidget);
    expect(find.text('Wallet entry posted'), findsNothing);
    expect(find.text('Inbox notification delivered'), findsOneWidget);
    expect(activityTiles,findsNothing);
    final link = find.text('Open notification inbox');
    await reveal(tester, link);
    await tester.tap(link);
    await tester.pumpAndSettle();
    expect(router.routeInformationProvider.value.uri.path, '/profile/notifications');
    expect(find.byKey(const Key('screen-PROF-NOTIF')), findsOneWidget);
    expect(find.text('Your delivered in-app account notices.'), findsOneWidget);
    expect(fixture.postedKeys, isEmpty);
  });

  test('inbox amount must be explicitly absent rather than silently omitted', () {
    final malformed = Map<String, dynamic>.of(inboxEvent)..remove('amount_cents');
    expect(() => readAccountActivity({'items': [malformed]}), throwsFormatException);
  });

  test('dashboard and discovery reject the same malformed catalogue', () async {
    final api = InvestorApi(_MalformedCatalogue().client());
    await expectLater(InvestorReadRepository(api).listings(), throwsFormatException);
    await expectLater(DiscoveryRepository(api).load(), throwsFormatException);
  });

  testWidgets('opportunity details show the server listing reference', (tester) async {
    final router = await start(tester, _ReferencedCatalogue());
    router.go('/shipments/$fixtureListingId');
    await tester.pumpAndSettle();
    expect(find.text('Listing reference: SHP-001'), findsOneWidget);
  });
}
