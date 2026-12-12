import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/api/support_reference.dart';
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
  InvestmentReview get review=>InvestmentReview(approvedVersionId,ruleCode,ruleRevision);
}

class Holding {
  Holding.fromJson(Map<String, dynamic> json)
    : id = reqString(json, 'id'),
      name = reqString(json, 'name'),
      versionId = optString(json, 'listing_version_id'),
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
  final String? versionId;
  (String, String?) get key => (id, versionId);
}

String? _readSnapshot(Map<String,dynamic> json) {
  final token=optString(json,'snapshot');
  if(token!=null&&!RegExp(r'^[0-9a-f]{64}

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
    : this._(Holding.fromJson(json), reqItems({
        'items': json['contributions'],
      }, ContributionRecord.fromJson), reqBool(json, 'hasMore'),snapshot:_readSnapshot(json));
  HoldingData._(this.holding, List<ContributionRecord> rows, this.hasMore,{int? offset,this.snapshot})
    : contributions = List.unmodifiable(rows), nextOffset = offset ?? rows.length;
  final Holding holding;
  final List<ContributionRecord> contributions;
  final bool hasMore;
  final int nextOffset;
  final String? snapshot;
  HoldingData append(HoldingData page) {
    if(page.holding.key!=holding.key){
      throw ApiException(409,'portfolio_version_conflict');
    }
    _verifyPageSnapshot(snapshot,page.snapshot);
    return HoldingData._(page.holding,
      {...{for(final row in contributions)row.id:row},for(final row in page.contributions)row.id:row}.values.toList(),
      page.hasMore&&page.contributions.isNotEmpty,offset:nextOffset+page.contributions.length,snapshot:snapshot);
  }
}

class ShipmentMilestone {
  ShipmentMilestone.fromJson(Map<String, dynamic> json)
    : stage = reqInt(json, 'stage'), recordedAt = reqString(json, 'recordedAt');
  final int stage;
  final String recordedAt;
}

class ShipmentProgress {
  ShipmentProgress.fromJson(Map<String, dynamic> json)
    : number = reqInt(json, 'number'),
      name = reqString(json, 'name'),
      plannedStartDays = reqInt(json, 'plannedStartDays'),
      stage = reqInt(json, 'stage'),
      milestones = List.unmodifiable(reqItems({'items': json['milestones']}, ShipmentMilestone.fromJson));
  final int number, plannedStartDays, stage;
  final String name;
  final List<ShipmentMilestone> milestones;
}

class ListingProgress {
  ListingProgress.fromJson(Map<String, dynamic> json)
    : listingId = reqString(json, 'listingId'),
      versionId = optString(json,'listingVersionId'),
      stage = reqInt(json, 'stage'),
      expectedCostCents = reqCents(json, 'expectedCostCents'),
      expectedSaleCents = reqCents(json, 'expectedSaleCents'),
      paidExpenseCents = reqCents(json, 'paidExpenseCents'),
      receivedSaleCents = reqCents(json, 'receivedSaleCents'),
      shipments = List.unmodifiable(reqItems({'items': json['shipments']}, ShipmentProgress.fromJson));
  final String listingId, expectedCostCents, expectedSaleCents, paidExpenseCents, receivedSaleCents;
  final String? versionId;
  final int stage;
  final List<ShipmentProgress> shipments;
}

class PostedReturn {
  PostedReturn.fromJson(Map<String, dynamic> json)
    : id = reqString(json, 'allocation_id'),
      listingId = reqString(json, 'listing_id'),
      versionId = optString(json,'listing_version_id'),
      contributionId = reqString(json, 'contribution_id'),
      capitalCents = reqCents(json, 'capital_cents'),
      profitLossCents = reqCents(json, 'profit_loss_cents'),
      payoutCents = reqCents(json, 'payout_cents'),
      postedAt = reqString(json, 'posted_at') {
    final capital = BigInt.parse(capitalCents), payout = BigInt.parse(payoutCents);
    if (capital <= BigInt.zero || payout < BigInt.zero ||
        capital + BigInt.parse(profitLossCents) != payout) {
      throw const FormatException('Posted allocation does not reconcile');
    }
  }
  final String id, listingId, contributionId, capitalCents, profitLossCents, payoutCents, postedAt;
  final String? versionId;
}

class PostedReturns {
  PostedReturns.fromJson(Map<String, dynamic> json)
    : this._(reqItems(json, PostedReturn.fromJson),reqBool(json,'hasMore'),snapshot:_readSnapshot(json));
  PostedReturns._(List<PostedReturn> rows,this.hasMore,{int? offset,this.snapshot})
    : items=List.unmodifiable(rows),nextOffset=offset??rows.length;
  final List<PostedReturn> items;
  final bool hasMore;
  final int nextOffset;
  final String? snapshot;
  PostedReturns append(PostedReturns page) {
    _verifyPageSnapshot(snapshot,page.snapshot);
    return PostedReturns._(
      {...{for(final row in items)row.id:row},for(final row in page.items)row.id:row}.values.toList(),
      page.hasMore&&page.items.isNotEmpty,offset:nextOffset+page.items.length,snapshot:snapshot);
  }
}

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
      account.accountType=='customer' && account.partyId==party.id &&
      account.permissions.contains('investment.create') &&
      party.status == 'active' &&
      party.kycStatus == 'approved';
}

String participationError(Object error) {
  if (error is ApiException) {
    final message = switch (error.code) {
      'authentication_required' ||
      'invalid_token' => 'Your session has expired. Sign in again.',
      'investor_required' || 'forbidden' || 'customer_required' => 'An approved investor account is required. Check your verification status.',
      'not_found' => 'This listing is unavailable or you do not have access.',
      'portfolio_version_conflict' => 'Select an exact holding revision or contact support before relying on its totals.',
      'financial_snapshot_changed' => 'Financial records changed while loading older pages. Refresh to obtain a consistent view.',
      'wallet_not_provisioned' => 'Your wallet is not available yet. Complete verification or contact support.',
      'financial_execution_disabled' =>
        'Participation is not available yet. No new confirmation was received.',
      'investment_review_changed' => 'The approved terms changed. Refresh and review the current terms before a new contribution.',
      'investment_review_required' => 'This older request has no recorded review. No new contribution can be posted; contact support to reconcile it.',
      'idempotency_conflict' => 'The saved request does not match the recorded contribution. Contact support to reconcile it.',
      'funding_rejected' => 'The contribution could not be accepted. Check your balance, remaining funding and account eligibility.',
      'rate_limited' => 'Too many requests. Wait a moment before trying again.',
      _ => 'We could not confirm the request. Please try again.',
    };
    return message + safeSupportReference(error);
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

  Future<WalletTransactions> transactions({
    int? limit, String? before, String? kind, String? direction,
  }) async => WalletTransactions.fromJson(await _api.walletTransactions(
    limit: limit, before: before, kind: kind, direction: direction,
  ));

  Future<PortfolioData> portfolio({int offset=0,String? snapshot}) async =>
      PortfolioData.fromJson(await _api.portfolio(offset:offset,snapshot:snapshot));

  Future<HoldingData> holding(String id,{int offset=0,String? versionId,String? snapshot}) async {
    final result=HoldingData.fromJson(await _api.holding(id,offset:offset,versionId:versionId,snapshot:snapshot));
    if(result.holding.id!=id||(versionId!=null&&result.holding.versionId!=versionId)){
      throw ApiException(409,'portfolio_version_conflict');
    }
    return result;
  }

  Future<ListingProgress> progress(String id,{String? versionId}) async {
    final result=ListingProgress.fromJson(await _api.progress(id,versionId:versionId));
    if(result.listingId!=id||(versionId!=null&&result.versionId!=versionId)){
      throw ApiException(409,'portfolio_version_conflict');
    }
    return result;
  }

  Future<PostedReturns> postedReturns({int offset=0,String? snapshot}) async =>
      PostedReturns.fromJson(await _api.postedReturns(offset:offset,snapshot:snapshot));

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
).hasMatch(token)){
    throw const FormatException('Invalid financial snapshot');
  }
  return token;
}

