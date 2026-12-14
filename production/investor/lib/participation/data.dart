import 'package:shehnat_investor/features/wallet_statement/domain/statement_period.dart';
import 'package:shehnat_investor/features/activity/domain/account_event.dart';
import 'package:shehnat_investor/features/activity/data/account_activity.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/api/support_reference.dart';
import 'package:shehnat_investor/models/json_read.dart';
import 'package:shehnat_investor/features/discovery/data/approved_listing_page.dart';
import 'package:shehnat_investor/models/records.dart';
import 'package:shehnat_investor/participation/submission.dart';

class ListingDetail {
  ListingDetail.fromJson(Map<String, dynamic> json)
    : listing = ListingSummary.fromJson(json),
      status = reqString(json, 'status'),
      listingNumber = optString(json, 'listing_number'),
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
  final String? listingNumber;
  InvestmentReview get review=>InvestmentReview(approvedVersionId,ruleCode,ruleRevision);
}

/// Separately authorized current funding projection. Required capital is not
/// evidence of an actual source payment or a pinned investment revision.
final class CurrentFundingAllocation {
  CurrentFundingAllocation.fromJson(Map<String, dynamic> json)
    : progress = FundingProgress.fromJson(json),
      depositWaived = reqBool(json, 'deposit_waived'),
      treasuryStandInCents = optString(json, 'stand_in_cents') {
    final target = BigInt.parse(progress.targetCents);
    final raised = BigInt.parse(progress.raisedCents);
    final remaining = BigInt.parse(progress.remainingCents);
    final deposit = BigInt.parse(progress.managerDepositCents);
    final standIn = treasuryStandInCents == null
        ? null : BigInt.tryParse(treasuryStandInCents!);
    final difference = target - raised;
    if (progress.id.trim().isEmpty || progress.status.trim().isEmpty ||
        target <= BigInt.zero || raised < BigInt.zero ||
        remaining != (difference < BigInt.zero ? BigInt.zero : difference) ||
        deposit < BigInt.zero || deposit > target ||
        (depositWaived && (deposit != BigInt.zero || standIn == null ||
            standIn <= BigInt.zero || standIn > target)) ||
        (!depositWaived && (deposit <= BigInt.zero || treasuryStandInCents != null))) {
      throw const FormatException('Invalid funding allocation');
    }
    if (treasuryStandInCents != null) {
      reqCents(json, 'stand_in_cents');
    }
  }

  final FundingProgress progress;
  final bool depositWaived;
  final String? treasuryStandInCents;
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
  if(token!=null&&!RegExp(r'^[0-9a-f]{64}$').hasMatch(token)){
    throw const FormatException('Invalid financial snapshot');
  }
  return token;
}

void _verifyPageSnapshot(String? expected,String? actual) {
  if(expected!=actual){
    throw ApiException(409,'financial_snapshot_changed');
  }
}

typedef PortfolioStatusCounts = ({String live, String completed, String other});

class PortfolioSummary {
  PortfolioSummary.fromJson(Map<String, dynamic> json)
    : contributedCents = reqCents(json, 'contributedCents'),
      refundedCents = reqCents(json, 'refundedCents'),
      holdingCount = _count(json, 'holdingCount'),
      statusCounts = json.containsKey('statusCounts')
          ? _readStatusCounts(asMap(json['statusCounts']))
          : null {
    if (BigInt.parse(contributedCents) < BigInt.zero ||
        BigInt.parse(refundedCents) < BigInt.zero ||
        BigInt.parse(refundedCents) > BigInt.parse(contributedCents)) {
      throw const FormatException('Invalid portfolio summary');
    }
    final counts = statusCounts;
    if (counts != null &&
        BigInt.parse(counts.live) + BigInt.parse(counts.completed) +
            BigInt.parse(counts.other) != BigInt.parse(holdingCount)) {
      throw const FormatException('Portfolio status counts do not match the total');
    }
  }

  final String contributedCents, refundedCents, holdingCount;
  final PortfolioStatusCounts? statusCounts;

  (String, String, String, PortfolioStatusCounts?) get key =>
      (contributedCents, refundedCents, holdingCount, statusCounts);

  static String _count(Map<String, dynamic> json, String key) {
    final value = reqString(json, key);
    if (!RegExp(r'^(?:0|[1-9][0-9]*)$').hasMatch(value)) {
      throw FormatException('Invalid portfolio count', key);
    }
    return value;
  }

