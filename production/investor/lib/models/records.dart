import 'package:shehnat_investor/features/wallet_statement/domain/statement_totals.dart';
import 'package:shehnat_investor/features/wallet_statement/data/statement_totals_reader.dart';
import 'package:shehnat_investor/models/json_read.dart';

/// `GET /api/v1/me`. Account state and KYC state stay on [Party].
class Account {
  const Account({
    required this.id,
    required this.accountType,
    required this.partyId,
    required this.permissions,
  });

  factory Account.fromJson(Map<String, dynamic> json) {
    return Account(
      id: reqString(json, 'id'),
      accountType: reqString(json, 'accountType'),
      partyId: optString(json, 'partyId'),
      permissions: reqStringList(json, 'permissions'),
    );
  }

  final String id;
  final String accountType;
  final String? partyId;
  final List<String> permissions;
}

/// `GET /api/v1/me/party`. `status` and `kycStatus` are separate.
class Party {
  const Party({
    required this.id,
    required this.firstName,
    required this.lastName,
    required this.displayName,
    required this.preferredLanguage,
    required this.status,
    required this.kycStatus,
    required this.version,
    this.equityEligible = false,
  });

  factory Party.fromJson(Map<String, dynamic> json) {
    return Party(
      id: reqString(json, 'id'),
      firstName: optString(json, 'first_name'),
      lastName: optString(json, 'last_name'),
      displayName: reqString(json, 'display_name'),
      preferredLanguage: optString(json, 'preferred_language'),
      status: reqString(json, 'status'),
      kycStatus: reqString(json, 'kyc_status'),
      version: reqInt(json, 'version'),
      equityEligible: json['equity_eligible'] == true,
    );
  }

  final String id;
  final String? firstName;
  final String? lastName;
  final String displayName;
  final String? preferredLanguage;
  final String status;
  final String kycStatus;
  final bool equityEligible;
  final int version;
}

class KycApplication {
  const KycApplication({
    required this.id,
    required this.applicationType,
    required this.status,
    required this.currentRevision,
    required this.version,
    this.decisionReason,
  });

  factory KycApplication.fromJson(Map<String, dynamic> json) {
    return KycApplication(
      id: reqString(json, 'id'),
      applicationType: reqString(json, 'application_type'),
      status: reqString(json, 'status'),
      currentRevision: reqInt(json, 'current_revision'),
      version: reqInt(json, 'version'),
      decisionReason: json['decision_reason'] as String?,
    );
  }

  static List<KycApplication> listFromJson(Map<String, dynamic> json) {
    return reqItems(json, KycApplication.fromJson);
  }

  final String id;
  final String applicationType;
  final String status;
  final int currentRevision;
  final int version;
  final String? decisionReason;
  bool get canSubmit => status == 'draft' || status == 'returned';
  bool get requiresOwnerReopen => status == 'rejected';
}

class PartyDocument {
  const PartyDocument({
    required this.id,
    required this.documentType,
    required this.status,
    required this.createdAt,
  });

  factory PartyDocument.fromJson(Map<String, dynamic> json) {
    return PartyDocument(
      id: reqString(json, 'id'),
      documentType: reqString(json, 'document_type'),
      status: reqString(json, 'status'),
      createdAt: reqString(json, 'created_at'),
    );
  }

  static List<PartyDocument> listFromJson(Map<String, dynamic> json) {
    return reqItems(json, PartyDocument.fromJson);
  }

  final String id;
  final String documentType;
  final String status;
  final String createdAt;
}

/// Only anonymous approved terms; no counterparty identity fields.
class ShareholderDisclosure {
  const ShareholderDisclosure({
    this.isShareholderListing = false,
    this.depositWaived = false,
    this.standInCents,
    this.standInBps,
    this.shareholderShareBps,
    this.reserveShareBps,
  });