void _verifyPageSnapshot(String? expected,String? actual) {
  if(expected!=actual){
    throw ApiException(409,'financial_snapshot_changed');
  }
}

class PortfolioSummary {
  PortfolioSummary.fromJson(Map<String,dynamic> json)
    : contributedCents=reqCents(json,'contributedCents'),
      refundedCents=reqCents(json,'refundedCents'),
      holdingCount=reqString(json,'holdingCount') {
    if(!RegExp(r'^(?:0|[1-9][0-9]*)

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
    : this._(Holding.fromJson(json), reqItems({
        'items': json['contributions'],
      }, ContributionRecord.fromJson), reqBool(json, 'hasMore'));
  HoldingData._(this.holding, List<ContributionRecord> rows, this.hasMore, [int? offset])
    : contributions = List.unmodifiable(rows), nextOffset = offset ?? rows.length;
  final Holding holding;
  final List<ContributionRecord> contributions;
  final bool hasMore;
  final int nextOffset;
  HoldingData append(HoldingData page) {
    if (page.holding.key != holding.key) throw const FormatException('Holding changed; refresh required');
    return HoldingData._(page.holding,
      {...{for (final row in contributions) row.id: row},
       for (final row in page.contributions) row.id: row}.values.toList(),
      page.hasMore && page.contributions.isNotEmpty, nextOffset + page.contributions.length);
  }
}

class ShipmentMilestone {
  ShipmentMilestone.fromJson(Map<String, dynamic> json)
    : stage = reqInt(json, 'stage'), recordedAt = reqString(json, 'recordedAt');
  final int stage;
  final String recordedAt;
}

class ShipmentProgress {
  ShipmentProgress.fromJson(Map<String, dynamic> json)
    : number = reqInt(json, 'number'),
      name = reqString(json, 'name'),
      plannedStartDays = reqInt(json, 'plannedStartDays'),
      stage = reqInt(json, 'stage'),
      milestones = List.unmodifiable(reqItems({'items': json['milestones']}, ShipmentMilestone.fromJson));
  final int number, plannedStartDays, stage;
  final String name;
  final List<ShipmentMilestone> milestones;
}

class ListingProgress {
  ListingProgress.fromJson(Map<String, dynamic> json)
    : listingId = reqString(json, 'listingId'),
      stage = reqInt(json, 'stage'),
      expectedCostCents = reqCents(json, 'expectedCostCents'),
      expectedSaleCents = reqCents(json, 'expectedSaleCents'),
      paidExpenseCents = reqCents(json, 'paidExpenseCents'),
      receivedSaleCents = reqCents(json, 'receivedSaleCents'),
      shipments = List.unmodifiable(reqItems({'items': json['shipments']}, ShipmentProgress.fromJson));
  final String listingId, expectedCostCents, expectedSaleCents, paidExpenseCents, receivedSaleCents;
  final int stage;
  final List<ShipmentProgress> shipments;
}

class PostedReturn {
  PostedReturn.fromJson(Map<String, dynamic> json)
    : id = reqString(json, 'allocation_id'),
      listingId = reqString(json, 'listing_id'),
      contributionId = reqString(json, 'contribution_id'),
      capitalCents = reqCents(json, 'capital_cents'),
      profitLossCents = reqCents(json, 'profit_loss_cents'),
      payoutCents = reqCents(json, 'payout_cents'),
      postedAt = reqString(json, 'posted_at') {
    final capital = BigInt.parse(capitalCents), payout = BigInt.parse(payoutCents);
    if (capital <= BigInt.zero || payout < BigInt.zero ||
        capital + BigInt.parse(profitLossCents) != payout) {
      throw const FormatException('Posted allocation does not reconcile');
    }
  }
  final String id, listingId, contributionId, capitalCents, profitLossCents, payoutCents, postedAt;
}

class PostedReturns {
  PostedReturns.fromJson(Map<String, dynamic> json)
    : this._(reqItems(json, PostedReturn.fromJson), reqBool(json, 'hasMore'));
  PostedReturns._(List<PostedReturn> rows, this.hasMore, [int? offset])
    : items = List.unmodifiable(rows), nextOffset = offset ?? rows.length;
  final List<PostedReturn> items;
  final bool hasMore;
  final int nextOffset;
  PostedReturns append(PostedReturns page) => PostedReturns._(
    {...{for (final row in items) row.id: row},
     for (final row in page.items) row.id: row}.values.toList(),
    page.hasMore && page.items.isNotEmpty, nextOffset + page.items.length);
}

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
      account.accountType=='customer' && account.partyId==party.id &&
      account.permissions.contains('investment.create') &&
      party.status == 'active' &&
      party.kycStatus == 'approved';
}

String participationError(Object error) {
  if (error is ApiException) {
    final message = switch (error.code) {
      'authentication_required' ||
      'invalid_token' => 'Your session has expired. Sign in again.',
      'investor_required' || 'forbidden' || 'customer_required' => 'An approved investor account is required. Check your verification status.',
      'not_found' => 'This listing is unavailable or you do not have access.',
      'portfolio_version_conflict' => 'This holding contains inconsistent historical revisions. Contact support before relying on its totals.',
      'wallet_not_provisioned' => 'Your wallet is not available yet. Complete verification or contact support.',
      'financial_execution_disabled' =>
        'Participation is not available yet. No new confirmation was received.',
      'investment_review_changed' => 'The approved terms changed. Refresh and review the current terms before a new contribution.',
      'investment_review_required' => 'This older request has no recorded review. No new contribution can be posted; contact support to reconcile it.',
      'idempotency_conflict' => 'The saved request does not match the recorded contribution. Contact support to reconcile it.',
      'funding_rejected' => 'The contribution could not be accepted. Check your balance, remaining funding and account eligibility.',
      'rate_limited' => 'Too many requests. Wait a moment before trying again.',
      _ => 'We could not confirm the request. Please try again.',
    };
    return message + safeSupportReference(error);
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

  Future<WalletTransactions> transactions({
    int? limit, String? before, String? kind, String? direction,
  }) async => WalletTransactions.fromJson(await _api.walletTransactions(
    limit: limit, before: before, kind: kind, direction: direction,
  ));

  Future<PortfolioData> portfolio({int offset = 0}) async =>
      PortfolioData.fromJson(await _api.portfolio(offset: offset));

  Future<HoldingData> holding(String id, {int offset = 0}) async {
    final result = HoldingData.fromJson(await _api.holding(id, offset: offset));
    if (result.holding.id != id) throw const FormatException('Unexpected holding identity');
    return result;
  }

  Future<ListingProgress> progress(String id) async {
    final result = ListingProgress.fromJson(await _api.progress(id));
    if (result.listingId != id) throw const FormatException('Unexpected listing progress');
    return result;
  }

  Future<PostedReturns> postedReturns({int offset = 0}) async =>
      PostedReturns.fromJson(await _api.postedReturns(offset: offset));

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
).hasMatch(holdingCount)||
       BigInt.parse(contributedCents)<BigInt.zero||BigInt.parse(refundedCents)<BigInt.zero){
      throw const FormatException('Invalid portfolio summary');
    }
  }
  final String contributedCents,refundedCents,holdingCount;
  (String,String,String) get key=>(contributedCents,refundedCents,holdingCount);
}

