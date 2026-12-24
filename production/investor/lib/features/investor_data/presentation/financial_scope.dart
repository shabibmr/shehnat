import 'package:shehnat_investor/features/activity/domain/account_event.dart';

import 'dart:async';

import 'package:shehnat_investor/models/records.dart';
import 'package:shehnat_investor/features/discovery/data/discovery_repository.dart';
import 'package:shehnat_investor/features/discovery/presentation/bloc/discovery_bloc.dart';
import 'package:shehnat_investor/features/discovery/presentation/bloc/discovery_event.dart';
import 'package:shehnat_investor/participation/data.dart';
import 'package:shehnat_investor/participation/submission.dart';

import 'package:shehnat_investor/features/wallet_statement/presentation/bloc/wallet_statement_bloc.dart';
import 'package:shehnat_investor/features/wallet_statement/presentation/bloc/wallet_statement_event.dart';

import 'bloc/read_bloc.dart';
import 'bloc/read_event.dart';

/// Owns financial read BLoCs for exactly one authenticated session.
/// Unvisited screens do not trigger network requests.
final class FinancialScope {
  FinancialScope(this._repository, this._store);

  final InvestorReadRepository _repository;
  final PendingStore _store;
  bool _closed = false;
  bool get isClosed => _closed;

  DiscoveryBloc? _discovery;
  DiscoveryBloc discovery(DiscoveryBloc Function() create) {
    _ensureOpen();
    return _discovery ??= create();
  }

  ReadBloc<List<ListingSummary>>? _listings;
  ReadBloc<DiscoveryOptions>? _listingOptions;
  ReadBloc<DiscoveryOptions> get listingOptions {
    _ensureOpen();
    return _listingOptions ??= _start(_repository.listingOptions);
  }

  ReadBloc<List<AccountEvent>>? _activity;
  ReadBloc<List<AccountEvent>> get activity {
    _ensureOpen();
    return _activity ??= _start(_repository.activity);
  }

  ReadBloc<String>? _unread;
  ReadBloc<String> get unreadNotifications {
    _ensureOpen();
    return _unread ??= _start(_repository.unreadNotifications);
  }

  ReadBloc<WalletSnapshot>? _wallet;
  WalletStatementBloc? _recentWalletActivity;
  WalletStatementBloc? _statement;
  ReadBloc<PortfolioData>? _portfolio;
  ReadBloc<PostedReturns>? _returns;
  ReadBloc<PostedReturnsSummary>? _returnsSummary;
  final _progress = <(String, String?), ReadBloc<ListingProgress>>{};
  final _quantities = <(String, String?), ReadBloc<ListingQuantities>>{};
  final _summaries =
      <String, ReadBloc<Map<QuantityPair, QuantitySummary>>>{};
  final _details = <String, ReadBloc<ListingDetail>>{};
  final _funding = <String, ReadBloc<CurrentFundingAllocation>>{};
  final _holdings = <(String, String?), ReadBloc<HoldingData>>{};
  final _listingLeases = <String, int>{};
  final _participations = <String, ReadBloc<ParticipationContext>>{};

  void _ensureOpen() {
    if (_closed) throw StateError('Financial session is closed');
  }

  ReadBloc<T> _start<T>(
    Future<T> Function() load, {
    Future<T> Function(T)? loadMore,
  }) => ReadBloc<T>(load, loadMore: loadMore)..add(const ReadRequested());

  ReadBloc<List<ListingSummary>> get listings {
    _ensureOpen();
    return _listings ??= _start(_repository.listings);
  }

  ReadBloc<WalletSnapshot> get wallet {
    _ensureOpen();
    return _wallet ??= _start(_repository.wallet);
  }

  WalletStatementBloc get recentWalletActivity {
    _ensureOpen();
    return _recentWalletActivity ??= WalletStatementBloc(
      _repository.transactions,
      limit: WalletStatementBloc.recentActivitySize,
    )..add(const WalletStatementRefreshRequested());
  }

  WalletStatementBloc get walletStatement {
    _ensureOpen();
    return _statement ??= WalletStatementBloc(_repository.transactions)
      ..add(const WalletStatementRefreshRequested());
  }

