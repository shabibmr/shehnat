import 'package:shehnat_investor/models/records.dart';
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
    return _discovery??=create();
  }
  ReadBloc<List<ListingSummary>>? _listings;
  ReadBloc<WalletSnapshot>? _wallet;
  ReadBloc<WalletTransactions>? _transactions;
  WalletStatementBloc? _statement;
  ReadBloc<PortfolioData>? _portfolio;
  ReadBloc<PostedReturns>? _returns;
  final _progress = <String, ReadBloc<ListingProgress>>{};
  final _details = <String, ReadBloc<ListingDetail>>{};
  final _holdings = <String, ReadBloc<HoldingData>>{};
  final _participations = <String, ReadBloc<ParticipationContext>>{};

  void _ensureOpen() {
    if (_closed) throw StateError('Financial session is closed');
  }

  ReadBloc<T> _start<T>(Future<T> Function() load, {Future<T> Function(T)? loadMore}) =>
      ReadBloc<T>(load, loadMore: loadMore)..add(const ReadRequested());

  ReadBloc<List<ListingSummary>> get listings {
    _ensureOpen();
    return _listings ??= _start(_repository.listings);
  }

  ReadBloc<WalletSnapshot> get wallet {
    _ensureOpen();
    return _wallet ??= _start(_repository.wallet);
  }

  ReadBloc<WalletTransactions> get transactions {
    _ensureOpen();
    return _transactions ??= _start(_repository.transactions);
  }

  WalletStatementBloc get walletStatement {
    _ensureOpen();
    return _statement ??= WalletStatementBloc(_repository.transactions)
      ..add(const WalletStatementRefreshRequested());
  }

  ReadBloc<PortfolioData> get portfolio {
    _ensureOpen();
    return _portfolio ??= _start(_repository.portfolio, loadMore: (page) async =>
      page.hasMore ? page.append(await _repository.portfolio(offset: page.nextOffset)) : page);
  }

  ReadBloc<PostedReturns> get postedReturns {
    _ensureOpen();
    return _returns ??= _start(_repository.postedReturns, loadMore: (page) async =>
      page.hasMore ? page.append(await _repository.postedReturns(offset: page.nextOffset)) : page);
  }

  ReadBloc<ListingProgress> progress(String id) {
    _ensureOpen();
    return _progress.putIfAbsent(id, () => _start(() => _repository.progress(id)));
  }

  ReadBloc<ListingDetail> listing(String id) {
    _ensureOpen();
    return _details.putIfAbsent(id, () => _start(() => _repository.listing(id)));
  }

  ReadBloc<HoldingData> holding(String id) {
    _ensureOpen();
    return _holdings.putIfAbsent(id, () => _start(() => _repository.holding(id),
      loadMore: (page) async => page.hasMore
        ? page.append(await _repository.holding(id, offset: page.nextOffset)) : page));
  }

  ReadBloc<ParticipationContext> participation(String id) {
    _ensureOpen();
    return _participations.putIfAbsent(
      id, () => _start(() => _repository.participation(id, _store)),
    );
  }

  void refreshWalletReads() {
    _ensureOpen();
    _wallet?.add(const ReadRequested());
    _transactions?.add(const ReadRequested());
    _statement?.add(const WalletStatementRefreshRequested());
  }

  /// Reload only instantiated views after an authenticated server receipt.
  void refreshAfterContribution(String listingId) {
    _ensureOpen();
    _listings?.add(const ReadRequested());
    _discovery?.add(const DiscoveryRefreshRequested());
    _wallet?.add(const ReadRequested());
    _transactions?.add(const ReadRequested());
    _statement?.add(const WalletStatementRefreshRequested());
    _portfolio?.add(const ReadRequested());
    _returns?.add(const ReadRequested());
    _progress[listingId]?.add(const ReadRequested());
    _details[listingId]?.add(const ReadRequested());
    _holdings[listingId]?.add(const ReadRequested());
    _participations[listingId]?.add(const ReadRequested());
  }

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    await Future.wait<void>([
      if (_discovery != null) _discovery!.close(),
      if (_listings != null) _listings!.close(),
      if (_wallet != null) _wallet!.close(),
      if (_transactions != null) _transactions!.close(),
      if (_statement != null) _statement!.close(),
      if (_portfolio != null) _portfolio!.close(),
      if (_returns != null) _returns!.close(),
      for (final bloc in _progress.values) bloc.close(),
      for (final bloc in _details.values) bloc.close(),
      for (final bloc in _holdings.values) bloc.close(),
      for (final bloc in _participations.values) bloc.close(),
    ]);
    _details.clear();
    _holdings.clear();
    _participations.clear();
    _discovery = null;
    _listings = null;
    _wallet = null;
    _transactions = null;
    _statement = null;
    _portfolio = null;
    _returns = null;
    _progress.clear();
  }
}
