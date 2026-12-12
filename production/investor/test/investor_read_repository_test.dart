import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/participation/data.dart';
import 'package:shehnat_investor/features/investor_data/presentation/financial_scope.dart';
import 'package:shehnat_investor/participation/submission.dart';

import 'participation_fixtures.dart';

void main() {
  test('version-pinned holding rejects a mismatched response',() async {
    final fixture=InvestorFixture();
    final client=fixture.client();
    addTearDown(client.close);
    final repo=InvestorReadRepository(InvestorApi(client));
    expect((await repo.holding(fixtureListingId,versionId:'version-1')).holding.versionId,'version-1');
    await expectLater(repo.holding(fixtureListingId,versionId:'another-version'),throwsA(isA<ApiException>()));
  });

  test('detail lease releases old loaders only after last owner leaves',() async {
    final fixture=InvestorFixture();
    final client=fixture.client();
    addTearDown(client.close);
    final scope=FinancialScope(InvestorReadRepository(InvestorApi(client)),fixture.store);
    addTearDown(scope.close);
    scope.retainListing(fixtureListingId);
    scope.retainListing(fixtureListingId);
    final old=scope.holding(fixtureListingId);
    scope.releaseListing(fixtureListingId);
    expect(identical(scope.holding(fixtureListingId),old),isTrue);
    scope.releaseListing(fixtureListingId);
    scope.retainListing(fixtureListingId);
    expect(identical(scope.holding(fixtureListingId),old),isFalse);
    scope.releaseListing(fixtureListingId);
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
}