  ReadBloc<PortfolioData> get portfolio {
    _ensureOpen();
    return _portfolio ??= _start(
      _repository.portfolio,
      loadMore: (page) async => page.hasMore
          ? page.append(
              await _repository.portfolio(
                offset: page.nextOffset,
                snapshot: page.snapshot,
              ),
            )
          : page,
    );
  }

  ReadBloc<PostedReturns> get postedReturns {
    _ensureOpen();
    return _returns ??= _start(
      _repository.postedReturns,
      loadMore: (page) async => page.hasMore
          ? page.append(
              await _repository.postedReturns(
                offset: page.nextOffset,
                snapshot: page.snapshot,
              ),
            )
          : page,
    );
  }

  ReadBloc<PostedReturnsSummary> get postedReturnsSummary {
    _ensureOpen();
    return _returnsSummary ??= _start(_repository.postedReturnsSummary);
  }

  ReadBloc<ListingProgress> progress(String id, {String? versionId}) {
    _ensureOpen();
    return _progress.putIfAbsent((
      id,
      versionId,
    ), () => _start(() => _repository.progress(id, versionId: versionId)));
  }

  ReadBloc<ListingQuantities> quantities(String id, {String? versionId}) {
    _ensureOpen();
    return _quantities.putIfAbsent((
      id,
      versionId,
    ), () => _start(() => _repository.quantities(id, versionId: versionId)));
  }

  /// One read for a page of up to 100 cards.
  ReadBloc<Map<QuantityPair, QuantitySummary>> quantitySummaries(
    List<QuantityPair> page,
  ) {
    _ensureOpen();
    return _summaries.putIfAbsent(
      page.join(),
      () => _start(() => _repository.quantitySummaries(page)),
    );
  }

  void _refreshSummaries() {
    for (final bloc in _summaries.values) {
      bloc.add(const ReadRequested(silent: true));
    }
  }

  ReadBloc<ListingDetail> listing(String id) {
    _ensureOpen();
    return _details.putIfAbsent(
      id,
      () => _start(() => _repository.listing(id)),
    );
  }

  ReadBloc<CurrentFundingAllocation> fundingAllocation(String id) {
    _ensureOpen();
    return _funding.putIfAbsent(
      id,
      () => _start(() => _repository.fundingAllocation(id)),
    );
  }

  ReadBloc<HoldingData> holding(String id, {String? versionId}) {
    _ensureOpen();
    return _holdings.putIfAbsent(
      (id, versionId),
      () => _start(
        () => _repository.holding(id, versionId: versionId),
        loadMore: (page) async => page.hasMore
            ? page.append(
                await _repository.holding(
                  id,
                  offset: page.nextOffset,
                  versionId: versionId ?? page.holding.versionId,
                  snapshot: page.snapshot,
                ),
              )
            : page,
      ),
    );
  }

  /// Detail loaders are shared by live routes for the same listing only.
  void retainListing(String id) {
    _ensureOpen();
    _listingLeases.update(id, (count) => count + 1, ifAbsent: () => 1);
  }

  void releaseListing(String id) {
    if (_closed) return;
    final count = _listingLeases[id];
    if (count == null) return;
    if (count > 1) {
      _listingLeases[id] = count - 1;
      return;
    }
    _listingLeases.remove(id);
    final detail = _details.remove(id);
    final funding = _funding.remove(id);
    if (funding != null) unawaited(funding.close());
    final participation = _participations.remove(id);
    if (detail != null) unawaited(detail.close());
    if (participation != null) unawaited(participation.close());
    for (final key in _progress.keys.where((key) => key.$1 == id).toList()) {
      unawaited(_progress.remove(key)!.close());
    }
    for (final key in _quantities.keys.where((key) => key.$1 == id).toList()) {
      unawaited(_quantities.remove(key)!.close());
    }
    for (final key in _holdings.keys.where((key) => key.$1 == id).toList()) {
      unawaited(_holdings.remove(key)!.close());
    }
  }

  void refreshDashboardReads() {
    _ensureOpen();
    _discovery?.add(const DiscoveryRefreshRequested());
    _refreshSummaries();
    _recentWalletActivity?.add(const WalletStatementRefreshRequested());
    _unread?.add(const ReadRequested(silent: true));
    _activity?.add(const ReadRequested());
    _wallet?.add(const ReadRequested());
    _listings?.add(const ReadRequested());
    _listingOptions?.add(const ReadRequested());
    _portfolio?.add(const ReadRequested());
    _returns?.add(const ReadRequested());
    _returnsSummary?.add(const ReadRequested());
  }

