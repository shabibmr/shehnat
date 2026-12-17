import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/participation/presentation/bloc/participation_bloc.dart';
import 'package:shehnat_investor/features/participation/presentation/bloc/participation_event.dart';
import 'package:shehnat_investor/features/participation/presentation/bloc/participation_state.dart';
import 'package:shehnat_investor/participation/data.dart';

import 'participation_fixtures.dart';

Future<ParticipationState> confirmAfterChange(InvestorFixture fixture,
    void Function() change, {String amount = '5000'}) async {
  final api = InvestorApi(fixture.client());
  final data = await InvestorReadRepository(api).participation(fixtureListingId, fixture.store);
  final bloc = ParticipationBloc(api: api, store: fixture.store, listingId: fixtureListingId);
  addTearDown(bloc.close);
  final reviewed = bloc.stream.firstWhere((s) => s.reviewAmount == amount);
  bloc.add(AmountReviewed(amount, data.detail.review));
  await reviewed;
  final acknowledged = bloc.stream.firstWhere((s) => s.accepted);
  bloc.add(const RiskAcknowledged(true));
  await acknowledged;
  change();
  final done = bloc.stream.firstWhere((s) => s.error != null || s is ParticipationSucceeded);
  bloc.add(ContributionConfirmed(data));
  return done;
}

void main() {
  final cases = <String, void Function(InvestorFixture)>{
    'balance decreased': (f) => f.participationWalletOverrides = {'walletBalanceCents': '4999'},
    'remaining capacity decreased': (f) => f.participationListingOverrides = {'raised_cents': '96000', 'remaining_cents': '4000'},
    'minimum increased': (f) => f.participationListingOverrides = {'minimum_investment_cents': '6000'},
    'permission revoked': (f) => f.investmentPermission = false,
    'verification revoked': (f) => f.currentVerification = false,
    'server access denied': (f) => f.participationDetailDenied = true,
    'financial gate closed': (f) => f.participationWalletOverrides = {'financialExecutionEnabled': false},
    'unexpected currency': (f) => f.participationWalletOverrides = {'currency': 'EUR'},
    'negative available balance': (f) => f.participationWalletOverrides = {'walletBalanceCents': '-1'},
    'listing closed': (f) => f.participationListingOverrides = {'status': 'completed'},
  };
  for (final entry in cases.entries) {
    test('B06-21 fresh confirmation rejects ${entry.key} without dispatch or intent', () async {
      final f = InvestorFixture();
      final result = await confirmAfterChange(f, () => entry.value(f));
      expect(result, isA<ParticipationDraft>());
      expect(result.accepted, isFalse);
      expect(f.postedKeys, isEmpty);
      expect(f.store.entries, isEmpty);
    });
  }

  test('B06-21 exact remainder below minimum uses spendable balance without subtracting holds twice', () async {
    final f = InvestorFixture();
    final result = await confirmAfterChange(f, () {
      f.participationWalletOverrides = {
        'walletBalanceCents': '500',
        'withdrawalHoldCents': '10000',
        'complianceHoldCents': '20000',
        'withdrawalRestricted': true,
      };
      f.participationListingOverrides = {
        'raised_cents': '99500',
        'remaining_cents': '500',
      };
    }, amount: '500');
    expect(result, isA<ParticipationSucceeded>());
    expect(f.postedAmounts, ['500']);
    expect(f.writes, 1);
    expect(f.store.entries, isEmpty);
  });

  test('B06-21 same-key recovery remains available after balance and capacity decrease', () async {
    final f = InvestorFixture(failFirst: true);
    final api = InvestorApi(f.client());
    final repo = InvestorReadRepository(api);
    final data = await repo.participation(fixtureListingId, f.store);
    final bloc = ParticipationBloc(api: api, store: f.store, listingId: fixtureListingId);
    addTearDown(bloc.close);
    final reviewed = bloc.stream.firstWhere((s) => s.reviewAmount == '5000');
    bloc.add(AmountReviewed('5000', data.detail.review));
    await reviewed;
    final acknowledged = bloc.stream.firstWhere((s) => s.accepted);
    bloc.add(const RiskAcknowledged(true));
    await acknowledged;
    final failed = bloc.stream.firstWhere((s) => s.error != null);
    bloc.add(ContributionConfirmed(data));
    await failed;
    final saved = f.store.entries.values.single;
    f.participationWalletOverrides = {'walletBalanceCents': '0'};
    f.participationListingOverrides = {'raised_cents': '100000', 'remaining_cents': '0'};
    final current = await repo.participation(fixtureListingId, f.store);
    final reacknowledged = bloc.stream.firstWhere((s) => s.accepted);
    bloc.add(const RiskAcknowledged(true));
    await reacknowledged;
    final done = bloc.stream.firstWhere((s) => s is ParticipationSucceeded);
    bloc.add(ContributionConfirmed(current));
    await done;
    expect(f.postedKeys, [saved.key, saved.key]);
    expect(f.writes, 1);
    expect(f.store.entries, isEmpty);
  });
}