  static PortfolioStatusCounts _readStatusCounts(Map<String, dynamic> json) => (
    live: _count(json, 'live'),
    completed: _count(json, 'completed'),
    other: _count(json, 'other'),
  );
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
  // A fingerprinted account prefix must agree with its authoritative summary.
  // Legacy responses without a fingerprint remain loaded-only evidence.
  void verifyAccountPrefix() {
    if (snapshot == null) return;
    final totals = summary;
    if (totals == null) {
      throw const FormatException('Missing portfolio snapshot summary');
    }
    final count = BigInt.from(items.length);
    final expectedCount = BigInt.parse(totals.holdingCount);
    var gross = BigInt.zero;
    var refunds = BigInt.zero;
    var live = 0, completed = 0, other = 0;
    final keys = <(String, String?)>{};
    for (final row in items) {
      final contributed = BigInt.parse(row.contributedCents);
      final refunded = BigInt.parse(row.refundedCents);
      if (row.id.trim().isEmpty || !keys.add(row.key) ||
          contributed < BigInt.zero || refunded < BigInt.zero ||
          refunded > contributed || row.count < 1) {
        throw const FormatException('Invalid portfolio holding');
      }
      gross += contributed;
      refunds += refunded;
      if (row.status == 'live') {
        live++;
      } else if (row.status == 'completed') {
        completed++;
      } else {
        other++;
      }
    }
    bool agrees(BigInt loaded, BigInt total) =>
        hasMore ? loaded <= total : loaded == total;
    final status = totals.statusCounts;
    if ((hasMore && (items.isEmpty || count >= expectedCount)) ||
        !agrees(count, expectedCount) ||
        !agrees(gross, BigInt.parse(totals.contributedCents)) ||
        !agrees(refunds, BigInt.parse(totals.refundedCents)) ||
        (status != null &&
          (!agrees(BigInt.from(live), BigInt.parse(status.live)) ||
           !agrees(BigInt.from(completed), BigInt.parse(status.completed)) ||
           !agrees(BigInt.from(other), BigInt.parse(status.other))))) {
      throw const FormatException('Portfolio snapshot does not reconcile');
    }
  }

  PortfolioData append(PortfolioData page) {
    _verifyPageSnapshot(snapshot,page.snapshot);
    if(summary?.key!=page.summary?.key){
      throw ApiException(409,'financial_snapshot_changed');
    }
    final combined = [...items, ...page.items];
    if (!hasMore || page.items.isEmpty ||
        combined.map((row) => row.key).toSet().length != combined.length) {
      throw ApiException(409, 'financial_snapshot_changed');
    }
    return PortfolioData._(combined,
      page.hasMore,offset:nextOffset+page.items.length,
      summary:summary,snapshot:snapshot)..verifyAccountPrefix();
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
    final combined = [...contributions, ...page.contributions];
    if (!hasMore || page.contributions.isEmpty ||
        combined.map((row) => row.id).toSet().length != combined.length) {
      throw ApiException(409, 'financial_snapshot_changed');
    }
    return HoldingData._(page.holding, combined,
      page.hasMore,offset:nextOffset+page.contributions.length,snapshot:snapshot);
  }
}

class ShipmentMilestone {
  ShipmentMilestone.fromJson(Map<String, dynamic> json)
    : stage = reqInt(json, 'stage'), recordedAt = reqString(json, 'recordedAt');
  final int stage;
  final String recordedAt;
}

