import 'package:shehnat_investor/features/notifications/data/inbox.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/features/wallet_statement/domain/statement_period.dart';
import 'package:shehnat_investor/features/activity/domain/account_event.dart';
import 'package:shehnat_investor/features/activity/data/account_activity.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/api/support_reference.dart';
import 'package:shehnat_investor/models/json_read.dart';
import 'package:shehnat_investor/features/discovery/data/approved_listing_page.dart';
import 'package:shehnat_investor/features/discovery/data/discovery_repository.dart';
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
  InvestmentReview get review =>
      InvestmentReview(approvedVersionId, ruleCode, ruleRevision);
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
      dealAmountCents = optString(json, 'deal_amount_cents') == null
          ? null
          : reqCents(json, 'deal_amount_cents'),
      status = reqString(json, 'status'),
      contributedCents = reqCents(json, 'contributed_cents'),
      refundedCents = reqCents(json, 'refunded_cents'),
      count = reqInt(json, 'contribution_count'),
      stage = reqInt(json, 'stage'),
      lastContributionAt = reqString(json, 'last_contribution_at') {
    if (id.trim().isEmpty || (versionId != null && versionId!.trim().isEmpty) || count <= 0 ||
        BigInt.parse(contributedCents) <= BigInt.zero ||
        BigInt.parse(refundedCents) < BigInt.zero ||
        BigInt.parse(refundedCents) > BigInt.parse(contributedCents)) {
      throw const FormatException('Invalid portfolio holding');
    }
  }
  String get netContributedCents =>
      (BigInt.parse(contributedCents) - BigInt.parse(refundedCents)).toString();
  final String id,
      name,
      status,
      contributedCents,
      refundedCents,
      lastContributionAt;
  final int count, stage;
  final String? versionId;

  /// Total planned trade cost of the version held; null if not reported.
  final String? dealAmountCents;
  (String, String?) get key => (id, versionId);

  /// Every authoritative field. Pages of one holding must agree on all of them.
  Object get projection => (key, name, dealAmountCents, status, contributedCents,
      refundedCents, count, stage, lastContributionAt);
}

String? _readSnapshot(Map<String, dynamic> json) {
  final token = optString(json, 'snapshot');
  if (token != null && !RegExp(r'^[0-9a-f]{64}$').hasMatch(token)) {
    throw const FormatException('Invalid financial snapshot');
  }
  return token;
}