class PortfolioData {
  PortfolioData.fromJson(Map<String, dynamic> json)
    : this._(reqItems(json, Holding.fromJson),reqBool(json,'hasMore'),
        summary:json['summary']==null?null:PortfolioSummary.fromJson(asMap(json['summary'])),
        snapshot:_readSnapshot(json));
  PortfolioData._(List<Holding> rows,this.hasMore,{int? offset,this.summary,this.snapshot})
    : items=List.unmodifiable(rows),nextOffset=offset??rows.length;
  final List<Holding> items;
  final bool hasMore;
  final int nextOffset;
  final PortfolioSummary? summary;
  final String? snapshot;
  PortfolioData append(PortfolioData page) {
    _verifyPageSnapshot(snapshot,page.snapshot);
    if(summary?.key!=page.summary?.key){
      throw ApiException(409,'financial_snapshot_changed');
    }
    return PortfolioData._(
      {...{for(final row in items)row.key:row},for(final row in page.items)row.key:row}.values.toList(),
      page.hasMore&&page.items.isNotEmpty,offset:nextOffset+page.items.length,
      summary:summary,snapshot:snapshot);
  }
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
    : this._(Holding.fromJson(json), reqItems({
        'items': json['contributions'],
      }, ContributionRecord.fromJson), reqBool(json, 'hasMore'));
  HoldingData._(this.holding, List<ContributionRecord> rows, this.hasMore, [int? offset])
    : contributions = List.unmodifiable(rows), nextOffset = offset ?? rows.length;
  final Holding holding;
  final List<ContributionRecord> contributions;
  final bool hasMore;
  final int nextOffset;
  HoldingData append(HoldingData page) {
    if (page.holding.key != holding.key) throw const FormatException('Holding changed; refresh required');
    return HoldingData._(page.holding,
      {...{for (final row in contributions) row.id: row},
       for (final row in page.contributions) row.id: row}.values.toList(),
      page.hasMore && page.contributions.isNotEmpty, nextOffset + page.contributions.length);
  }
}

