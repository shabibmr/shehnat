import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/participation/data.dart';
import 'package:shehnat_investor/features/investor_data/presentation/financial_scope.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_state.dart';
import 'package:shehnat_investor/participation/submission.dart';

import 'participation_fixtures.dart';

void main() {
  test('version-pinned holding rejects a mismatched response', () async {
    final fixture = InvestorFixture();
    final client = fixture.client();
    addTearDown(client.close);
    final repo = InvestorReadRepository(InvestorApi(client));
    expect((await repo.holding(fixtureListingId, versionId: 'version-1'))
        .holding.versionId, 'version-1');
    await expectLater(
      repo.holding(fixtureListingId, versionId: 'another-version'),
      throwsA(isA<ApiException>()
          .having((error) => error.status, 'status', 409)
          .having((error) => error.code, 'code', 'portfolio_version_conflict')),
    );
    expect(fixture.postedKeys, isEmpty);
  });

  test('detail lease releases versioned loaders only after the last owner leaves', () async {
    final fixture = InvestorFixture();
    final client = fixture.client();
    addTearDown(client.close);
    final scope = FinancialScope(InvestorReadRepository(InvestorApi(client)), fixture.store);
    addTearDown(scope.close);
    scope.retainListing(fixtureListingId);
    scope.retainListing(fixtureListingId);
    final old = scope.holding(fixtureListingId, versionId: 'version-1');
    await old.stream.firstWhere((state) => state is ReadReady<HoldingData>);
    scope.releaseListing(fixtureListingId);
    expect(old.isClosed, isFalse);
    expect(identical(scope.holding(fixtureListingId, versionId: 'version-1'), old), isTrue);
    final closed = old.stream.drain<void>();
    scope.releaseListing(fixtureListingId);
    await closed;
    expect(old.isClosed, isTrue);
    scope.retainListing(fixtureListingId);
    final fresh = scope.holding(fixtureListingId, versionId: 'version-1');
    expect(identical(fresh, old), isFalse);
    await fresh.stream.firstWhere((state) => state is ReadReady<HoldingData>);
    final freshClosed = fresh.stream.drain<void>();
    scope.releaseListing(fixtureListingId);
    await freshClosed;
    expect(fresh.isClosed, isTrue);
    expect(fixture.postedKeys, isEmpty);
  });

  test('portfolio repository rejects contradictory summaries at the read boundary', () async {
    final fixture = InvestorFixture()..portfolioSummary = {
      'contributedCents': '4999',
      'refundedCents': '0',
      'holdingCount': '1',
    };
    final client = fixture.client();
    addTearDown(client.close);
    final repo = InvestorReadRepository(InvestorApi(client));
    await expectLater(repo.portfolio(), throwsA(isA<ApiException>()
      .having((error) => error.code, 'code', 'financial_snapshot_changed')));
    fixture.portfolioSummary = {
      'contributedCents': '5000',
      'refundedCents': '0',
      'holdingCount': '1',
    };
    final valid = await repo.portfolio();
    expect(valid.items.single.netContributedCents, '5000');
    expect(fixture.postedKeys, isEmpty);
  });

  test('repository loads all financial read models', () async {
    final fixture = InvestorFixture();
    final client = fixture.client();
    addTearDown(client.close);
    final repo = InvestorReadRepository(InvestorApi(client));
    expect((await repo.listings()).single.id, fixtureListingId);
    expect((await repo.listing(fixtureListingId)).listing.id, fixtureListingId);
    expect((await repo.wallet()).walletBalanceCents, '100000');
    expect((await repo.transactions()).items, isEmpty);
    expect((await repo.portfolio()).items.single.id, fixtureListingId);
    expect((await repo.holding(fixtureListingId)).contributions.single.id,
        'contribution-1');
  });

  test('participation restores only the current account and listing intent',
      () async {
    final fixture = InvestorFixture();
    final client = fixture.client();
    addTearDown(client.close);
    final repo = InvestorReadRepository(InvestorApi(client));
    const own = PendingContribution(amountCents: '5000', key: 'own-key');
    await fixture.store.write('other-account', fixtureListingId,
        const PendingContribution(amountCents: '7000', key: 'other-key'));
    expect((await repo.participation(fixtureListingId, fixture.store)).pending,
        isNull);
    await fixture.store.write('account-1', fixtureListingId, own);
    final context = await repo.participation(fixtureListingId, fixture.store);
    expect(context.eligible, isTrue);
    expect(context.pending?.key, 'own-key');
    expect(context.pending?.amountCents, '5000');
    expect(fixture.postedKeys, isEmpty);
  });

  test('participation preserves approval and execution restrictions', () async {
    final fixture = InvestorFixture(verified: false, enabled: false);
    final client = fixture.client();
    addTearDown(client.close);
    final repo = InvestorReadRepository(InvestorApi(client));
    final context = await repo.participation(fixtureListingId, fixture.store);
    expect(context.eligible, isFalse);
    expect(context.wallet.financialExecutionEnabled, isFalse);
    expect(fixture.postedKeys, isEmpty);
  });

  test('posted returns summary rejects a broken realized identity', () async {
    final fixture = InvestorFixture()..returnsSummary = {
      'allocationCount': '1',
      'capitalCents': '5000',
      'profitLossCents': '-101',
      'payoutCents': '5000',
      'snapshot': 'ab' * 32,
    };
    final client = fixture.client();
    addTearDown(client.close);
    final repo = InvestorReadRepository(InvestorApi(client));
    await expectLater(repo.postedReturnsSummary(), throwsFormatException);
    fixture.returnsSummary = {
      'allocationCount': '0',
      'capitalCents': '0',
      'profitLossCents': '0',
      'payoutCents': '0',
      'snapshot': '00' * 32,
    };
    final empty = await repo.postedReturnsSummary();
    expect(empty.allocationCount, '0');
    expect(empty.profitLossCents, '0');
    fixture.returnsSummary = {
      'allocationCount': '1',
      'capitalCents': '5000',
      'profitLossCents': '100',
      'payoutCents': '5100',
      'snapshot': 'cd' * 32,
    };
    final realized = await repo.postedReturnsSummary();
    expect(realized.capitalCents, '5000');
    expect(realized.payoutCents, '5100');
    expect(fixture.postedKeys, isEmpty);
  });

  test('confirmed contribution refresh reloads the realized summary', () async {
    final fixture = InvestorFixture();
    final client = fixture.client();
    addTearDown(client.close);
    final scope = FinancialScope(InvestorReadRepository(InvestorApi(client)), fixture.store);
    addTearDown(scope.close);
    final bloc = scope.postedReturnsSummary;
    final first = await bloc.stream.firstWhere((state) => state is ReadReady<PostedReturnsSummary>);
    expect((first as ReadReady<PostedReturnsSummary>).value.allocationCount, '0');
    fixture.returnsSummary = {
      'allocationCount': '1',
      'capitalCents': '5000',
      'profitLossCents': '100',
      'payoutCents': '5100',
      'snapshot': 'ef' * 32,
    };
    scope.refreshAfterContribution(fixtureListingId);
    final next = await bloc.stream.firstWhere((state) =>
      state is ReadReady<PostedReturnsSummary> && state.value.allocationCount == '1');
    expect((next as ReadReady<PostedReturnsSummary>).value.payoutCents, '5100');
    expect(fixture.postedKeys, isEmpty);
  });

  test('listing margin and loaded profit months use exact cents', () {
    final progress = ListingProgress.fromJson({
      'listingId': fixtureListingId,
      'stage': 1,
      'expectedCostCents': '100000',
      'expectedSaleCents': '120000',
      'paidExpenseCents': '1000',
      'receivedSaleCents': '0',
      'shipments': <Object?>[],
    });
    expect(progress.expectedMarginCents, '20000');

    final returns = PostedReturns.fromJson({
      'items': [
        {
          'allocation_id': 'a1',
          'listing_id': fixtureListingId,
          'contribution_id': 'c1',
          'capital_cents': '5000',
          'profit_loss_cents': '-101',
          'payout_cents': '4899',
          'posted_at': '2026-12-10T10:00:00Z',
        },
        {
          'allocation_id': 'a2',
          'listing_id': fixtureListingId,
          'contribution_id': 'c2',
          'capital_cents': '1000',
          'profit_loss_cents': '50',
          'payout_cents': '1050',
          'posted_at': '2026-12-31T23:00:00Z',
        },
        {
          'allocation_id': 'a3',
          'listing_id': fixtureListingId,
          'contribution_id': 'c3',
          'capital_cents': '2000',
          'profit_loss_cents': '25',
          'payout_cents': '2025',
          'posted_at': '2026-11-01T00:00:00Z',
        },
      ],
      'hasMore': true,
    });
    expect(returns.loadedProfitByMonth, [
      (month: '2026-11', profitLossCents: '25'),
      (month: '2026-12', profitLossCents: '-51'),
    ]);
    expect(PostedReturns.fromJson({'items': <Object?>[], 'hasMore': false}).loadedProfitByMonth, isEmpty);
  });
}