// Existing anonymous shipment-wide collection projection (migrations 060/065).
// Closure is independent of payment status and is not investor settlement.
class ShipmentCollection {
  ShipmentCollection.fromJson(Map<String, dynamic> json)
    : status = reqString(json, 'collectionStatus'),
      closed = reqBool(json, 'collectionClosed'),
      expectedSaleCents = _amount(json, 'expectedSaleCents'),
      invoiceAmountCents = _amount(json, 'invoiceAmountCents'),
      receivedCents = _amount(json, 'receivedCents'),
      approvedShortfallCents = _amount(json, 'approvedShortfallCents'),
      outstandingCents = _amount(json, 'outstandingCents') {
    if (!labels.containsKey(status)) {
      throw const FormatException('Unknown shipment collection status');
    }
    if (status == 'awaiting_sale') {
      if (closed || expectedSaleCents != null || invoiceAmountCents != null ||
          receivedCents != null || approvedShortfallCents != null || outstandingCents != null) {
        throw const FormatException('Invalid awaiting-sale collection');
      }
    } else if (status == 'written_off') {
      if (!closed || receivedCents != '0' || expectedSaleCents != null ||
          invoiceAmountCents != null || approvedShortfallCents != null || outstandingCents != null) {
        throw const FormatException('Invalid write-off collection');
      }
    } else {
      // Confirmed original sales return all five monetary fields. Never fill in
      // a missing value with zero, or infer closure from the status label.
      if (expectedSaleCents == null || invoiceAmountCents == null ||
          receivedCents == null || approvedShortfallCents == null ||
          outstandingCents == null) {
        throw const FormatException('Incomplete confirmed collection');
      }
      final invoice = BigInt.parse(invoiceAmountCents!);
      final received = BigInt.parse(receivedCents!);
      final shortfall = BigInt.parse(approvedShortfallCents!);
      final outstanding = BigInt.parse(outstandingCents!);
      final remainder = invoice - received - shortfall;
      if (outstanding != (remainder < BigInt.zero ? BigInt.zero : remainder) ||
          (closed && remainder != BigInt.zero) ||
          (status == 'fully_paid' && (received != invoice || shortfall != BigInt.zero)) ||
          (status == 'closed_with_shortfall' && shortfall == BigInt.zero)) {
        throw const FormatException('Inconsistent collection projection');
      }
    }
  }

  static const labels = <String, String>{
    'awaiting_sale': 'Awaiting confirmed sale',
    'awaiting_payment': 'Awaiting payment',
    'partially_paid': 'Partially collected',
    'fully_paid': 'Fully paid',
    'shortfall_under_review': 'Shortfall under review',
    'closed_with_shortfall': 'Approved shortfall recorded',
    'written_off': 'Written off',
  };

  static String? _amount(Map<String, dynamic> json, String key) {
    if (!json.containsKey(key) || json[key] == null) return null;
    final value = reqCents(json, key);
    if (!RegExp(r'^(0|[1-9][0-9]*)$').hasMatch(value)) {
      throw FormatException('Invalid nonnegative collection cents', key);
    }
    return value;
  }

  final String status;
  final bool closed;
  final String? expectedSaleCents, invoiceAmountCents, receivedCents,
      approvedShortfallCents, outstandingCents;
  String get label => labels[status]!;
}

class ShipmentProgress {
  ShipmentProgress.fromJson(Map<String, dynamic> json)
    : number = reqInt(json, 'number'),
      name = reqString(json, 'name'),
      plannedStartDays = reqInt(json, 'plannedStartDays'),
      stage = reqInt(json, 'stage'),
      collection = json['collection'] == null ? null :
        ShipmentCollection.fromJson(asMap(json['collection'])),
      milestones = List.unmodifiable(reqItems({'items': json['milestones']}, ShipmentMilestone.fromJson));
  final int number, plannedStartDays, stage;
  final String name;
  final List<ShipmentMilestone> milestones;
  final ShipmentCollection? collection;
}

// The existing progress API returns an optional schedule for the current
// approved revision. Historical revisions and older responses may omit it.
int? _optionalCycleDays(Map<String, dynamic> json, String key) {
  if (json[key] == null) return null;
  final days = reqInt(json, key);
  if (days < 0) throw FormatException('invalid cycle duration', key);
  return days;
}

class ListingSchedule {
  ListingSchedule.fromJson(Map<String, dynamic> json)
    : originalCycleDays = reqInt(json, 'originalCycleDays'),
      effectiveCycleDays = reqInt(json, 'effectiveCycleDays'),
      fundedAt = optString(json, 'fundedAt'),
      revisedExpectedAt = optString(json, 'revisedExpectedAt'),
      late = reqBool(json, 'late') {
    if (originalCycleDays < 0 || effectiveCycleDays < 0 ||
        (fundedAt == null) != (revisedExpectedAt == null) ||
        (late && fundedAt == null)) {
      throw const FormatException('Invalid shipment schedule');
    }
    if (fundedAt != null) {
      final funded = _timestamp(fundedAt!);
      final expected = _timestamp(revisedExpectedAt!);
      if (expected.isBefore(funded)) {
        throw const FormatException('Invalid shipment schedule dates');
      }
    }
  }

