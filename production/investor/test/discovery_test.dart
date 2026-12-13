import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/discovery/data/discovery_repository.dart';
import 'package:shehnat_investor/features/discovery/presentation/bloc/discovery_bloc.dart';
import 'package:shehnat_investor/features/discovery/presentation/bloc/discovery_event.dart';

import 'participation_fixtures.dart';

const routeFilters = (
  query: 'INDIA',
  category: 'food',
  origin: 'IN',
  destination: 'AE',
);

void main() {
  test('discovery requests each server page with the same criteria', () async {
    final fixture = InvestorFixture()..discoveryHasMore = true;
    final repo = DiscoveryRepository(InvestorApi(fixture.client()));
    final first = await repo.load(filters: routeFilters);
    expect(first.hasMore, isTrue);
    expect(first.nextOffset, 1);
    final next = await repo.loadMore(first);
    expect(next.hasMore, isFalse);
    expect(next.listings.map((row) => row.name), [
      'Agricultural goods',
      'Second opportunity',
    ]);
    expect(next.nextOffset, 2);
    expect(fixture.discoveryQueries, [
      {
        'q': 'INDIA',
        'categoryId': 'food',
        'originCountryId': 'IN',
        'destinationCountryId': 'AE',
      },
      {
        'q': 'INDIA',
        'categoryId': 'food',
        'originCountryId': 'IN',
        'destinationCountryId': 'AE',
        'offset': '1',
      },
    ]);
  });

  test('discovery rejects listings contradicting exact server filters', () async {
    for (final field in ['category_id','origin_country_id','destination_country_id']) {
      final fixture = InvestorFixture()..discoveryContradictField=field;
      final client=fixture.client();
      addTearDown(client.close);
      final repo=DiscoveryRepository(InvestorApi(client));
      await expectLater(repo.load(filters:routeFilters),
        throwsA(isA<ApiException>().having((error)=>error.code,'code','discovery_page_changed')));
    }
  });

  test('contradictory continuation clears discovery results and requires refresh', () async {
    final fixture=InvestorFixture()
      ..discoveryHasMore=true
      ..discoveryContradictField='destination_country_id'
      ..discoveryContradictContinuationOnly=true;
    final client=fixture.client();
    final bloc=DiscoveryBloc(DiscoveryRepository(InvestorApi(client)),isCurrent:()=>true);
    addTearDown(client.close);
    addTearDown(bloc.close);
    final first=bloc.stream.firstWhere((s)=>s.data!=null);
    bloc.add(const DiscoveryFiltersChanged(routeFilters));
    expect((await first).data!.listings.length,1);
    final failed=bloc.stream.firstWhere((s)=>s.failed);
    bloc.add(const DiscoveryMoreRequested());
    final result=await failed;
    expect(result.data,isNull);
    expect(result.pageFailed,isFalse);
    fixture.discoveryContradictField=null;
    final refreshed=bloc.stream.firstWhere((s)=>s.data!=null);
    bloc.add(const DiscoveryRefreshRequested());
    expect((await refreshed).data!.listings.length,1);
    expect(bloc.state.filters,routeFilters);
  });

  test('discovery restarts when a promised next page disappears', () async {
    final fixture = InvestorFixture()..discoveryHasMore = true;
    final repo = DiscoveryRepository(InvestorApi(fixture.client()));
    final first = await repo.load();
    fixture.discoveryHasMore = false;
    await expectLater(
      repo.loadMore(first),
      throwsA(
        isA<ApiException>().having(
          (error) => error.code,
          'code',
          'discovery_page_changed',
        ),
      ),
    );
  });

  test(
    'empty server list is not replaced by synthetic opportunities',
    () async {
      final data = await DiscoveryRepository(
        InvestorApi(InvestorFixture(empty: true).client()),
      ).load();
      expect(data.listings, isEmpty);
    },
  );

  test('discovery keeps filtered server results across refresh', () async {
    final fixture = InvestorFixture();
    final bloc = DiscoveryBloc(
      DiscoveryRepository(InvestorApi(fixture.client())),
      isCurrent: () => true,
    );
    addTearDown(bloc.close);
    final loaded = bloc.stream.firstWhere((s) => s.data != null);
    bloc.add(const DiscoveryRefreshRequested());
    await loaded;
    const filters = (
      query: 'missing & empty',
      category: 'food',
      origin: null,
      destination: null,
    );
    final filtered = bloc.stream.firstWhere(
      (s) => s.filters == filters && s.data != null,
    );
    bloc.add(const DiscoveryFiltersChanged(filters));
    expect((await filtered).data!.listings, isEmpty);
    final refreshed = bloc.stream.firstWhere((s) => s.data != null);
    bloc.add(const DiscoveryRefreshRequested());
    expect((await refreshed).data!.listings, isEmpty);
    expect(fixture.discoveryQueries.last, {
      'q': 'missing & empty',
      'categoryId': 'food',
    });
  });

  test('a late response cannot replace results for newer criteria', () async {
    final fixture = InvestorFixture()..discoveryHasMore = true;
    final requested = fixture.discoveryRequested['Agricultural'] =
        Completer<void>();
    final response = fixture.discoveryResponses['Agricultural'] =
        Completer<void>();
    final bloc = DiscoveryBloc(
      DiscoveryRepository(InvestorApi(fixture.client())),
      isCurrent: () => true,
    );
    addTearDown(() async {
      if (!response.isCompleted) response.complete();
      if (!bloc.isClosed) await bloc.close();
    });
    final initial = bloc.stream.firstWhere((s) => s.data != null);
    bloc.add(const DiscoveryRefreshRequested());
    await initial;
    bloc.add(
      const DiscoveryFiltersChanged((
        query: 'Agricultural',
        category: null,
        origin: null,
        destination: null,
      )),
    );
    await requested.future;
    final latest = bloc.stream.firstWhere(
      (s) => s.filters.query == 'Second' && s.data != null,
    );
    bloc.add(
      const DiscoveryFiltersChanged((
        query: 'Second',
        category: null,
        origin: null,
        destination: null,
      )),
    );
    expect((await latest).data!.listings.single.name, 'Second opportunity');
    response.complete();
    await Future<void>.delayed(Duration.zero);
    expect(bloc.state.data!.listings.single.name, 'Second opportunity');
  });
}
