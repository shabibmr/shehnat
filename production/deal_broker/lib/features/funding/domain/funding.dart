typedef FundingJson = Map<String, dynamic>;

String fundingId(Object? value) {
  if (value is! String || !RegExp(r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$').hasMatch(value)) {
    throw const FormatException('Invalid identifier');
  }
  return value;
}

BigInt fundingCents(Object? value, {bool signed = false}) {
  if (value is! String || !(signed
      ? RegExp(r'^-?(0|[1-9][0-9]{0,17})$')
      : RegExp(r'^(0|[1-9][0-9]{0,17})$')).hasMatch(value)) {
    throw const FormatException('Invalid minor units');
  }
  return BigInt.parse(value);
}

String fundingMoney(BigInt value) {
  final n = value.abs(), h = BigInt.from(100);
  return '${value.isNegative ? '-' : ''}${n ~/ h}.${(n % h).toString().padLeft(2, '0')}';
}

final class FundingProgress {
  FundingProgress.fromJson(FundingJson j)
      : id = fundingId(j['id']), status = j['status'] as String,
        target = fundingCents(j['target_cents']),
        raised = fundingCents(j['raised_cents']),
        remaining = fundingCents(j['remaining_cents']),
        deposit = fundingCents(j['manager_deposit_cents']),
        waived = j['deposit_waived'] as bool,
        standIn = j['stand_in_cents'] == null ? null : fundingCents(j['stand_in_cents']) {
    final expected = target - raised;
    if (target <= BigInt.zero || remaining != (expected.isNegative ? BigInt.zero : expected) ||
        (waived && deposit != BigInt.zero) || (!waived && deposit <= BigInt.zero) ||
        deposit > target || (standIn!=null&&(!waived||standIn!>target))) {
      throw const FormatException('Inconsistent funding figures');
    }
  }
  final String id, status;
  final BigInt target, raised, remaining, deposit;
  final bool waived;
  final BigInt? standIn;
  bool get fullyRaised => remaining == BigInt.zero;
  // The backend owns activation and shipment readiness. Raised != released.
  double get progress => (raised >= target ? 10000 : (raised * BigInt.from(10000) ~/ target).toInt()) / 10000;
}

final class FundingWallet {
  FundingWallet.fromJson(FundingJson j)
      : balance = fundingCents(j['walletBalanceCents'], signed: true),
        restricted = j['withdrawalRestricted'] as bool,
        enabled = j['financialExecutionEnabled'] as bool {
    if (j['currency'] != 'USD') throw const FormatException('Unexpected currency');
  }
  final BigInt balance;
  final bool restricted, enabled;
}

final class FundingSnapshot {
  FundingSnapshot(this.progress, this.wallet, FundingJson lifecycle, FundingJson detail,
      {required this.loadedAt})
      : version = lifecycle['version'] as int,
        approvedVersionId = fundingId((detail['listing'] as Map)['approved_version_id']),
        deadline = _date(lifecycle['depositDeadline']) {
    final row = detail['listing'] as Map;
    if (version < 1 || lifecycle['id'] != progress.id || row['id'] != progress.id ||
        lifecycle['status'] != progress.status || row['status'] != progress.status ||
        row['version'] != version) { throw StateError('Listing changed during refresh'); }
  }
  static DateTime? _date(Object? value) {
    if (value == null) return null;
    if (value is! String || !RegExp(r'(Z|[+-][0-9]{2}:[0-9]{2})$').hasMatch(value)) {
      throw const FormatException('Invalid deadline');
    }
    return DateTime.parse(value).toUtc();
  }
  final FundingProgress progress;
  final FundingWallet? wallet;
  final int version;
  final String approvedVersionId;
  final DateTime? deadline;
  final DateTime loadedAt;
  bool overdue(DateTime now) => progress.status == 'approved' && deadline != null &&
      !deadline!.isAfter(now.toUtc());
  BigInt? get shortfall {
    if (wallet == null) return null;
    final difference = progress.deposit - wallet!.balance;
    return difference.isNegative ? BigInt.zero : difference;
  }
  bool canDeposit(DateTime now) => progress.status == 'approved' && !progress.waived &&
      progress.raised == BigInt.zero && progress.deposit > BigInt.zero && progress.deposit <= BigInt.from(9999999999) &&
      deadline != null && deadline!.isAfter(now.toUtc()) && wallet != null &&
      wallet!.enabled && !wallet!.restricted && wallet!.balance >= progress.deposit;
}

/// Must be persisted in a session/actor-scoped durable store before sending.
/// Do not create a new command after an ambiguous response.
final class DepositIntent {
  DepositIntent({required this.actorId, required this.listingId,
    required this.approvedVersionId, required this.version,
    required this.amountCents, required this.key}) {
    fundingId(actorId); fundingId(listingId); fundingId(approvedVersionId);
    if (version < 1 || !RegExp(r'^[1-9][0-9]{0,9}$').hasMatch(amountCents) ||
        !RegExp(r'^[A-Za-z0-9_.:-]{1,100}$').hasMatch(key)) {
      throw const FormatException('Invalid deposit intent');
    }
  }
  final String actorId, listingId, approvedVersionId, amountCents, key;
  final int version;
}

final class DepositReceipt {
  DepositReceipt.fromJson(FundingJson json)
      : contributionId = fundingId(json['contributionId']),
        journalId = fundingId(json['journalId']),
        replayed = json['replayed'] as bool;
  final String contributionId, journalId;
  final bool replayed;
}

bool sameDepositIntent(DepositIntent a,DepositIntent b)=>a.actorId==b.actorId&&a.listingId==b.listingId&&
  a.approvedVersionId==b.approvedVersionId&&a.version==b.version&&a.amountCents==b.amountCents&&a.key==b.key;
FundingJson encodeDeposit(DepositIntent i)=>{'actorId':i.actorId,'listingId':i.listingId,'approvedVersionId':i.approvedVersionId,
  'version':i.version,'amountCents':i.amountCents,'key':i.key};
DepositIntent decodeDeposit(FundingJson j)=>DepositIntent(actorId:j['actorId'] as String,listingId:j['listingId'] as String,
  approvedVersionId:j['approvedVersionId'] as String,version:j['version'] as int,amountCents:j['amountCents'] as String,key:j['key'] as String);
final class ConfirmedDeposit{
 const ConfirmedDeposit(this.intent,this.receipt);
 final DepositIntent intent;final DepositReceipt receipt;
}