void _verifyPageSnapshot(String? expected, String? actual) {
  if (expected != actual) {
    throw ApiException(409, 'financial_snapshot_changed');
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
        BigInt.parse(counts.live) +
                BigInt.parse(counts.completed) +
                BigInt.parse(counts.other) !=
            BigInt.parse(holdingCount)) {
      throw const FormatException(
        'Portfolio status counts do not match the total',
      );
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
    : this._(
        reqItems(json, Holding.fromJson),
        reqBool(json, 'hasMore'),
        summary: json['summary'] == null
            ? null
            : PortfolioSummary.fromJson(asMap(json['summary'])),
        snapshot: _readSnapshot(json),
      );
  PortfolioData._(
    List<Holding> rows,
    this.hasMore, {
    int? offset,
    this.summary,
    this.snapshot,
  }) : items = List.unmodifiable(rows),
       nextOffset = offset ?? rows.length {
    if (items.map((row) => row.key).toSet().length != items.length) {
      throw ApiException(409, 'financial_snapshot_changed');
    }
  }
  final List<Holding> items;
  final bool hasMore;
  final int nextOffset;
  final PortfolioSummary? summary;
  final String? snapshot;
  String get loadedContributedCents => items
      .fold(BigInt.zero, (sum, row) => sum + BigInt.parse(row.contributedCents))
      .toString();
  String get loadedRefundedCents => items
      .fold(BigInt.zero, (sum, row) => sum + BigInt.parse(row.refundedCents))
      .toString();

  // The server summary and page share a statement snapshot. Validate the
  // observed subset, and require exact equality once all pages are loaded.
  void validatePage({required int offset}) {
    if (offset < 0 || (hasMore && items.isEmpty)) {
      throw ApiException(409, 'financial_snapshot_changed');
    }
    final total = summary;
    if (snapshot != null && total == null) {
      throw const FormatException('Missing portfolio snapshot summary');
    }
    if (total == null) return;
    final end = BigInt.from(offset) + BigInt.from(items.length);
    final count = BigInt.parse(total.holdingCount);
    if (end > count || hasMore != (end < count)) {
      throw ApiException(409, 'financial_snapshot_changed');
    }
    _validateTotals(complete: offset == 0 && !hasMore);
  }

  void _validateTotals({required bool complete}) {
    final total = summary;
    if (total == null) return;
    void check(BigInt observed, String declared) {
      final expected = BigInt.parse(declared);
      if (observed > expected || (complete && observed != expected)) {
        throw ApiException(409, 'financial_snapshot_changed');
      }
    }

    check(BigInt.from(items.length), total.holdingCount);
    check(BigInt.parse(loadedContributedCents), total.contributedCents);
    check(BigInt.parse(loadedRefundedCents), total.refundedCents);
    final counts = total.statusCounts;
    if (counts != null) {
      final live = items.where((row) => row.status == 'live').length;
      final completed = items.where((row) => row.status == 'completed').length;
      check(BigInt.from(live), counts.live);
      check(BigInt.from(completed), counts.completed);
      check(BigInt.from(items.length - live - completed), counts.other);
    }
  }

  PortfolioData append(PortfolioData page) {
    _verifyPageSnapshot(snapshot, page.snapshot);
    if (summary?.key != page.summary?.key) {
      throw ApiException(409, 'financial_snapshot_changed');
    }
    final combined = [...items, ...page.items];
    if (!hasMore ||
        page.items.isEmpty ||
        combined.map((row) => row.key).toSet().length != combined.length) {
      throw ApiException(409, 'financial_snapshot_changed');
    }
    final merged = PortfolioData._(
      combined,
      page.hasMore,
      offset: nextOffset + page.items.length,
      summary: summary,
      snapshot: snapshot,
    );
    merged.validatePage(offset: 0);
    return merged;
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
    : this._(
        Holding.fromJson(json),
        reqItems({'items': json['contributions']}, ContributionRecord.fromJson),
        reqBool(json, 'hasMore'),
        snapshot: _readSnapshot(json),
      );
  HoldingData._(
    this.holding,
    List<ContributionRecord> rows,
    this.hasMore, {
    int? offset,
    this.snapshot,
  }) : contributions = List.unmodifiable(rows),
       nextOffset = offset ?? rows.length;
  final Holding holding;
  final List<ContributionRecord> contributions;
  final bool hasMore;
  final int nextOffset;
  final String? snapshot;
  HoldingData append(HoldingData page) {
    if (page.holding.key != holding.key) {
      throw ApiException(409, 'portfolio_version_conflict');
    }
    _verifyPageSnapshot(snapshot, page.snapshot);
    if (holding.projection != page.holding.projection) {
      throw ApiException(409, 'financial_snapshot_changed');
    }
    final combined = [...contributions, ...page.contributions];
    if (!hasMore ||
        page.contributions.isEmpty ||
        combined.map((row) => row.id).toSet().length != combined.length) {
      throw ApiException(409, 'financial_snapshot_changed');
    }
    return HoldingData._(
      page.holding,
      combined,
      page.hasMore,
      offset: nextOffset + page.contributions.length,
      snapshot: snapshot,
    );
  }
}

class ShipmentMilestone {
  ShipmentMilestone.fromJson(Map<String, dynamic> json)
    : stage = reqInt(json, 'stage'),
      recordedAt = reqString(json, 'recordedAt');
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
      if (closed ||
          expectedSaleCents != null ||
          invoiceAmountCents != null ||
          receivedCents != null ||
          approvedShortfallCents != null ||
          outstandingCents != null) {
        throw const FormatException('Invalid awaiting-sale collection');
      }
    } else if (status == 'written_off') {
      if (!closed ||
          receivedCents != '0' ||
          expectedSaleCents != null ||
          invoiceAmountCents != null ||
          approvedShortfallCents != null ||
          outstandingCents != null) {
        throw const FormatException('Invalid write-off collection');
      }
    } else {
      // Confirmed original sales return all five monetary fields. Never fill in
      // a missing value with zero, or infer closure from the status label.
      if (expectedSaleCents == null ||
          invoiceAmountCents == null ||
          receivedCents == null ||
          approvedShortfallCents == null ||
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
          (status == 'fully_paid' &&
              (received != invoice || shortfall != BigInt.zero)) ||
          (status == 'closed_with_shortfall' && shortfall == BigInt.zero)) {
        throw const FormatException('Inconsistent collection projection');
      }
    }
  }

  static final labels = <String, String>{
    'awaiting_sale': InvestorStrings().awaitingConfirmedSale,
    'awaiting_payment': InvestorStrings().awaitingPayment,
    'partially_paid': InvestorStrings().partiallyCollected,
    'fully_paid': InvestorStrings().fullyPaid,
    'shortfall_under_review': InvestorStrings().shortfallUnderReview,
    'closed_with_shortfall': InvestorStrings().approvedShortfallRecorded,
    'written_off': const InvestorStrings().writtenOff,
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
  final String? expectedSaleCents,
      invoiceAmountCents,
      receivedCents,
      approvedShortfallCents,
      outstandingCents;
  String get label => labels[status]!;
}

class ShipmentProgress {
  ShipmentProgress.fromJson(Map<String, dynamic> json)
    : number = reqInt(json, 'number'),
      name = reqString(json, 'name'),
      plannedStartDays = reqInt(json, 'plannedStartDays'),
      stage = reqInt(json, 'stage'),
      collection = json['collection'] == null
          ? null
          : ShipmentCollection.fromJson(asMap(json['collection'])),
      milestones = List.unmodifiable(
        reqItems({'items': json['milestones']}, ShipmentMilestone.fromJson),
      );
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
    if (originalCycleDays < 0 ||
        effectiveCycleDays < 0 ||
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
      versionId = optString(json, 'listingVersionId'),
      stage = reqInt(json, 'stage'),
      expectedCostCents = reqCents(json, 'expectedCostCents'),
      expectedSaleCents = reqCents(json, 'expectedSaleCents'),
      paidExpenseCents = reqCents(json, 'paidExpenseCents'),
      receivedSaleCents = reqCents(json, 'receivedSaleCents'),
      originalCycleDays = _optionalCycleDays(json, 'originalCycleDays'),
      effectiveCycleDays = _optionalCycleDays(json, 'effectiveCycleDays'),
      schedule = json['schedule'] == null
          ? null
          : ListingSchedule.fromJson(asMap(json['schedule'])),
      shipments = List.unmodifiable(
        reqItems({'items': json['shipments']}, ShipmentProgress.fromJson),
      ) {
    final current = schedule;
    if (current != null &&
        ((originalCycleDays != null &&
                originalCycleDays != current.originalCycleDays) ||
            (effectiveCycleDays != null &&
                effectiveCycleDays != current.effectiveCycleDays))) {
      throw const FormatException('Inconsistent shipment cycle');
    }
  }
  final String listingId,
      expectedCostCents,
      expectedSaleCents,
      paidExpenseCents,
      receivedSaleCents;
  /// Expected sale minus expected cost. The progress API records expected cost as the funding target.
  String get expectedMarginCents =>
      (BigInt.parse(expectedSaleCents) - BigInt.parse(expectedCostCents)).toString();
  /// Approved planned cost for this exact listing/holding revision.
  String get dealAmountCents => expectedCostCents;

  final String? versionId;
  final int stage;
  final int? originalCycleDays, effectiveCycleDays;
  final ListingSchedule? schedule;
  final List<ShipmentProgress> shipments;
}

class ShipmentItemQuantity {
  ShipmentItemQuantity.fromJson(Map<String, dynamic> json)
    : quantity = reqDecimal(json, 'quantity'),
      unit = reqString(json, 'unit');
  /// Exactly as recorded. Units differ between items, so these are never summed.
  final String quantity, unit;
}

class ShipmentQuantity {
  ShipmentQuantity.fromJson(Map<String, dynamic> json)
    : number = reqInt(json, 'number'),
      items = List.unmodifiable(
        reqItems(json, ShipmentItemQuantity.fromJson),
      );
  final int number;
  final List<ShipmentItemQuantity> items;
}

class ListingQuantities {
  ListingQuantities.fromJson(Map<String, dynamic> json)
    : listingId = reqString(json, 'listingId'),
      versionId = reqString(json, 'listingVersionId'),
      shipments = List.unmodifiable(
        reqItems({'items': json['shipments']}, ShipmentQuantity.fromJson),
      );
  final String listingId, versionId;
  final List<ShipmentQuantity> shipments;
}

/// A card's listing; without a version it means the current approved one.
typedef QuantityPair = ({String listingId, String? versionId});

class QuantitySummary {
  QuantitySummary.fromJson(Map<String, dynamic> json)
    : listingId = reqString(json, 'listingId'),
      versionId = reqString(json, 'listingVersionId'),
      lines = List.unmodifiable(
        reqItems({'items': json['lines']}, ShipmentItemQuantity.fromJson),
      ),
      moreLines = reqInt(json, 'moreLines');
  final String listingId, versionId;
  final List<ShipmentItemQuantity> lines;
  final int moreLines;
}

class PostedReturn {
  PostedReturn.fromJson(Map<String, dynamic> json)
    : id = reqString(json, 'allocation_id'),
      listingId = reqString(json, 'listing_id'),
      versionId = optString(json, 'listing_version_id'),
      contributionId = reqString(json, 'contribution_id'),
      capitalCents = reqCents(json, 'capital_cents'),
      profitLossCents = reqCents(json, 'profit_loss_cents'),
      payoutCents = reqCents(json, 'payout_cents'),
      postedAt = reqString(json, 'posted_at') {
    final capital = BigInt.parse(capitalCents),
        payout = BigInt.parse(payoutCents);
    if (capital <= BigInt.zero ||
        payout < BigInt.zero ||
        capital + BigInt.parse(profitLossCents) != payout) {
      throw const FormatException('Posted allocation does not reconcile');
    }
  }
  final String id,
      listingId,
      contributionId,
      capitalCents,
      profitLossCents,
      payoutCents,
      postedAt;
  final String? versionId;

  /// A posted allocation is immutable, so a repeated row must match exactly.
  Object get projection => (id, listingId, versionId, contributionId,
      capitalCents, profitLossCents, payoutCents, postedAt);
}

class PostedReturns {
  PostedReturns.fromJson(Map<String, dynamic> json)
    : this._(
        reqItems(json, PostedReturn.fromJson),
        reqBool(json, 'hasMore'),
        snapshot: _readSnapshot(json),
      );
  PostedReturns._(
    List<PostedReturn> rows,
    this.hasMore, {
    int? offset,
    this.snapshot,
  }) : items = List.unmodifiable(rows),
       nextOffset = offset ?? rows.length {
    if ((snapshot != null && hasMore && rows.isEmpty) ||
        rows.map((row) => row.id).toSet().length != rows.length) {
      throw const FormatException('Invalid posted returns page');
    }
  }
  final List<PostedReturn> items;
  final bool hasMore;
  final int nextOffset;
  final String? snapshot;

  bool get isCompleteSnapshot => snapshot != null && !hasMore;

  // These are sums of loaded, validated settlement allocations only.
  String get loadedCapitalCents => _sum((row) => row.capitalCents);
  String get loadedProfitLossCents => _sum((row) => row.profitLossCents);
  String get loadedPayoutCents => _sum((row) => row.payoutCents);

  /// Realized posted profit and loss grouped by UTC month. Loaded rows only.
  List<({String month, String profitLossCents})> get loadedProfitByMonth {
    final totals = <String, BigInt>{};
    for (final row in items) {
      final posted = DateTime.parse(row.postedAt).toUtc();
      final month = '${posted.year.toString().padLeft(4, '0')}-${posted.month.toString().padLeft(2, '0')}';
      totals[month] = (totals[month] ?? BigInt.zero) + BigInt.parse(row.profitLossCents);
    }
    final months = totals.keys.toList()..sort();
    return [
      for (final month in months)
        (month: month, profitLossCents: totals[month]!.toString()),
    ];
  }

  String _sum(String Function(PostedReturn) amount) => items
      .fold(BigInt.zero, (sum, row) => sum + BigInt.parse(amount(row)))
      .toString();

  PostedReturns append(PostedReturns page) {
    _verifyPageSnapshot(snapshot, page.snapshot);
    if (snapshot != null) {
      final ids = items.map((row) => row.id).toSet();
      if (page.items.isEmpty || page.items.any((row) => !ids.add(row.id))) {
        throw ApiException(409, 'financial_snapshot_changed');
      }
    }
    final merged = {for (final row in items) row.id: row};
    for (final row in page.items) {
      final prior = merged[row.id];
      if (prior != null && prior.projection != row.projection) {
        throw ApiException(409, 'financial_snapshot_changed');
      }
      merged[row.id] = row;
    }
    return PostedReturns._(
      merged.values.toList(),
      page.hasMore && page.items.isNotEmpty,
      offset: nextOffset + page.items.length,
      snapshot: snapshot,
    );
  }
}

/// Account totals from posted allocations. A missing or broken identity fails closed.
class PostedReturnsSummary {
  PostedReturnsSummary.fromJson(Map<String, dynamic> json)
    : allocationCount = _count(json['allocationCount']),
      capitalCents = reqCents(json, 'capitalCents'),
      profitLossCents = reqCents(json, 'profitLossCents'),
      payoutCents = reqCents(json, 'payoutCents'),
      snapshot =
          _readSnapshot(json) ??
          (throw const FormatException('Invalid posted returns summary')) {
    final count = BigInt.parse(allocationCount);
    final capital = BigInt.parse(capitalCents);
    final profit = BigInt.parse(profitLossCents);
    final payout = BigInt.parse(payoutCents);
    if (capital < BigInt.zero ||
        payout < BigInt.zero ||
        capital + profit != payout ||
        (count == BigInt.zero &&
            (capital != BigInt.zero || profit != BigInt.zero)) ||
        (count > BigInt.zero && capital < count)) {
      throw const FormatException('Invalid posted returns summary');
    }
  }

  static String _count(Object? value) {
    if (value is! String || !RegExp(r'^(?:0|[1-9][0-9]*)$').hasMatch(value)) {
      throw const FormatException('Invalid posted returns summary');
    }
    return value;
  }

  final String allocationCount,
      capitalCents,
      profitLossCents,
      payoutCents,
      snapshot;
}

/// How a loaded history page relates to the posted account statement.
enum PostedStatementAgreement { matches, partial, conflict }

PostedStatementAgreement postedStatementAgreement(
  PostedReturnsSummary summary,
  PostedReturns page,
) {
  if (page.snapshot == null) return PostedStatementAgreement.partial;
  if (page.snapshot != summary.snapshot) {
    return PostedStatementAgreement.conflict;
  }
  if (!page.isCompleteSnapshot) return PostedStatementAgreement.partial;
  if (BigInt.from(page.items.length) != BigInt.parse(summary.allocationCount) ||
      page.loadedCapitalCents != summary.capitalCents ||
      page.loadedProfitLossCents != summary.profitLossCents ||
      page.loadedPayoutCents != summary.payoutCents) {
    return PostedStatementAgreement.conflict;
  }
  return PostedStatementAgreement.matches;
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
          RegExp(r'^(0|[1-9][0-9]*)$').hasMatch(amount));
  bool get eligible =>
      account.accountType == 'customer' &&
      account.partyId == party.id &&
      account.permissions.contains('investment.create') &&
      party.status == 'active' &&
      party.kycStatus == 'approved';
}

String participationError(Object error) {
  if (error is ApiException) {
    final message = switch (error.code) {
      'authentication_required' ||
      'invalid_token' => const InvestorStrings().yourSessionHasExpiredSign,
      'investor_required' || 'forbidden' || 'customer_required' => const InvestorStrings().anApprovedInvestorAccountIs,
      'not_found' => const InvestorStrings().thisListingIsUnavailableOr,
      'portfolio_version_conflict' => const InvestorStrings().selectAnExactHoldingRevision,
      'financial_snapshot_changed' => const InvestorStrings().financialRecordsChangedWhileLoading,
      'wallet_not_provisioned' => const InvestorStrings().yourWalletIsNotAvailable,
      'financial_execution_disabled' =>
        const InvestorStrings().participationUnavailableNoConfirmation,
      'investment_review_changed' => const InvestorStrings().theApprovedTermsChangedRefresh,
      'investment_review_required' => const InvestorStrings().thisOlderRequestHasNo,
      'idempotency_conflict' => const InvestorStrings().theSavedRequestDoesNot,
      'funding_rejected' => const InvestorStrings().theContributionCouldNotBe,
      'rate_limited' => const InvestorStrings().tooManyRequestsWaitA,
      _ => const InvestorStrings().weCouldNotConfirmThe,
    };
    return message + safeSupportReference(error);
  }
  return const InvestorStrings().weCouldNotLoadOr;
}

// Typed read boundary; no financial mutation is exposed here.
final class InvestorReadRepository {
  Future<List<AccountEvent>> activity() async =>
      readAccountActivity(await _api.accountActivity());
  InvestorReadRepository(this._api);
  final InvestorApi _api;

  Future<String> unreadNotifications() async =>
      InboxPage.fromJson(await _api.notifications()).unreadCount;

  Future<DiscoveryOptions> listingOptions() =>
      DiscoveryRepository(_api).loadOptions();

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
    int? limit,
    String? before,
    String? kind,
    String? direction,
    StatementPeriod? period,
  }) async => WalletTransactions.fromJson(
    await _api.walletTransactions(
      limit: limit,
      before: before,
      kind: kind,
      direction: direction,
      from: period?.from,
      through: period?.through,
    ),
  );

  Future<PortfolioData> portfolio({int offset = 0, String? snapshot}) async {
    final json = await _api.portfolio(offset: offset, snapshot: snapshot);
    try {
      final page = PortfolioData.fromJson(json);
      if (snapshot != null) _verifyPageSnapshot(snapshot, page.snapshot);
      page.validatePage(offset: offset);
      return page;
    } on FormatException {
      // A malformed continuation must not retain potentially stale holdings.
      if (offset > 0) throw ApiException(409, 'financial_snapshot_changed');
      rethrow;
    }
  }

  Future<HoldingData> holding(
    String id, {
    int offset = 0,
    String? versionId,
    String? snapshot,
  }) async {
    final result = HoldingData.fromJson(
      await _api.holding(
        id,
        offset: offset,
        versionId: versionId,
        snapshot: snapshot,
      ),
    );
    if (result.holding.id != id ||
        (versionId != null && result.holding.versionId != versionId)) {
      throw ApiException(409, 'portfolio_version_conflict');
    }
    return result;
  }

  Future<ListingProgress> progress(String id, {String? versionId}) async {
    final result = ListingProgress.fromJson(
      await _api.progress(id, versionId: versionId),
    );
    if (result.listingId != id ||
        (versionId != null && result.versionId != versionId)) {
      throw ApiException(409, 'portfolio_version_conflict');
    }
    return result;
  }

  Future<ListingQuantities> quantities(String id, {String? versionId}) async {
    final result = ListingQuantities.fromJson(
      await _api.quantities(id, versionId: versionId),
    );
    if (result.listingId != id ||
        (versionId != null && result.versionId != versionId)) {
      throw ApiException(409, 'portfolio_version_conflict');
    }
    return result;
  }

  /// A pair the server left out has no entry.
  Future<Map<QuantityPair, QuantitySummary>> quantitySummaries(
    List<QuantityPair> pairs,
  ) async {
    final answers = reqItems(
      await _api.quantitySummaries(pairs),
      QuantitySummary.fromJson,
    );
    return {
      for (final pair in pairs)
        for (final answer in answers)
          if (answer.listingId == pair.listingId &&
              (pair.versionId == null || answer.versionId == pair.versionId))
            pair: answer,
    };
  }

  Future<PostedReturns> postedReturns({
    int offset = 0,
    String? snapshot,
  }) async => PostedReturns.fromJson(
    await _api.postedReturns(offset: offset, snapshot: snapshot),
  );

  Future<PostedReturnsSummary> postedReturnsSummary({String? snapshot}) async {
    final summary = PostedReturnsSummary.fromJson(
      await _api.postedReturnsSummary(snapshot: snapshot),
    );
    if (snapshot != null && summary.snapshot != snapshot) {
      throw ApiException(409, 'financial_snapshot_changed');
    }
    return summary;
  }

  Future<ParticipationContext> participation(
    String id,
    PendingStore store,
  ) async {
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
