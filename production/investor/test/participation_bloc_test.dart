import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/participation/presentation/bloc/participation_bloc.dart';
import 'package:shehnat_investor/features/participation/presentation/bloc/participation_event.dart';
import 'package:shehnat_investor/features/participation/presentation/bloc/participation_state.dart';
import 'package:shehnat_investor/participation/data.dart';

import 'package:shehnat_investor/participation/submission.dart';

import 'participation_fixtures.dart';

void main() {
  test('two route scopes cannot create concurrent durable intents for the same account and listing',() async {
    final f=InvestorFixture()..contributionResponse=Completer<void>();
    final api=InvestorApi(f.client());
    final data=await InvestorReadRepository(api).participation(fixtureListingId,f.store);
    final first=ParticipationBloc(api:api,store:f.store,listingId:fixtureListingId);
    final second=ParticipationBloc(api:api,store:f.store,listingId:fixtureListingId);
    addTearDown(first.close);addTearDown(second.close);
    for(final bloc in [first,second]){
      final accepted=bloc.stream.firstWhere((s)=>s.accepted);
      bloc.add(AmountReviewed('5000',data.detail.review));bloc.add(const RiskAcknowledged(true));await accepted;
    }
    first.add(ContributionConfirmed(data));await f.contributionCommitted.future;
    final saved=f.store.entries.values.single;
    final rejected=second.stream.firstWhere((s)=>s.error!=null);
    second.add(ContributionConfirmed(data));await rejected;
    expect(f.postedKeys,[saved.key]);expect(f.store.entries.values.single.key,saved.key);
    final success=first.stream.firstWhere((s)=>s is ParticipationSucceeded);
    f.contributionResponse!.complete();await success;
    expect(f.store.entries,isEmpty);expect(f.writes,1);
  });
  test('late cleanup cannot delete a replacement stored intent',() async {
    final f=InvestorFixture()..contributionResponse=Completer<void>();
    final api=InvestorApi(f.client());
    final data=await InvestorReadRepository(api).participation(fixtureListingId,f.store);
    final bloc=ParticipationBloc(api:api,store:f.store,listingId:fixtureListingId);
    addTearDown(bloc.close);
    final accepted=bloc.stream.firstWhere((s)=>s.accepted);
    bloc.add(AmountReviewed('5000',data.detail.review));bloc.add(const RiskAcknowledged(true));await accepted;
    bloc.add(ContributionConfirmed(data));await f.contributionCommitted.future;
    const replacement=PendingContribution(amountCents:'6000',key:'replacement');
    await f.store.write(data.account.id,fixtureListingId,replacement);
    final success=bloc.stream.firstWhere((s)=>s is ParticipationSucceeded);
    f.contributionResponse!.complete();await success;
    expect(f.store.entries.values.single.key,'replacement');
    expect(f.writes,1);
  });
  test('canonical cent amount limits reject malformed or excessive representations',(){
    for(final value in ['0','-1','01','1e3','1.0','10000000000']){
      expect(validateContribution(value,'99999999999','99999999999','1'),isNotNull);
    }
    expect(validateContribution('9999999999','9999999999','9999999999','1000'),isNull);
    expect(validateContribution('1','1','1','1000'),isNull);
  });
  test('changed approved revision cannot silently replace reviewed terms',() async {
    final f=InvestorFixture();
    final api=InvestorApi(f.client());
    final repo=InvestorReadRepository(api);
    final data=await repo.participation(fixtureListingId,f.store);
    final bloc=ParticipationBloc(api:api,store:f.store,listingId:fixtureListingId);
    addTearDown(bloc.close);
    final accepted=bloc.stream.firstWhere((s)=>s.accepted);
    bloc.add(AmountReviewed('5000',data.detail.review));bloc.add(const RiskAcknowledged(true));await accepted;
    f.approvedVersion='version-2';
    final changed=await repo.participation(fixtureListingId,f.store);
    final failed=bloc.stream.firstWhere((s)=>s.error!=null);
    bloc.add(ContributionConfirmed(changed));await failed;
    expect(f.postedKeys,isEmpty);expect(f.store.entries,isEmpty);expect(bloc.state.accepted,isFalse);
  });
  test('saved review round-trips and legacy intent stays unbound',(){
    final pending=PendingContribution(amountCents:'5000',key:'original',review:const InvestmentReview('version-1','listing_settlement',1));
    final recovered=PendingContribution.decode(pending.encode());
    expect(recovered.review,pending.review);expect(recovered.key,pending.key);
    final legacy=PendingContribution.decode('{"amountCents":"5000","key":"legacy"}');
    expect(legacy.review,isNull);expect(legacy.key,'legacy');
    expect(()=>PendingContribution.decode('{"amountCents":"0","key":"invalid"}'),throwsFormatException);
  });
  test('retired response after commit preserves durable intent for same-key recovery', () async {
    final f=InvestorFixture()..contributionResponse=Completer<void>();
    final client=f.client(),api=InvestorApi(client);
    final data=await InvestorReadRepository(api).participation(fixtureListingId,f.store);
    final bloc=ParticipationBloc(api:api,store:f.store,listingId:fixtureListingId);
    final accepted=bloc.stream.firstWhere((s)=>s.accepted);
    bloc.add(AmountReviewed('5000',data.detail.review));bloc.add(const RiskAcknowledged(true));await accepted;
    final failed=bloc.stream.firstWhere((s)=>s.error!=null);
    bloc.add(ContributionConfirmed(data));await f.contributionCommitted.future;
    final key=f.postedKeys.single;
    client.close();f.contributionResponse!.complete();
    expect((await failed).pending!.key,key);await bloc.close();
    expect(f.store.entries.values.single.key,key);
    f.contributionResponse=null;
    final nextApi=InvestorApi(f.client());
    final recovered=await InvestorReadRepository(nextApi).participation(fixtureListingId,f.store);
    final next=ParticipationBloc(api:nextApi,store:f.store,listingId:fixtureListingId);
    final risk=next.stream.firstWhere((s)=>s.accepted);
    next.add(const RiskAcknowledged(true));await risk;
    final done=next.stream.firstWhere((s)=>s is ParticipationSucceeded);
    next.add(ContributionConfirmed(recovered));await done;await next.close();
    expect(f.postedKeys,[key,key]);expect(f.writes,1);expect(f.store.entries,isEmpty);
  });
  test('review does not post; confirmation persists and returns receipt', () async {
    final fixture = InvestorFixture();
    final api = InvestorApi(fixture.client());
    final data = await InvestorReadRepository(api)
        .participation(fixtureListingId, fixture.store);
    final bloc = ParticipationBloc(api: api, store: fixture.store,
        listingId: fixtureListingId);
    addTearDown(bloc.close);
    final reviewed = bloc.stream.firstWhere((s) => s.reviewAmount == '5000');
    bloc.add(AmountReviewed('5000',data.detail.review));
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
    bloc.add(AmountReviewed('5000',data.detail.review));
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

  test('session invalidation during persistence prevents dispatch', () async {
    final fixture = InvestorFixture();
    final api = InvestorApi(fixture.client());
    final store = PausingPendingStore();
    final data = await InvestorReadRepository(api)
        .participation(fixtureListingId, store);
    var active = true;
    final bloc = ParticipationBloc(
      api: api, store: store, listingId: fixtureListingId,
      sessionIsCurrent: () => active,
    );
    final accepted = bloc.stream.firstWhere((s) => s.accepted);
    bloc.add(AmountReviewed('5000',data.detail.review));
    bloc.add(const RiskAcknowledged(true));
    await accepted;
    bloc.add(ContributionConfirmed(data));
    await store.started.future;
    active = false;
    store.resume.complete();
    await bloc.close();
    expect(fixture.postedKeys, isEmpty);
    expect(store.entries.values.single.amountCents, '5000');
  });

  test('permission revoked after intent persistence blocks dispatch and retains key', () async {
    final fixture=InvestorFixture();
    final api=InvestorApi(fixture.client());
    final store=PausingPendingStore();
    final data=await InvestorReadRepository(api).participation(fixtureListingId,store);
    var allowed=true;
    final bloc=ParticipationBloc(api:api,store:store,listingId:fixtureListingId,canDispatch:()=>allowed);
    addTearDown(bloc.close);
    final accepted=bloc.stream.firstWhere((s)=>s.accepted);
    bloc.add(AmountReviewed('5000',data.detail.review));
    bloc.add(const RiskAcknowledged(true));
    await accepted;
    final denied=bloc.stream.firstWhere((s)=>s.error!=null);
    bloc.add(ContributionConfirmed(data));
    await store.started.future;
    allowed=false;
    store.resume.complete();
    final result=await denied;
    expect(fixture.postedKeys,isEmpty);
    expect(fixture.writes,0);
    expect(result.pending!.key,store.entries.values.single.key);
    expect(result.pending!.amountCents,'5000');
    expect(result.busy,isFalse);
  });

  test('closed execution gate never dispatches', () async {
    final fixture = InvestorFixture(enabled: false);
    final api = InvestorApi(fixture.client());
    final data = await InvestorReadRepository(api)
        .participation(fixtureListingId, fixture.store);
    final bloc = ParticipationBloc(
      api: api, store: fixture.store, listingId: fixtureListingId,
    );
    final accepted = bloc.stream.firstWhere((s) => s.accepted);
    bloc.add(AmountReviewed('5000',data.detail.review));
    bloc.add(const RiskAcknowledged(true));
    await accepted;
    bloc.add(ContributionConfirmed(data));
    await bloc.close();
    expect(fixture.postedKeys, isEmpty);
    expect(fixture.store.entries, isEmpty);
  });
}

class PausingPendingStore extends MemoryPendingStore {
  final started = Completer<void>();
  final resume = Completer<void>();

  @override
  Future<void> write(String accountId, String listingId,
      PendingContribution pending) async {
    started.complete();
    await resume.future;
    await super.write(accountId, listingId, pending);
  }
}