  static DateTime _timestamp(String value) {
    final date = DateTime.tryParse(value);
    if (date == null || !RegExp(r'(Z|[+-]\d{2}:\d{2})$').hasMatch(value)) {
      throw const FormatException('Invalid shipment schedule timestamp');
    }
    return date;
  }

  final int originalCycleDays, effectiveCycleDays;
  final String? fundedAt, revisedExpectedAt;
  final bool late;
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
      originalCycleDays = _optionalCycleDays(json, 'originalCycleDays'),
      effectiveCycleDays = _optionalCycleDays(json, 'effectiveCycleDays'),
      schedule = json['schedule'] == null ? null : ListingSchedule.fromJson(asMap(json['schedule'])),
      shipments = List.unmodifiable(reqItems({'items': json['shipments']}, ShipmentProgress.fromJson)) {
    final current = schedule;
    if (current != null &&
        ((originalCycleDays != null && originalCycleDays != current.originalCycleDays) ||
         (effectiveCycleDays != null && effectiveCycleDays != current.effectiveCycleDays))) {
      throw const FormatException('Inconsistent shipment cycle');
    }
  }
  final String listingId, expectedCostCents, expectedSaleCents, paidExpenseCents, receivedSaleCents;
  final String? versionId;
  final int stage;
  final int? originalCycleDays, effectiveCycleDays;
  final ListingSchedule? schedule;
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
    : items=List.unmodifiable(rows),nextOffset=offset??rows.length {
    if(snapshot!=null&&((hasMore&&rows.isEmpty)||rows.map((row)=>row.id).toSet().length!=rows.length)){
      throw const FormatException('Invalid posted returns page');
    }
  }
  final List<PostedReturn> items;
  final bool hasMore;
  final int nextOffset;
  final String? snapshot;

  bool get isCompleteSnapshot => snapshot!=null&&!hasMore;

  // These are sums of loaded, validated settlement allocations only.
  String get loadedCapitalCents => _sum((row) => row.capitalCents);
  String get loadedProfitLossCents => _sum((row) => row.profitLossCents);
  String get loadedPayoutCents => _sum((row) => row.payoutCents);

  String _sum(String Function(PostedReturn) amount) => items
      .fold(BigInt.zero, (sum, row) => sum + BigInt.parse(amount(row)))
      .toString();