  void refreshPortfolioReads() {
    _ensureOpen();
    _refreshSummaries();
    _portfolio?.add(const ReadRequested());
    _returns?.add(const ReadRequested());
    _returnsSummary?.add(const ReadRequested());
  }

  ReadBloc<ParticipationContext> participation(String id) {
    _ensureOpen();
    return _participations.putIfAbsent(
      id,
      () => _start(() => _repository.participation(id, _store)),
    );
  }

  void refreshWalletReads() {
    _ensureOpen();
    _activity?.add(const ReadRequested());
    _wallet?.add(const ReadRequested());
    _recentWalletActivity?.add(const WalletStatementRefreshRequested());
    _statement?.add(const WalletStatementRefreshRequested());
    // Participation uses its own wallet snapshot; refresh already-open contexts.
    for (final bloc in _participations.values) {
      bloc.add(const ReadRequested());
    }
  }

  /// Reload open views in place, without loading states.
  void refreshLive({required bool account}) {
    if (_closed) return;
    const read = ReadRequested(silent: true);
    _discovery?.add(const DiscoveryRefreshRequested(silent: true));
    for (final bloc in <ReadBloc<Object?>?>[
      _listings, _listingOptions, _portfolio, _returns, _returnsSummary,
      ..._details.values, ..._funding.values, ..._progress.values,
      ..._holdings.values, ..._participations.values, ..._quantities.values,
      ..._summaries.values,
      if (account) ...[_wallet, _activity, _unread],
    ]) {
      bloc?.add(read);
    }
    if (account) {
      const statement = WalletStatementRefreshRequested(silent: true);
      _recentWalletActivity?.add(statement);
      _statement?.add(statement);
    }
  }

  /// Reload only instantiated views after an authenticated server receipt.
  void refreshAfterContribution(String listingId) {
    _ensureOpen();
    _listings?.add(const ReadRequested());
    _discovery?.add(const DiscoveryRefreshRequested());
    refreshWalletReads();
    refreshPortfolioReads();
    _details[listingId]?.add(const ReadRequested());
    _funding[listingId]?.add(const ReadRequested());
    for (final entry in _progress.entries.where(
      (entry) => entry.key.$1 == listingId,
    )) {
      entry.value.add(const ReadRequested());
    }
    for (final entry in _holdings.entries.where(
      (entry) => entry.key.$1 == listingId,
    )) {
      entry.value.add(const ReadRequested());
    }
  }

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    await Future.wait<void>([
      if (_discovery != null) _discovery!.close(),
      if (_listings != null) _listings!.close(),
      if (_listingOptions != null) _listingOptions!.close(),
      if (_activity != null) _activity!.close(),
      if (_unread != null) _unread!.close(),
      if (_wallet != null) _wallet!.close(),
      if (_recentWalletActivity != null) _recentWalletActivity!.close(),
      if (_statement != null) _statement!.close(),
      if (_portfolio != null) _portfolio!.close(),
      if (_returns != null) _returns!.close(),
      if (_returnsSummary != null) _returnsSummary!.close(),
      for (final bloc in _progress.values) bloc.close(),
      for (final bloc in _quantities.values) bloc.close(),
      for (final bloc in _summaries.values) bloc.close(),
      for (final bloc in _details.values) bloc.close(),
      for (final bloc in _funding.values) bloc.close(),
      for (final bloc in _holdings.values) bloc.close(),
      for (final bloc in _participations.values) bloc.close(),
    ]);
    _listingLeases.clear();
    _details.clear();
    _funding.clear();
    _holdings.clear();
    _participations.clear();
    _discovery = null;
    _listings = null;
    _listingOptions = null;
    _activity = null;
    _unread = null;
    _wallet = null;
    _recentWalletActivity = null;
    _statement = null;
    _portfolio = null;
    _returns = null;
    _returnsSummary = null;
    _progress.clear();
    _quantities.clear();
    _summaries.clear();
  }
}