  factory ShareholderDisclosure.fromJson(Map<String, dynamic> json) {
    final shareholder = json.containsKey('shareholder_listing')
        ? reqBool(json, 'shareholder_listing') : false;
    final waived = json.containsKey('deposit_waived')
        ? reqBool(json, 'deposit_waived') : false;
    final amount = json['stand_in_cents'] == null
        ? null : reqCents(json, 'stand_in_cents');
    int? readBps(String key) {
      if (json[key] == null) return null;
      final value = reqInt(json, key);
      if (value < 0 || value > 10000) {
        throw FormatException('invalid basis points', key);
      }
      return value;
    }
    final stand = readBps('stand_in_bps');
    final share = readBps('shareholder_share_bps');
    final reserve = readBps('reserve_share_bps');
    if ((!shareholder && (waived || share != null || reserve != null)) ||
        (shareholder && (share == null || reserve == null ||
            share + reserve != 10000)) ||
        (waived && (amount == null || BigInt.parse(amount) <= BigInt.zero ||
            stand == null || stand == 0)) ||
        (!waived && (amount != null || stand != null))) {
      throw const FormatException('inconsistent shareholder disclosure');
    }
    return ShareholderDisclosure(
      isShareholderListing: shareholder,
      depositWaived: waived,
      standInCents: amount,
      standInBps: stand,
      shareholderShareBps: share,
      reserveShareBps: reserve,
    );
  }

  final bool isShareholderListing, depositWaived;
  final String? standInCents;
  final int? standInBps, shareholderShareBps, reserveShareBps;
}

class ListingSummary {
  const ListingSummary({
    required this.id,
    required this.name,
    required this.categoryId,
    required this.originCountryId,
    required this.destinationCountryId,
    required this.fundingTargetCents,
    required this.expectedSaleCents,
    required this.minimumInvestmentCents,
    required this.managerCapitalPct,
    required this.investorProfitPct,
    required this.cycleDays,
    required this.stage,
    this.tradeStart,
    this.estimatedStageDates = const {},
    this.shareholder = const ShareholderDisclosure(),
  });

  factory ListingSummary.fromJson(Map<String, dynamic> json) {
    return ListingSummary(
      id: reqString(json, 'id'),
      name: reqString(json, 'name'),
      categoryId: reqString(json, 'category_id'),
      originCountryId: reqString(json, 'origin_country_id'),
      destinationCountryId: reqString(json, 'destination_country_id'),
      fundingTargetCents: reqCents(json, 'funding_target_cents'),
      expectedSaleCents: reqCents(json, 'expected_sale_cents'),
      minimumInvestmentCents: reqCents(json, 'minimum_investment_cents'),
      managerCapitalPct: reqDecimal(json, 'manager_capital_pct'),
      investorProfitPct: reqDecimal(json, 'investor_profit_pct'),
      cycleDays: reqInt(json, 'cycle_days'),
      stage: reqInt(json, 'stage'),
      tradeStart: switch (optString(json, 'trade_start_date')) {
        final date? => DateTime.parse('${date}T00:00:00Z'),
        null => null,
      },
      estimatedStageDates: _parseEstimatedStageDates(
        json['estimated_stage_dates'],
      ),
      shareholder: ShareholderDisclosure.fromJson(json),
    );
  }

  static Map<int, DateTime> _parseEstimatedStageDates(Object? raw) {
    if (raw == null) return const {};
    if (raw is! Map) {
      throw const FormatException('Invalid estimated_stage_dates');
    }
    final result = <int, DateTime>{};
    for (final entry in raw.entries) {
      final stage = int.tryParse(entry.key.toString());
      final value = entry.value;
      if (stage == null || stage < 0 || stage > 6 || value is! String) {
        throw const FormatException('Invalid estimated_stage_dates entry');
      }
      final match = RegExp(r'^(\d{4}-\d{2}-\d{2})$').firstMatch(value);
      if (match == null) {
        throw const FormatException('Invalid estimated_stage_dates date');
      }
      result[stage] = DateTime.parse('${match.group(1)!}T00:00:00Z');
    }
    return Map.unmodifiable(result);
  }

  static List<ListingSummary> listFromJson(Map<String, dynamic> json) {
    return reqItems(json, ListingSummary.fromJson);
  }

  final String id;
  final String name;
  final String categoryId;
  final String originCountryId;
  final String destinationCountryId;
  final String fundingTargetCents;

  /// Owner-approved total planned trade cost: goods plus planned Step costs.
  /// The server funding target already represents this exact amount.
  String get dealAmountCents => fundingTargetCents;
  final String expectedSaleCents;
  final String minimumInvestmentCents;
  final String managerCapitalPct;
  final String investorProfitPct;
  final int cycleDays;
  final int stage;