  PostedReturns append(PostedReturns page) {
    _verifyPageSnapshot(snapshot,page.snapshot);
    if(snapshot!=null){
      final ids=items.map((row)=>row.id).toSet();
      if(page.items.isEmpty||page.items.any((row)=>!ids.add(row.id))){
        throw ApiException(409,'financial_snapshot_changed');
      }
    }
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
  // Spendable balance and holds are distinct ledger accounts.
  // A withdrawal-only restriction is not an investment permission.
  bool get validWallet => wallet.currency == 'USD' &&
      [wallet.walletBalanceCents, wallet.withdrawalHoldCents,
        wallet.complianceHoldCents].every((amount) =>
          RegExp(r'^(0|[1-9][0-9]*) && account.partyId==party.id &&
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
  Future<List<AccountEvent>> activity() async => readAccountActivity(await _api.accountActivity());
  InvestorReadRepository(this._api);
  final InvestorApi _api;

  Future<List<ListingSummary>> listings() async =>
      readApprovedListingPage(await _api.listings()).$1;

  Future<ListingDetail> listing(String id) async =>
      _ownedListingDetail(id, await _api.listingDetail(id));

  // Bind the server projection to the route before displaying its terms or
  // loading any durable contribution intent for that listing.
  ListingDetail _ownedListingDetail(String id, Map<String, dynamic> json) {
    final detail = ListingDetail.fromJson(json);
    if (detail.listing.id.toLowerCase() != id.toLowerCase() ||
        detail.listing.id.trim().isEmpty ||
        detail.approvedVersionId.trim().isEmpty ||
        detail.ruleCode.trim().isEmpty || detail.ruleRevision < 1) {
      throw const FormatException('Invalid approved listing identity');
    }
    // The merged detail contract returns net raised capital and
    // greatest(target - raised, 0). Do not present contradictory limits.
    final target = BigInt.parse(detail.listing.fundingTargetCents);
    final raised = BigInt.parse(detail.raisedCents);
    final remaining = BigInt.parse(detail.remainingCents);
    final minimum = BigInt.parse(detail.listing.minimumInvestmentCents);
    final difference = target - raised;
    if (target <= BigInt.zero || minimum <= BigInt.zero || minimum > target ||
        raised < BigInt.zero ||
        remaining != (difference < BigInt.zero ? BigInt.zero : difference)) {
      throw const FormatException('Invalid approved listing funding amounts');
    }
    return detail;
  }

  Future<CurrentFundingAllocation> fundingAllocation(String id) async {
    final result = CurrentFundingAllocation.fromJson(await _api.funding(id));
    if (result.progress.id.toLowerCase() != id.toLowerCase()) {
      throw const FormatException('Funding allocation does not match requested listing');
    }
    return result;
  }

  Future<WalletSnapshot> wallet() async =>
      WalletSnapshot.fromJson(await _api.wallet());

  Future<WalletTransactions> transactions({
    int? limit, String? before, String? kind, String? direction, StatementPeriod? period,
  }) async => WalletTransactions.fromJson(await _api.walletTransactions(
    limit: limit, before: before, kind: kind, direction: direction,
    from: period?.from, through: period?.through,
  ));

  Future<PortfolioData> portfolio({int offset=0,String? snapshot}) async {
    final page = PortfolioData.fromJson(await _api.portfolio(offset:offset,snapshot:snapshot));
    if (offset == 0) page.verifyAccountPrefix();
    return page;
  }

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
      _ownedListingDetail(id, values[0]),
      WalletSnapshot.fromJson(values[1]),
      account,
      Party.fromJson(values[2]),
      await store.read(account.id, id),
    );
  }
}
).hasMatch(amount));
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
  Future<List<AccountEvent>> activity() async => readAccountActivity(await _api.accountActivity());
  InvestorReadRepository(this._api);
  final InvestorApi _api;

  Future<List<ListingSummary>> listings() async =>
      readApprovedListingPage(await _api.listings()).$1;

  Future<ListingDetail> listing(String id) async =>
      _ownedListingDetail(id, await _api.listingDetail(id));

  // Bind the server projection to the route before displaying its terms or
  // loading any durable contribution intent for that listing.
  ListingDetail _ownedListingDetail(String id, Map<String, dynamic> json) {
    final detail = ListingDetail.fromJson(json);
    if (detail.listing.id.toLowerCase() != id.toLowerCase() ||
        detail.listing.id.trim().isEmpty ||
        detail.approvedVersionId.trim().isEmpty ||
        detail.ruleCode.trim().isEmpty || detail.ruleRevision < 1) {
      throw const FormatException('Invalid approved listing identity');
    }
    // The merged detail contract returns net raised capital and
    // greatest(target - raised, 0). Do not present contradictory limits.
    final target = BigInt.parse(detail.listing.fundingTargetCents);
    final raised = BigInt.parse(detail.raisedCents);
    final remaining = BigInt.parse(detail.remainingCents);
    final minimum = BigInt.parse(detail.listing.minimumInvestmentCents);
    final difference = target - raised;
    if (target <= BigInt.zero || minimum <= BigInt.zero || minimum > target ||
        raised < BigInt.zero ||
        remaining != (difference < BigInt.zero ? BigInt.zero : difference)) {
      throw const FormatException('Invalid approved listing funding amounts');
    }
    return detail;
  }

  Future<CurrentFundingAllocation> fundingAllocation(String id) async {
    final result = CurrentFundingAllocation.fromJson(await _api.funding(id));
    if (result.progress.id.toLowerCase() != id.toLowerCase()) {
      throw const FormatException('Funding allocation does not match requested listing');
    }
    return result;
  }

  Future<WalletSnapshot> wallet() async =>
      WalletSnapshot.fromJson(await _api.wallet());

  Future<WalletTransactions> transactions({
    int? limit, String? before, String? kind, String? direction, StatementPeriod? period,
  }) async => WalletTransactions.fromJson(await _api.walletTransactions(
    limit: limit, before: before, kind: kind, direction: direction,
    from: period?.from, through: period?.through,
  ));

  Future<PortfolioData> portfolio({int offset=0,String? snapshot}) async {
    final page = PortfolioData.fromJson(await _api.portfolio(offset:offset,snapshot:snapshot));
    if (offset == 0) page.verifyAccountPrefix();
    return page;
  }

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
      _ownedListingDetail(id, values[0]),
      WalletSnapshot.fromJson(values[1]),
      account,
      Party.fromJson(values[2]),
      await store.read(account.id, id),
    );
  }
}
