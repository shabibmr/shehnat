import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_event.dart';
import 'package:shehnat_investor/features/investor_data/presentation/financial_scope.dart';
import 'package:shehnat_investor/participation/submission.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/discovery/data/discovery_repository.dart';
import 'package:shehnat_investor/features/discovery/presentation/bloc/discovery_bloc.dart';
import 'package:shehnat_investor/features/discovery/presentation/bloc/discovery_event.dart';
import 'package:shehnat_investor/participation/data.dart';

import 'participation_fixtures.dart';
import 'participation_test.dart' show start, review, reveal, click;

class _ChangedListingFixture extends InvestorFixture {
  Map<String, dynamic> overrides = {};

  @override
  Map<String, dynamic> disclosedListing() => {
    ...super.disclosedListing(),
    ...overrides,
  };
}

void main() {
  testWidgets('legacy empty posted response does not imply account-wide zero',
      (tester) async {
    await start(tester, InvestorFixture());
    expect(find.text('No posted allocations returned; account-wide totals are unavailable.'),
        findsOneWidget);
    expect(find.text('Posted profit / loss · USD 0.00'), findsNothing);
    expect(find.text('Realized profit / loss · USD 0.00'), findsOneWidget);
    expect(find.text('Expected listing margin is expected sale minus expected cost on each opportunity. It is not an investor entitlement.'), findsOneWidget);
    expect(find.text('Expected listing margin · USD 200.00'), findsOneWidget);
    expect(find.text('Expected sale minus expected cost. Not an investor entitlement.'), findsOneWidget);
    expect(find.text('No posted profit or loss to chart.'), findsOneWidget);
    expect(find.text('Agricultural goods: operational completion date unavailable.'), findsOneWidget);
    expect(find.text('Posted allocations in this snapshot: 0'), findsOneWidget);
  });

  testWidgets('refreshed funding limits disable a new confirmation',
      (tester) async {
    final fixture = _ChangedListingFixture();
    final router = await start(tester, fixture);
    await review(tester, router);
    final scope = tester.element(find.byType(Checkbox)).read<FinancialScope>();
    fixture.overrides = {'raised_cents': '99000', 'remaining_cents': '1000'};
    scope.participation(fixtureListingId).add(const ReadRequested());
    await tester.pumpAndSettle();
    expect(find.text('Current funding or eligibility changed'), findsOneWidget);
    expect(find.text('The amount exceeds the remaining funding.'), findsOneWidget);
    await reveal(tester, find.text('Confirm contribution'));
    await tester.tap(find.text('Confirm contribution'));
    await tester.pumpAndSettle();
    expect(fixture.postedKeys, isEmpty);
    expect(fixture.store.entries, isEmpty);
  });

  testWidgets('saved review does not substitute current terms during recovery',
      (tester) async {
    final fixture = _ChangedListingFixture()..approvedVersion = 'version-2';
    const saved = PendingContribution(
      amountCents: '5000',
      key: 'saved-a03',
      review: InvestmentReview('version-1', 'listing_settlement', 1),
    );
    await fixture.store.write('account-1', fixtureListingId, saved);
    final router = await start(tester, fixture);
    router.go('/shipments/$fixtureListingId/invest');
    await tester.pumpAndSettle();
    expect(find.textContaining('Original reviewed revision: version-1'),
        findsOneWidget);
    expect(find.textContaining('Investor share ·'), findsNothing);
    expect(find.text('Original terms are not available in the current response. Current listing terms are not substituted.'),
        findsOneWidget);
    await reveal(tester, find.byType(Checkbox));
    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    await click(tester, 'Retry same contribution');
    expect(fixture.postedKeys, [saved.key]);
    expect(fixture.postedReviews.single, saved.review!.toJson());
    expect(find.text('Contribution confirmed'), findsOneWidget);
  });

  test('malformed discovery continuation invalidates loaded opportunities',
      () async {
    final fixture = _ChangedListingFixture()..discoveryHasMore = true;
    final bloc = DiscoveryBloc(
      DiscoveryRepository(InvestorApi(fixture.client())),
      isCurrent: () => true,
    );
    addTearDown(bloc.close);
    final initial = bloc.stream.firstWhere((s) => s.data != null);
    bloc.add(const DiscoveryRefreshRequested());
    expect((await initial).data!.hasMore, isTrue);

    fixture.overrides = {'funding_target_cents': null};
    final invalid = bloc.stream.firstWhere((s) => s.failed || s.pageFailed);
    bloc.add(const DiscoveryMoreRequested());
    final result = await invalid;
    expect(result.failed, isTrue);
    expect(result.pageFailed, isFalse);
    expect(result.data, isNull);

    fixture.overrides = {};
    final recovered = bloc.stream.firstWhere((s) => s.data != null);
    bloc.add(const DiscoveryRefreshRequested());
    expect((await recovered).data!.listings.single.id, fixtureListingId);
  });

  test('transient discovery continuation failure retains retryable results',
      () async {
    final fixture = _ChangedListingFixture()..discoveryHasMore = true;
    final bloc = DiscoveryBloc(
      DiscoveryRepository(InvestorApi(fixture.client())),
      isCurrent: () => true,
    );
    addTearDown(bloc.close);
    final initial = bloc.stream.firstWhere((s) => s.data != null);
    bloc.add(const DiscoveryRefreshRequested());
    await initial;
    fixture.listingsFailure = true;
    final failure = bloc.stream.firstWhere((s) => s.pageFailed);
    bloc.add(const DiscoveryMoreRequested());
    expect((await failure).data!.listings.single.id, fixtureListingId);
    fixture.listingsFailure = false;
    final recovered = bloc.stream.firstWhere(
      (s) => !s.loadingMore && s.data?.listings.length == 2,
    );
    bloc.add(const DiscoveryMoreRequested());
    expect((await recovered).pageFailed, isFalse);
  });

  test('listing details and contribution context reject wrong listing ID',
      () async {
    final fixture = _ChangedListingFixture()
      ..overrides = {'id': '00000000-0000-4000-8000-000000000099'};
    final repo = InvestorReadRepository(InvestorApi(fixture.client()));
    await expectLater(repo.listing(fixtureListingId), throwsFormatException);
    await expectLater(
      repo.participation(fixtureListingId, fixture.store),
      throwsFormatException,
    );
    expect(fixture.postedKeys, isEmpty);
    expect(fixture.store.entries, isEmpty);
  });

  test('listing detail rejects absent approved terms and accepts valid retry',
      () async {
    final fixture = _ChangedListingFixture();
    final repo = InvestorReadRepository(InvestorApi(fixture.client()));
    for (final fields in <Map<String, dynamic>>[
      {'approved_version_id': ' '},
      {'financial_rule_code': ''},
      {'financial_rule_revision': 0},
    ]) {
      fixture.overrides = fields;
      await expectLater(repo.listing(fixtureListingId), throwsFormatException);
      await expectLater(
        repo.participation(fixtureListingId, fixture.store),
        throwsFormatException,
      );
    }
    fixture.overrides = {};
    expect((await repo.listing(fixtureListingId)).listing.id, fixtureListingId);
    expect(
      (await repo.participation(fixtureListingId, fixture.store)).detail.review,
      (await repo.listing(fixtureListingId)).review,
    );
    expect(fixture.postedKeys, isEmpty);
  });
}