class ShipmentMilestone {
  ShipmentMilestone.fromJson(Map<String, dynamic> json)
    : stage = reqInt(json, 'stage'), recordedAt = reqString(json, 'recordedAt');
  final int stage;
  final String recordedAt;
}

class ShipmentProgress {
  ShipmentProgress.fromJson(Map<String, dynamic> json)
    : number = reqInt(json, 'number'),
      name = reqString(json, 'name'),
      plannedStartDays = reqInt(json, 'plannedStartDays'),
      stage = reqInt(json, 'stage'),
      milestones = List.unmodifiable(reqItems({'items': json['milestones']}, ShipmentMilestone.fromJson));
  final int number, plannedStartDays, stage;
  final String name;
  final List<ShipmentMilestone> milestones;
}

class ListingProgress {
  ListingProgress.fromJson(Map<String, dynamic> json)
    : listingId = reqString(json, 'listingId'),
      stage = reqInt(json, 'stage'),
      expectedCostCents = reqCents(json, 'expectedCostCents'),
      expectedSaleCents = reqCents(json, 'expectedSaleCents'),
      paidExpenseCents = reqCents(json, 'paidExpenseCents'),
      receivedSaleCents = reqCents(json, 'receivedSaleCents'),
      shipments = List.unmodifiable(reqItems({'items': json['shipments']}, ShipmentProgress.fromJson));
  final String listingId, expectedCostCents, expectedSaleCents, paidExpenseCents, receivedSaleCents;
  final int stage;
  final List<ShipmentProgress> shipments;
}

