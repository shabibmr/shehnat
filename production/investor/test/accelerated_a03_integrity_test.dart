import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_bloc.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_event.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_state.dart';
import 'package:shehnat_investor/features/participation/presentation/bloc/participation_bloc.dart';
import 'package:shehnat_investor/features/participation/presentation/bloc/participation_event.dart';
import 'package:shehnat_investor/features/participation/presentation/bloc/participation_state.dart';
import 'package:shehnat_investor/participation/data.dart';

import 'participation_fixtures.dart';

class _FundingFixture extends InvestorFixture {
  @override
  Map<String, dynamic> disclosedListing() => {
    ...super.disclosedListing(),
    'remaining_cents': '80001',
  };
}

PortfolioData _page(List<Map<String, dynamic>> rows, bool more,
    {String gross = '10000', String refunds = '0', String count = '2'}) =>
    PortfolioData.fromJson({
      'items': rows,
      'hasMore': more,
      'snapshot': List.filled(64, 'a').join(),
      'summary': {
        'contributedCents': gross,
        'refundedCents': refunds,
        'holdingCount': count,
      },
    });

void main() {
  test('verified portfolio prefix rejects contradictory summary or rows', () {
    final row = holdingFixture();
    _page([row], true).validatePage(offset: 0);
    final invalid = anyOf(
      throwsFormatException,
      throwsA(isA<ApiException>().having(
        (error) => error.code, 'code', 'financial_snapshot_changed')),
    );
    // Construct inside the callback: canonical holding/duplicate checks
    // can reject malformed input before page validation.
    for (final build in <PortfolioData Function()>[
      () => _page([], true),
      () => _page([row], true, gross: '4999'),
      () => _page([row], true, count: '1'),
      () => _page([row, row], false),
      () => _page([{...row, 'refunded_cents': '5001'}], true),
      () => _page([row], false),
    ]) {
      expect(() => build().validatePage(offset: 0), invalid);
    }
  });

  test('terminal snapshot must reconcile exact accumulated totals', () {
    final first = _page([holdingFixture()], true);
    final second = {...holdingFixture(), 'id': 'other-listing'};
    final complete = first.append(_page([second], false));
    expect(complete.items.length, 2);
    expect(complete.summary!.contributedCents, '10000');
    expect(() => first.append(_page([
      {...second, 'contributed_cents': '4999'},
    ], false)), throwsA(isA<ApiException>().having(
      (error) => error.code, 'code', 'financial_snapshot_changed')));
  });

  test('malformed financial continuation clears previously loaded records',
      () async {
    final bloc = ReadBloc<int>(() async => 1, loadMore: (_) async {
      throw const FormatException('contradictory portfolio snapshot');
    });
    addTearDown(bloc.close);
    final ready = bloc.stream.firstWhere((s) => s is ReadReady<int>);
    bloc.add(const ReadRequested());
    await ready;
    final failed = bloc.stream.firstWhere(
      (s) => s is ReadFailed<int> ||
          (s is ReadReady<int> && s.pageError != null),
    );
    bloc.add(const ReadMoreRequested());
    expect(await failed, isA<ReadFailed<int>>());
  });

  test('listing and participation reject contradictory funding capacity', () async {
    final fixture = _FundingFixture();
    final repo = InvestorReadRepository(InvestorApi(fixture.client()));
    await expectLater(repo.listing(fixtureListingId), throwsFormatException);
    await expectLater(repo.participation(fixtureListingId, fixture.store),
        throwsFormatException);
    expect(fixture.postedKeys, isEmpty);
  });

  test('malformed receipt preserves exact intent for authoritative retry', () async {
    final fixture = InvestorFixture()
      ..contributionReceiptOverride = {'journalId': ' journal-1 '};
    final api = InvestorApi(fixture.client());
    final data = await InvestorReadRepository(api)
        .participation(fixtureListingId, fixture.store);
    final bloc = ParticipationBloc(api: api, store: fixture.store,
        listingId: fixtureListingId);
    addTearDown(bloc.close);
    final accepted = bloc.stream.firstWhere((s) => s.accepted);
    bloc.add(AmountReviewed('5000', data.detail.review));
    bloc.add(const RiskAcknowledged(true));
    await accepted;
    final failed = bloc.stream.firstWhere(
      (s) => s.error != null || s is ParticipationSucceeded,
    );
    bloc.add(ContributionConfirmed(data));
    final result = await failed;
    expect(result, isA<ParticipationDraft>());
    final saved = fixture.store.entries.values.single;
    expect(result.pending!.key, saved.key);
    fixture.contributionReceiptOverride = null;
    final acknowledged = bloc.stream.firstWhere((s) => s.accepted);
    bloc.add(const RiskAcknowledged(true));
    await acknowledged;
    final success = bloc.stream.firstWhere((s) => s is ParticipationSucceeded);
    bloc.add(ContributionConfirmed(data));
    await success;
    expect(fixture.postedKeys, [saved.key, saved.key]);
    expect(fixture.writes, 1);
    expect(fixture.store.entries, isEmpty);
  });

  test('valid receipt arriving after session retirement keeps recovery key', () async {
    final fixture = InvestorFixture()..contributionResponse = Completer<void>();
    final api = InvestorApi(fixture.client());
    final repo = InvestorReadRepository(api);
    final data = await repo.participation(fixtureListingId, fixture.store);
    var current = true;
    final bloc = ParticipationBloc(api: api, store: fixture.store,
        listingId: fixtureListingId, sessionIsCurrent: () => current);
    final accepted = bloc.stream.firstWhere((s) => s.accepted);
    bloc.add(AmountReviewed('5000', data.detail.review));
    bloc.add(const RiskAcknowledged(true));
    await accepted;
    bloc.add(ContributionConfirmed(data));
    await fixture.contributionCommitted.future;
    final key = fixture.postedKeys.single;
    current = false;
    fixture.contributionResponse!.complete();
    await bloc.close();
    expect(fixture.store.entries.values.single.key, key);
    fixture.contributionResponse = null;

    final recovered = await repo.participation(fixtureListingId, fixture.store);
    final next = ParticipationBloc(api: api, store: fixture.store,
        listingId: fixtureListingId);
    addTearDown(next.close);
    final risk = next.stream.firstWhere((s) => s.accepted);
    next.add(const RiskAcknowledged(true));
    await risk;
    final done = next.stream.firstWhere((s) => s is ParticipationSucceeded);
    next.add(ContributionConfirmed(recovered));
    await done;
    expect(fixture.postedKeys, [key, key]);
    expect(fixture.writes, 1);
    expect(fixture.store.entries, isEmpty);
  });
}
