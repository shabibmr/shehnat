import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/discovery/data/discovery_repository.dart';
import 'package:shehnat_investor/features/discovery/presentation/bloc/discovery_bloc.dart';
import 'package:shehnat_investor/features/discovery/presentation/bloc/discovery_event.dart';
import 'package:shehnat_investor/participation/data.dart';

import 'participation_fixtures.dart';

class _ChangedListingFixture extends InvestorFixture {
  Map<String, dynamic> overrides = {};

  @override
  Map<String, dynamic> disclosedListing() => {
    ...super.disclosedListing(),
    ...overrides,
  };
}

void main() {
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
