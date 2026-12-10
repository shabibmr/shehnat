import 'dart:async';

import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_bloc.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_event.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/models/json_read.dart';
import 'package:shehnat_investor/models/records.dart';
import 'package:shehnat_investor/participation/submission.dart';

class ListingDetail {
  ListingDetail.fromJson(Map<String, dynamic> json)
    : listing = ListingSummary.fromJson(json),
      status = reqString(json, 'status'),
      approvedVersionId = reqString(json, 'approved_version_id'),
      origin = reqString(json, 'origin_name'),
      destination = reqString(json, 'destination_name'),
      raisedCents = reqCents(json, 'raised_cents'),
      remainingCents = reqCents(json, 'remaining_cents'),
      ruleCode = reqString(json, 'financial_rule_code'),
      ruleRevision = reqInt(json, 'financial_rule_revision');
  final ListingSummary listing;
  final String status,
      approvedVersionId,
      origin,
      destination,
      raisedCents,
      remainingCents,
      ruleCode;
  final int ruleRevision;
}

class Holding {
  Holding.fromJson(Map<String, dynamic> json)
    : id = reqString(json, 'id'),
      name = reqString(json, 'name'),
      status = reqString(json, 'status'),
      contributedCents = reqCents(json, 'contributed_cents'),
      refundedCents = reqCents(json, 'refunded_cents'),
      count = reqInt(json, 'contribution_count'),
      stage = reqInt(json, 'stage'),
      lastContributionAt = reqString(json, 'last_contribution_at');
  final String id,
      name,
      status,
      contributedCents,
      refundedCents,
      lastContributionAt;
  final int count, stage;
}

// Temporary lifecycle bridge: Riverpod owns and disposes each BLoC until
// application-wide dependency injection is migrated. ReadBloc owns read state.
final investorReadRepositoryProvider = Provider<InvestorReadRepository>(
  (ref) => InvestorReadRepository(ref.watch(investorApiProvider)),
);

ReadBloc<T> _startRead<T>(Ref ref, Future<T> Function() load) {
  final bloc = ReadBloc<T>(load)..add(const ReadRequested());
  ref.onDispose(() => unawaited(bloc.close()));
  return bloc;
}

final listingsProvider = Provider.autoDispose<ReadBloc<List<ListingSummary>>>(
  (ref) => _startRead(ref, ref.watch(investorReadRepositoryProvider).listings),
);
final listingProvider = Provider.autoDispose.family<ReadBloc<ListingDetail>, String>(
  (ref, id) {
    final repository = ref.watch(investorReadRepositoryProvider);
    return _startRead(ref, () => repository.listing(id));
  },
);
final walletProvider = Provider.autoDispose<ReadBloc<WalletSnapshot>>(
  (ref) => _startRead(ref, ref.watch(investorReadRepositoryProvider).wallet),
);
final transactionsProvider = Provider.autoDispose<ReadBloc<WalletTransactions>>(
  (ref) => _startRead(ref, ref.watch(investorReadRepositoryProvider).transactions),
);

class PortfolioData {
  PortfolioData.fromJson(Map<String, dynamic> json)
    : items = reqItems(json, Holding.fromJson),
      hasMore = reqBool(json, 'hasMore');
  final List<Holding> items;
  final bool hasMore;
}

class ContributionRecord {
  ContributionRecord.fromJson(Map<String, dynamic> json)
    : id = reqString(json, 'id'),
      amountCents = reqCents(json, 'amount_cents'),
      createdAt = reqString(json, 'created_at'),
      journalId = reqString(json, 'ledger_transaction_id');
  final String id, amountCents, createdAt, journalId;
}

class HoldingData {
  HoldingData.fromJson(Map<String, dynamic> json)
    : holding = Holding.fromJson(json),
      contributions = reqItems({
        'items': json['contributions'],
      }, ContributionRecord.fromJson),
      hasMore = reqBool(json, 'hasMore');
  final Holding holding;
  final List<ContributionRecord> contributions;
  final bool hasMore;
}

final portfolioProvider = Provider.autoDispose<ReadBloc<PortfolioData>>(
  (ref) => _startRead(ref, ref.watch(investorReadRepositoryProvider).portfolio),
);
final holdingProvider = Provider.autoDispose.family<ReadBloc<HoldingData>, String>(
  (ref, id) {
    final repository = ref.watch(investorReadRepositoryProvider);
    return _startRead(ref, () => repository.holding(id));
  },
);

class ParticipationContext {
  const ParticipationContext(
    this.detail,
    this.wallet,
    this.account,
    this.party,
    this.pending,
  );
  final ListingDetail detail;
  final WalletSnapshot wallet;
  final Account account;
  final Party party;
  final PendingContribution? pending;
  bool get eligible =>
      account.permissions.contains('investment.create') &&
      party.status == 'active' &&
      party.kycStatus == 'approved';
}

final participationProvider = Provider.autoDispose
    .family<ReadBloc<ParticipationContext>, String>((ref, id) {
      final repository = ref.watch(investorReadRepositoryProvider);
      final store = ref.watch(pendingStoreProvider);
      return _startRead(ref, () => repository.participation(id, store));
    });

String participationError(Object error) {
  if (error is ApiException) {
    return switch (error.code) {
      'authentication_required' ||
      'invalid_token' => 'Your session has expired. Sign in again.',
      'investor_required' || 'forbidden' || 'customer_required' => 'An approved investor account is required. Check your verification status.',
      'not_found' => 'This listing is unavailable or you do not have access.',
      'wallet_not_provisioned' => 'Your wallet is not available yet. Complete verification or contact support.',
      'financial_execution_disabled' =>
        'Participation is not available yet. No new confirmation was received.',
      'funding_rejected' => 'The contribution could not be accepted. Check your balance, remaining funding and account eligibility.',
      'rate_limited' => 'Too many requests. Wait a moment before trying again.',
      _ => 'We could not confirm the request. Please try again.',
    };
  }
  return 'We could not load or confirm this request. Check your connection and try again.';
}

// Typed read boundary; no financial mutation is exposed here.
final class InvestorReadRepository {
  InvestorReadRepository(this._api);
  final InvestorApi _api;

  Future<List<ListingSummary>> listings() async =>
      ListingSummary.listFromJson(await _api.listings());

  Future<ListingDetail> listing(String id) async =>
      ListingDetail.fromJson(await _api.listingDetail(id));

  Future<WalletSnapshot> wallet() async =>
      WalletSnapshot.fromJson(await _api.wallet());

  Future<WalletTransactions> transactions() async =>
      WalletTransactions.fromJson(await _api.walletTransactions());

  Future<PortfolioData> portfolio() async =>
      PortfolioData.fromJson(await _api.portfolio());

  Future<HoldingData> holding(String id) async =>
      HoldingData.fromJson(await _api.holding(id));

  Future<ParticipationContext> participation(String id, PendingStore store) async {
    final account = Account.fromJson(await _api.me());
    final values = await Future.wait([
      _api.listingDetail(id),
      _api.wallet(),
      _api.party(),
    ]);
    return ParticipationContext(
      ListingDetail.fromJson(values[0]),
      WalletSnapshot.fromJson(values[1]),
      account,
      Party.fromJson(values[2]),
      await store.read(account.id, id),
    );
  }
}