  /// The calendar day the Deal Broker expects trading to start, if given.
  final DateTime? tradeStart;

  /// Optional Deal Broker–specified estimated calendar date per stage (0–6).
  final Map<int, DateTime> estimatedStageDates;
  final ShareholderDisclosure shareholder;

  /// Whole days left until [tradeStart]; null without one or once it passed.
  int? daysToStart(DateTime now) {
    final days = tradeStart
        ?.difference(DateTime.utc(now.year, now.month, now.day))
        .inDays;
    return days == null || days < 0 ? null : days;
  }
}

class FundingProgress {
  const FundingProgress({
    required this.id,
    required this.status,
    required this.targetCents,
    required this.raisedCents,
    required this.remainingCents,
    required this.managerDepositCents,
  });

  factory FundingProgress.fromJson(Map<String, dynamic> json) {
    return FundingProgress(
      id: reqString(json, 'id'),
      status: reqString(json, 'status'),
      targetCents: reqCents(json, 'target_cents'),
      raisedCents: reqCents(json, 'raised_cents'),
      remainingCents: reqCents(json, 'remaining_cents'),
      managerDepositCents: reqCents(json, 'manager_deposit_cents'),
    );
  }

  final String id;
  final String status;
  final String targetCents;
  final String raisedCents;
  final String remainingCents;
  final String managerDepositCents;
}

class WalletSnapshot {
  const WalletSnapshot({
    required this.currency,
    required this.walletBalanceCents,
    required this.withdrawalHoldCents,
    required this.complianceHoldCents,
    required this.withdrawalRestricted,
    required this.financialExecutionEnabled,
  });

  factory WalletSnapshot.fromJson(Map<String, dynamic> json) {
    final currency = reqString(json, 'currency');
    final wallet = reqCents(json, 'walletBalanceCents');
    final withdrawal = reqCents(json, 'withdrawalHoldCents');
    final compliance = reqCents(json, 'complianceHoldCents');
    // Migration 004 restricts these accounts to USD and forbids negative
    // balances. Never display or use a contradictory financial projection.
    if (currency != 'USD' ||
        [wallet, withdrawal, compliance].any((v) => BigInt.parse(v) < BigInt.zero)) {
      throw const FormatException('Invalid wallet balance projection');
    }
    return WalletSnapshot(
      currency: currency,
      walletBalanceCents: wallet,
      withdrawalHoldCents: withdrawal,
      complianceHoldCents: compliance,
      withdrawalRestricted: reqBool(json, 'withdrawalRestricted'),
      financialExecutionEnabled: reqBool(json, 'financialExecutionEnabled'),
    );
  }

  final String currency;
  final String walletBalanceCents;
  final String withdrawalHoldCents;
  final String complianceHoldCents;
  final bool withdrawalRestricted;
  final bool financialExecutionEnabled;
}

class WalletTransaction {
  const WalletTransaction({
    required this.id,
    required this.kind,
    required this.postedAt,
    required this.amountCents,
    required this.accountKind,
  });

  factory WalletTransaction.fromJson(Map<String, dynamic> json) {
    return WalletTransaction(
      id: reqString(json, 'id'),
      kind: reqString(json, 'kind'),
      postedAt: reqString(json, 'posted_at'),
      amountCents: reqCents(json, 'amount_cents'),
      accountKind: reqString(json, 'account_kind'),
    );
  }

  final String id;
  final String kind;
  final String postedAt;
  final String amountCents;
  final String accountKind;
}

class WalletTransactions {
  const WalletTransactions({required this.items, required this.nextCursor, this.totals});
  final StatementTotals? totals;

  factory WalletTransactions.fromJson(Map<String, dynamic> json) {
    final cursor = json.containsKey('nextCursor') ? json['nextCursor'] : null;
    if (cursor != null && cursor is! String) {
      throw FormatException('expected string', 'nextCursor');
    }
    return WalletTransactions(
      items: reqItems(json, WalletTransaction.fromJson),
      totals: json.containsKey('summary') ? readStatementTotals(asMap(json['summary'])) : null,
      nextCursor: cursor as String?,
    );
  }

  final List<WalletTransaction> items;
  final String? nextCursor;
}
