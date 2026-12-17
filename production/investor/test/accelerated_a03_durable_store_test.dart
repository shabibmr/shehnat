import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/participation/presentation/bloc/participation_bloc.dart';
import 'package:shehnat_investor/features/participation/presentation/bloc/participation_event.dart';
import 'package:shehnat_investor/features/participation/presentation/bloc/participation_state.dart';
import 'package:shehnat_investor/participation/data.dart';
import 'package:shehnat_investor/participation/submission.dart';

import 'participation_fixtures.dart';

enum _WriteFault { silentLoss, lostAcknowledgment, replacement, none }

final class _FaultyStore implements PendingStore {
  _FaultyStore(this.inner, this.fault);
  final MemoryPendingStore inner;
  _WriteFault fault;
  PendingContribution? attempted;

  @override
  Future<PendingContribution?> read(String accountId, String listingId) =>
      inner.read(accountId, listingId);

  @override
  Future<void> clear(String accountId, String listingId) =>
      inner.clear(accountId, listingId);

  @override
  Future<void> write(String accountId, String listingId, PendingContribution p) async {
    attempted = p;
    if (fault == _WriteFault.silentLoss) return;
    if (fault == _WriteFault.replacement) {
      await inner.write(accountId, listingId, PendingContribution(
        amountCents: '6000', key: 'replacement-key', review: p.review,
      ));
      return;
    }
    await inner.write(accountId, listingId, p);
    if (fault == _WriteFault.lostAcknowledgment) {
      throw StateError('Storage acknowledgment lost');
    }
  }
}

final class _RetainedDeleteStore implements PendingStore {
  _RetainedDeleteStore(this.inner, {this.replacement});
  final MemoryPendingStore inner;
  final PendingContribution? replacement;
  @override
  Future<PendingContribution?> read(String a, String l) => inner.read(a, l);
  @override
  Future<void> write(String a, String l, PendingContribution p) =>
      inner.write(a, l, p);
  @override
  Future<void> clear(String a, String l) async {
    if (replacement case final pending?) await inner.write(a, l, pending);
  }
}

void main() {
  for (final replace in [false, true]) {
    test('definitive rejection retains durable record after ineffective delete: $replace', () async {
      final fixture = InvestorFixture(reject: true);
      final api = InvestorApi(fixture.client());
      final store = _RetainedDeleteStore(fixture.store,
        replacement: replace ? const PendingContribution(
          amountCents: '6000', key: 'replacement-key') : null);
      final data = await InvestorReadRepository(api)
          .participation(fixtureListingId, store);
      final bloc = ParticipationBloc(api: api, store: store,
          listingId: fixtureListingId);
      addTearDown(bloc.close);
      final reviewed = bloc.stream.firstWhere((s) => s.reviewAmount == '5000');
      bloc.add(AmountReviewed('5000', data.detail.review));
      await reviewed;
      final accepted = bloc.stream.firstWhere((s) => s.accepted);
      bloc.add(const RiskAcknowledged(true));
      await accepted;
      final failed = bloc.stream.firstWhere((s) => s.error != null);
      bloc.add(ContributionConfirmed(data));
      final result = await failed;
      final saved = fixture.store.entries.values.single;
      expect(result.pending?.key, saved.key);
      expect(result.pending?.amountCents, saved.amountCents);
      expect(result.reviewAmount, saved.amountCents);
      expect(result.review, saved.review);
      expect(fixture.writes, 0);
      if (replace) {
        expect(saved.key, 'replacement-key');
      } else {
        expect(saved.key, fixture.postedKeys.single);
      }
    });
  }

  for (final fault in [
    _WriteFault.silentLoss,
    _WriteFault.lostAcknowledgment,
    _WriteFault.replacement,
  ]) {
    test('durable write fault ${fault.name} never dispatches an unverified intent', () async {
      final fixture = InvestorFixture();
      final api = InvestorApi(fixture.client());
      final store = _FaultyStore(fixture.store, fault);
      final data = await InvestorReadRepository(api)
          .participation(fixtureListingId, store);
      final bloc = ParticipationBloc(api: api, store: store,
          listingId: fixtureListingId);
      addTearDown(bloc.close);
      final reviewed = bloc.stream.firstWhere((s) => s.reviewAmount == '5000');
      bloc.add(AmountReviewed('5000', data.detail.review));
      await reviewed;
      final accepted = bloc.stream.firstWhere((s) => s.accepted);
      bloc.add(const RiskAcknowledged(true));
      await accepted;
      final failed = bloc.stream.firstWhere((s) =>
          s.error != null || s is ParticipationSucceeded);
      bloc.add(ContributionConfirmed(data));
      final result = await failed;
      expect(result, isA<ParticipationDraft>());
      expect(fixture.postedKeys, isEmpty);
      expect(fixture.writes, 0);

      if (fault == _WriteFault.silentLoss) {
        expect(result.pending, isNull);
        expect(fixture.store.entries, isEmpty);
        return;
      }
      final saved = fixture.store.entries.values.single;
      expect(result.pending!.key, saved.key);
      expect(result.pending!.amountCents, saved.amountCents);
      if (fault == _WriteFault.replacement) {
        expect(saved.key, 'replacement-key');
        expect(saved.key, isNot(store.attempted!.key));
        return;
      }
      expect(saved.key, store.attempted!.key);
      store.fault = _WriteFault.none;
      final reaccepted = bloc.stream.firstWhere((s) => s.accepted);
      bloc.add(const RiskAcknowledged(true));
      await reaccepted;
      final success = bloc.stream.firstWhere((s) => s is ParticipationSucceeded);
      bloc.add(ContributionConfirmed(data));
      await success;
      expect(fixture.postedKeys, [saved.key]);
      expect(fixture.postedAmounts, ['5000']);
      expect(fixture.writes, 1);
      expect(fixture.store.entries, isEmpty);
    });
  }
}