class PostedReturn {
  PostedReturn.fromJson(Map<String, dynamic> json)
    : id = reqString(json, 'allocation_id'),
      listingId = reqString(json, 'listing_id'),
      contributionId = reqString(json, 'contribution_id'),
      capitalCents = reqCents(json, 'capital_cents'),
      profitLossCents = reqCents(json, 'profit_loss_cents'),
      payoutCents = reqCents(json, 'payout_cents'),
      postedAt = reqString(json, 'posted_at') {
    final capital = BigInt.parse(capitalCents), payout = BigInt.parse(payoutCents);
    if (capital <= BigInt.zero || payout < BigInt.zero ||
        capital + BigInt.parse(profitLossCents) != payout) {
      throw const FormatException('Posted allocation does not reconcile');
    }
  }
  final String id, listingId, contributionId, capitalCents, profitLossCents, payoutCents, postedAt;
}

class PostedReturns {
  PostedReturns.fromJson(Map<String, dynamic> json)
    : this._(reqItems(json, PostedReturn.fromJson), reqBool(json, 'hasMore'));
  PostedReturns._(List<PostedReturn> rows, this.hasMore, [int? offset])
    : items = List.unmodifiable(rows), nextOffset = offset ?? rows.length;
  final List<PostedReturn> items;
  final bool hasMore;
  final int nextOffset;
  PostedReturns append(PostedReturns page) => PostedReturns._(
    {...{for (final row in items) row.id: row},
     for (final row in page.items) row.id: row}.values.toList(),
    page.hasMore && page.items.isNotEmpty, nextOffset + page.items.length);
}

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
      account.accountType=='customer' && account.partyId==party.id &&
      account.permissions.contains('investment.create') &&
      party.status == 'active' &&
      party.kycStatus == 'approved';
}

String participationError(Object error) {
  if (error is ApiException) {
    final message = switch (error.code) {
      'authentication_required' ||
      'invalid_token' => 'Your session has expired. Sign in again.',
      'investor_required' || 'forbidden' || 'customer_required' => 'An approved investor account is required. Check your verification status.',
      'not_found' => 'This listing is unavailable or you do not have access.',
      'portfolio_version_conflict' => 'This holding contains inconsistent historical revisions. Contact support before relying on its totals.',
      'wallet_not_provisioned' => 'Your wallet is not available yet. Complete verification or contact support.',
      'financial_execution_disabled' =>
        'Participation is not available yet. No new confirmation was received.',
      'investment_review_changed' => 'The approved terms changed. Refresh and review the current terms before a new contribution.',
      'investment_review_required' => 'This older request has no recorded review. No new contribution can be posted; contact support to reconcile it.',
      'idempotency_conflict' => 'The saved request does not match the recorded contribution. Contact support to reconcile it.',
      'funding_rejected' => 'The contribution could not be accepted. Check your balance, remaining funding and account eligibility.',
      'rate_limited' => 'Too many requests. Wait a moment before trying again.',
      _ => 'We could not confirm the request. Please try again.',
    };
    return message + safeSupportReference(error);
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

  Future<WalletTransactions> transactions({
    int? limit, String? before, String? kind, String? direction,
  }) async => WalletTransactions.fromJson(await _api.walletTransactions(
    limit: limit, before: before, kind: kind, direction: direction,
  ));

  Future<PortfolioData> portfolio({int offset = 0}) async =>
      PortfolioData.fromJson(await _api.portfolio(offset: offset));

  Future<HoldingData> holding(String id, {int offset = 0}) async {
    final result = HoldingData.fromJson(await _api.holding(id, offset: offset));
    if (result.holding.id != id) throw const FormatException('Unexpected holding identity');
    return result;
  }

  Future<ListingProgress> progress(String id) async {
    final result = ListingProgress.fromJson(await _api.progress(id));
    if (result.listingId != id) throw const FormatException('Unexpected listing progress');
    return result;
  }

  Future<PostedReturns> postedReturns({int offset = 0}) async =>
      PostedReturns.fromJson(await _api.postedReturns(offset: offset));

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
