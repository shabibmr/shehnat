import 'dart:async';
import 'participation_fixtures.dart' show holdingFixture;
import 'package:shehnat_investor/api/api_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_bloc.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_event.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_state.dart';
import 'package:shehnat_investor/participation/data.dart';

Map<String,dynamic> allocation(String id) => {
  'allocation_id': id, 'listing_id': 'l', 'contribution_id': 'c',
  'capital_cents': '9007199254740993', 'profit_loss_cents': '-100',
  'payout_cents': '9007199254740893', 'posted_at': '2026-12-01T00:00:00Z',
};

void main() {
  test('portfolio totals are account-wide and changed projection cannot append', () {
    final snapshot=List.filled(64,'a').join();
    final first=PortfolioData.fromJson({
      'items':[], 'hasMore':true,'snapshot':snapshot,
      'summary':{'contributedCents':'9007199254740993','refundedCents':'0','holdingCount':'2'},
    });
    expect(first.summary!.contributedCents,'9007199254740993');
    expect(first.summary!.holdingCount,'2');
    final changed=PortfolioData.fromJson({
      'items':[], 'hasMore':false,'snapshot':List.filled(64,'b').join(),
      'summary':{'contributedCents':'9007199254740993','refundedCents':'0','holdingCount':'2'},
    });
    expect(()=>first.append(changed),throwsA(isA<ApiException>()));
  });

  test('portfolio status counts balance exactly and old responses remain supported', () {
    const base = {
      'contributedCents': '0',
      'refundedCents': '0',
      'holdingCount': '9007199254740995',
    };
    expect(PortfolioSummary.fromJson(base).statusCounts, isNull);
    final summary = PortfolioSummary.fromJson({
      ...base,
      'statusCounts': {'live': '9007199254740993', 'completed': '1', 'other': '1'},
    });
    expect(summary.statusCounts?.live, '9007199254740993');
    for (final invalid in [
      {'live': '9007199254740993', 'completed': '1', 'other': '2'},
      {'live': '9007199254740993', 'completed': 1, 'other': '1'},
      {'live': '9007199254740995', 'completed': '1', 'other': '-1'},
      {'live': '9007199254740993', 'completed': '01', 'other': '1'},
      null,
    ]) {
      expect(
        () => PortfolioSummary.fromJson({...base, 'statusCounts': invalid}),
        throwsFormatException,
      );
    }
  });

  test('changes in portfolio status counts invalidate cached pages', () {
    PortfolioData page(String live, String completed, bool hasMore) => PortfolioData.fromJson({
      'items': [],
      'hasMore': hasMore,
      'snapshot': List.filled(64, 'a').join(),
      'summary': {
        'contributedCents': '100',
        'refundedCents': '0',
        'holdingCount': '1',
        'statusCounts': {'live': live, 'completed': completed, 'other': '0'},
      },
    });
    expect(
      () => page('1', '0', true).append(page('0', '1', false)),
      throwsA(isA<ApiException>().having(
        (error) => error.code, 'code', 'financial_snapshot_changed',
      )),
    );
  });

  test('posted snapshot is complete only after consistent nonoverlapping pages', () {
    final token=List.filled(64,'a').join();
    final first=PostedReturns.fromJson({'items':[allocation('a')],'hasMore':true,'snapshot':token});
    expect(first.isCompleteSnapshot,isFalse);
    expect(()=>first.append(PostedReturns.fromJson({'items':[allocation('a')],'hasMore':false,'snapshot':token})),throwsA(isA<ApiException>()));
    final last=first.append(PostedReturns.fromJson({'items':[allocation('b')],'hasMore':false,'snapshot':token}));
    expect(last.isCompleteSnapshot,isTrue);
    expect(last.loadedProfitLossCents,'-200');
    expect(PostedReturns.fromJson({'items':[],'hasMore':false}).isCompleteSnapshot,isFalse);
  });

  test('posted returns carry historical listing version and reject changed snapshots', () {
    final first=PostedReturns.fromJson({'items':[
      {...allocation('a'),'listing_version_id':'v1'}
    ],'hasMore':true,'snapshot':List.filled(64,'a').join()});
    expect(first.items.single.versionId,'v1');
    expect(()=>first.append(PostedReturns.fromJson({
      'items':[allocation('b')],'hasMore':false,'snapshot':List.filled(64,'b').join()
    })),throwsA(isA<ApiException>()));
  });

  test('version conflict clears loaded pages rather than retaining mismatched financial records', () async {
    final bloc = ReadBloc<int>(() async => 1, loadMore: (_) async {
      throw ApiException(409, 'portfolio_version_conflict');
    });
    addTearDown(bloc.close);
    final ready = bloc.stream.firstWhere((s) => s is ReadReady<int>);
    bloc.add(const ReadRequested());
    await ready;
    final failed = bloc.stream.firstWhere((s) => s is ReadFailed<int>);
    bloc.add(const ReadMoreRequested());
    expect((await failed as ReadFailed<int>).error, isA<ApiException>());
    expect(bloc.state, isA<ReadFailed<int>>());
  });
  test('authorization loss on another portfolio page clears earlier records', () async {
    final bloc = ReadBloc<int>(() async => 1, loadMore: (_) async {
      throw ApiException(403, 'forbidden');
    });
    addTearDown(bloc.close);
    final ready = bloc.stream.firstWhere((s) => s is ReadReady<int>);
    bloc.add(const ReadRequested());
    await ready;
    final denied = bloc.stream.firstWhere((s) => s is ReadFailed<int>);
    bloc.add(const ReadMoreRequested());
    expect((await denied as ReadFailed<int>).error, isA<ApiException>());
    expect(bloc.state, isA<ReadFailed<int>>());
  });
  test('posted allocations preserve signed exact cents and deduplicate by allocation id', () {
    final first = PostedReturns.fromJson({'items': [allocation('a')], 'hasMore': true});
    final next = PostedReturns.fromJson({'items': [allocation('a'), allocation('b')], 'hasMore': false});
    final combined = first.append(next);
    expect(combined.items.map((r) => r.id), ['a', 'b']);
    expect(combined.nextOffset, 3);
    expect(combined.items.first.profitLossCents, '-100');
    expect(combined.items.first.capitalCents, '9007199254740993');
    expect(combined.hasMore, isFalse);
    expect(combined.loadedCapitalCents, '18014398509481986');
    expect(combined.loadedProfitLossCents, '-200');
    expect(combined.loadedPayoutCents, '18014398509481786');
  });

  test('legacy overlapping allocation cannot replace immutable posted amounts', () {
    final first=PostedReturns.fromJson({'items':[allocation('a')],'hasMore':true});
    final conflict=PostedReturns.fromJson({'items':[
      {...allocation('a'),'profit_loss_cents':'-101','payout_cents':'9007199254740892'}
    ],'hasMore':false});
    expect(()=>first.append(conflict),throwsA(isA<ApiException>().having(
      (error)=>error.code,'code','financial_snapshot_changed')));
    expect(first.loadedProfitLossCents,'-100');
    expect(()=>PostedReturns.fromJson({'items':[allocation('a'),allocation('a')],
      'hasMore':false}),throwsFormatException);
  });

  test('holding continuation rejects changed projection with identical snapshot', () {
    final snapshot=List.filled(64,'a').join();
    final first=HoldingData.fromJson({...holdingFixture(),'snapshot':snapshot,'hasMore':true});
    final next=HoldingData.fromJson({...holdingFixture(),'snapshot':snapshot,
      'status':'completed','hasMore':false,'contributions':[
        {'id':'contribution-2','amount_cents':'100','created_at':'2026-12-09T00:00:00Z',
         'ledger_transaction_id':'journal-2'}
      ]});
    expect(()=>first.append(next),throwsA(isA<ApiException>().having(
      (error)=>error.code,'code','financial_snapshot_changed')));
    expect(first.holding.status,'live');
  });

  test('posted return model rejects inconsistent exact-cent allocations', () {
    expect(() => PostedReturn.fromJson({...allocation('a'), 'payout_cents': '9007199254740894'}), throwsFormatException);
    expect(() => PostedReturn.fromJson({...allocation('a'), 'capital_cents': '0', 'profit_loss_cents': '0', 'payout_cents': '0'}), throwsFormatException);
    expect(() => PostedReturn.fromJson({...allocation('a'), 'capital_cents': '100', 'profit_loss_cents': '-101', 'payout_cents': '-1'}), throwsFormatException);
  });

  test('posted return model rejects numeric money', () {
    expect(() => PostedReturn.fromJson({...allocation('a'), 'payout_cents': 10}), throwsFormatException);
  });

  test('pagination failure retains existing records and refresh wins over late page', () async {
    var calls = 0;
    final late = Completer<int>();
    final bloc = ReadBloc<int>(() async => 1, loadMore: (value) async {
      if (++calls == 1) throw TimeoutException('offline');
      return late.future;
    });
    addTearDown(bloc.close);
    final loaded = bloc.stream.firstWhere((s) => s is ReadReady<int>);
    bloc.add(const ReadRequested());
    await loaded;
    final failed = bloc.stream.firstWhere((s) => s is ReadReady<int> && s.pageError != null);
    bloc.add(const ReadMoreRequested());
    expect((await failed as ReadReady<int>).value, 1);
    final loading = bloc.stream.firstWhere((s) => s is ReadReady<int> && s.loadingMore);
    bloc.add(const ReadMoreRequested());
    await loading;
    final refreshed = bloc.stream.firstWhere((s) => s is ReadReady<int> && !s.loadingMore);
    bloc.add(const ReadRequested());
    await refreshed;
    late.complete(2);
    await Future<void>.delayed(Duration.zero);
    expect((bloc.state as ReadReady<int>).value, 1);
  });
}
