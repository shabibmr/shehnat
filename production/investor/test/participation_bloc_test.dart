import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/participation/presentation/bloc/participation_bloc.dart';
import 'package:shehnat_investor/features/participation/presentation/bloc/participation_event.dart';
import 'package:shehnat_investor/features/participation/presentation/bloc/participation_state.dart';
import 'package:shehnat_investor/participation/data.dart';

import 'participation_fixtures.dart';

void main() {
  test('review does not post; confirmation persists and returns receipt', () async {
    final fixture = InvestorFixture();
    final api = InvestorApi(fixture.client());
    final data = await InvestorReadRepository(api)
        .participation(fixtureListingId, fixture.store);
    final bloc = ParticipationBloc(api: api, store: fixture.store,
        listingId: fixtureListingId);
    addTearDown(bloc.close);
    final reviewed = bloc.stream.firstWhere((s) => s.reviewAmount == '5000');
    bloc.add(const AmountReviewed('5000'));
    await reviewed;
    expect(fixture.postedKeys, isEmpty);
    final accepted = bloc.stream.firstWhere((s) => s.accepted);
    bloc.add(const RiskAcknowledged(true));
    await accepted;
    final success = bloc.stream.firstWhere((s) => s is ParticipationSucceeded);
    bloc.add(ContributionConfirmed(data));
    bloc.add(ContributionConfirmed(data));
    await success;
    expect(fixture.postedAmounts, ['5000']);
    expect(fixture.writes, 1);
    expect(fixture.store.entries, isEmpty);
  });

  test('uncertain response retains intent and retry reuses the key', () async {
    final fixture = InvestorFixture(failFirst: true);
    final api = InvestorApi(fixture.client());
    final data = await InvestorReadRepository(api)
        .participation(fixtureListingId, fixture.store);
    final bloc = ParticipationBloc(api: api, store: fixture.store,
        listingId: fixtureListingId);
    addTearDown(bloc.close);
    final accepted = bloc.stream.firstWhere((s) => s.accepted);
    bloc.add(const AmountReviewed('5000'));
    bloc.add(const RiskAcknowledged(true));
    await accepted;
    final failed = bloc.stream.firstWhere((s) => s.error != null);
    bloc.add(ContributionConfirmed(data));
    final failure = await failed;
    final key = failure.pending!.key;
    expect(fixture.store.entries.values.single.key, key);
    final acknowledged = bloc.stream.firstWhere((s) => s.accepted);
    bloc.add(const RiskAcknowledged(true));
    await acknowledged;
    final success = bloc.stream.firstWhere((s) => s is ParticipationSucceeded);
    bloc.add(ContributionConfirmed(data));
    await success;
    expect(fixture.postedKeys, [key, key]);
    expect(fixture.writes, 1);
    expect(fixture.store.entries, isEmpty);
  });
}
