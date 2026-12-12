import 'dart:async';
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

Map<String, dynamic> progressJson() => {
  'listingId': 'l', 'listingVersionId': 'v', 'stage': 1,
  'expectedCostCents': '100', 'expectedSaleCents': '120',
  'paidExpenseCents': '0', 'receivedSaleCents': '0', 'shipments': [],
};
Map<String, dynamic> scheduleJson() => {
  'originalCycleDays': 45, 'effectiveCycleDays': 60,
  'fundedAt': '2026-09-01T00:00:00Z',
  'revisedExpectedAt': '2026-10-31T00:00:00Z', 'late': true,
};

void main() {
  test('shipment schedule retains original and effective cycles and authoritative delay', () {
    final value = ListingProgress.fromJson({
      ...progressJson(), 'originalCycleDays': 45, 'effectiveCycleDays': 60,
      'schedule': scheduleJson(),
    });
    expect(value.versionId, 'v');
    expect(value.originalCycleDays, 45);
    expect(value.effectiveCycleDays, 60);
    expect(value.schedule!.fundedAt, DateTime.utc(2026, 9, 1));
    expect(value.schedule!.revisedExpectedAt, DateTime.utc(2026, 10, 31));
    expect(value.schedule!.late, isTrue);
  });

  test('legacy, historical and unfunded progress retain unavailable dates', () {
    expect(ListingProgress.fromJson(progressJson()).schedule, isNull);
    final history = ListingProgress.fromJson({
      ...progressJson(), 'originalCycleDays': 45, 'effectiveCycleDays': 60, 'schedule': null,
    });
    expect(history.effectiveCycleDays, 60);
    expect(history.schedule, isNull);
    final unfunded = ListingProgress.fromJson({
      ...progressJson(), 'schedule': {
        ...scheduleJson(), 'fundedAt': null, 'revisedExpectedAt': null, 'late': false,
      },
    });
    expect(unfunded.schedule!.fundedAt, isNull);
    expect(unfunded.schedule!.revisedExpectedAt, isNull);
    expect(unfunded.schedule!.late, isFalse);
  });

  test('shipment schedule rejects malformed and contradictory server fields', () {
    for (final bad in <Map<String, dynamic>>[
      {'originalCycleDays': -1}, {'effectiveCycleDays': '60'}, {'late': 'true'},
      {'fundedAt': 'invalid'}, {'fundedAt': '2026-09-01T00:00:00'},
      {'fundedAt': null}, {'revisedExpectedAt': '2026-08-01T00:00:00Z'},
      {'fundedAt': null, 'revisedExpectedAt': null},
    ]) {
      expect(() => ListingProgress.fromJson({
        ...progressJson(), 'schedule': {...scheduleJson(), ...bad},
      }), throwsFormatException);
    }
    expect(() => ListingProgress.fromJson({
      ...progressJson(), 'effectiveCycleDays': 61, 'schedule': scheduleJson(),
    }), throwsFormatException);
  });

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
      if (++calls == 1) throw StateError('offline');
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
