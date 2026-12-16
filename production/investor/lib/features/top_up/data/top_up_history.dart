import 'package:shehnat_investor/models/json_read.dart';

class TopUpRequest {
  TopUpRequest.fromJson(Map<String, dynamic> json)
    : id = reqString(json, 'id'),
      amountCents = reqCents(json, 'amount_cents'),
      currency = reqString(json, 'currency_code'),
      status = reqString(json, 'status'),
      createdAt = reqString(json, 'created_at'),
      expiresAt = optString(json, 'expires_at'),
      creditJournalId = optString(json, 'credit_journal_id'),
      reversalJournalId = optString(json, 'reversal_journal_id'),
      paymentReference = optString(json, 'payment_reference') {
    if (currency != 'USD' ||
        BigInt.parse(amountCents) <= BigInt.zero ||
        !const {
          'pending',
          'processing',
          'credited',
          'failed',
          'expired',
          'review',
          'reversed',
        }.contains(status) ||
        (paymentReference != null &&
            !RegExp(r'^SN[0-9A-F]{16}$').hasMatch(paymentReference!))) {
      throw const FormatException('Unexpected payment request');
    }
    if ((creditJournalId != null &&
            (!_journalId.hasMatch(creditJournalId!) ||
                !const {'credited', 'reversed'}.contains(status))) ||
        (reversalJournalId != null &&
            (!_journalId.hasMatch(reversalJournalId!) ||
                status != 'reversed' ||
                creditJournalId == null ||
                reversalJournalId!.toLowerCase() ==
                    creditJournalId!.toLowerCase()))) {
      throw const FormatException('Invalid payment ledger reference');
    }
  }
  final String id, amountCents, currency, status, createdAt;
  final String? expiresAt, creditJournalId, reversalJournalId, paymentReference;
  static final _journalId = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  );
  // Describes only the recorded server state, never provider finality or a credit command.
  String get statusExplanation {
    if (paymentReference != null && status == 'pending') {
      return 'Send the exact amount with reference $paymentReference from an account in your own name. Uploading proof does not credit the wallet.';
    }
    if (paymentReference != null && status == 'review') {
      return 'Proof is with staff. The wallet is not credited until a different person approves the transfer.';
    }
    return switch (status) {
      'pending' =>
        'Awaiting recorded payment confirmation. No payment is initiated here.',
      'processing' => 'Processing is recorded. Refresh to check for updates; do not send another payment based on this status.',
      'review' => 'Under review. A recorded request is not proof of payment.',
      'credited' =>
        creditJournalId == null
            ? 'Credit is recorded on the request. Check the posted wallet ledger independently.'
            : 'A posted credit journal is linked. Check the wallet ledger for your current balance; this is not proof of external payment.',
      'reversed' =>
        reversalJournalId == null
            ? 'A reversal is recorded, but no reversal journal is linked here. Check the wallet ledger and contact support if unexpected.'
            : 'A posted reversal journal is linked. Check the wallet ledger and contact support if unexpected.',
      'failed' => 'Failure is recorded. This screen cannot establish whether an external transfer occurred.',
      'expired' =>
        'Expiry is recorded. Do not infer that external funds were returned.',
      _ => throw StateError('Unknown payment request status'),
    };
  }
}

class FundingInstructions {
  FundingInstructions.fromJson(Map<String, dynamic> json)
    : beneficiaryName = reqString(json, 'beneficiaryName'),
      bankName = reqString(json, 'bankName'),
      accountNumber = reqString(json, 'accountNumber'),
      swiftCode = optString(json, 'swiftCode') {
    if (beneficiaryName.trim().isEmpty ||
        bankName.trim().isEmpty ||
        accountNumber.trim().isEmpty ||
        json.containsKey('accountRef') ||
        json.containsKey('account_ref')) {
      throw const FormatException('Invalid transfer instructions');
    }
  }
  final String beneficiaryName, bankName, accountNumber;
  final String? swiftCode;
}

class TopUpHistory {
  TopUpHistory.fromJson(Map<String, dynamic> json)
    : this._(
        reqItems(json, TopUpRequest.fromJson),
        reqBool(json, 'hasMore'),
        reqBool(json, 'initiationEnabled'),
        reqString(json, 'currency'),
        reqString(json, 'unavailableReason'),
        optString(json, 'nextCursor'),
        _instructions(json),
      );
  static FundingInstructions? _instructions(Map<String, dynamic> json) {
    if (!json.containsKey('instructions') || json['instructions'] == null) {
      return null;
    }
    return FundingInstructions.fromJson(asMap(json['instructions']));
  }

  TopUpHistory._(
    List<TopUpRequest> rows,
    this.hasMore,
    this.initiationEnabled,
    this.currency,
    this.unavailableReason,
    this.nextCursor,
    this.instructions,
  ) : items = List.unmodifiable(rows) {
    if (currency != 'USD' ||
        items.map((row) => row.id).toSet().length != items.length ||
        (nextCursor != null &&
            (!hasMore ||
                items.isEmpty ||
                items.last.id != nextCursor ||
                !_uuid.hasMatch(nextCursor!)))) {
      throw const FormatException('Invalid payment history');
    }
    final journals = <String>{};
    for (var i = 0; i < items.length; i++) {
      // The current contract links each manual credit/reversal to its own journal.
      // Do not display the same posted receipt under multiple request identities.
      for (final journal in [
        items[i].creditJournalId,
        items[i].reversalJournalId,
      ]) {
        if (journal != null && !journals.add(journal.toLowerCase())) {
          throw const FormatException('Duplicate payment ledger reference');
        }
      }
      if (DateTime.tryParse(items[i].createdAt) == null ||
          (i > 0 && !_isOlder(items[i], items[i - 1]))) {
        throw const FormatException('Invalid payment history ordering');
      }
    }
  }

  // PostgreSQL timestamptz preserves six fractional digits. On web,
  // DateTime may collapse distinct microseconds into the same millisecond.
  // Compare the fractional digits when parsed instants tie, then UUID.
  static final _fraction = RegExp(r'[.,](\d+)(?:[zZ]|[+-]\d{2}(?::?\d{2})?)?$');
  static int _micros(String value) {
    final digits = _fraction.firstMatch(value)?.group(1) ?? '';
    return int.parse(digits.padRight(6, '0').substring(0, 6));
  }

  static bool _isOlder(TopUpRequest row, TopUpRequest previous) {
    final time = DateTime.parse(row.createdAt);
    final priorTime = DateTime.parse(previous.createdAt);
    final comparison = time.compareTo(priorTime);
    if (comparison != 0) return comparison < 0;
    final fraction = _micros(row.createdAt)
        .compareTo(_micros(previous.createdAt));
    if (fraction != 0) return fraction < 0;
    return row.id.compareTo(previous.id) < 0;
  }

  static final _uuid = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  );
  final List<TopUpRequest> items;
  final bool hasMore, initiationEnabled;
  final String currency, unavailableReason;
  final String? nextCursor;
  final FundingInstructions? instructions;
  bool get canLoadMore => hasMore && nextCursor != null;

  TopUpHistory append(TopUpHistory page) {
    if (!canLoadMore ||
        page.currency != currency ||
        page.nextCursor == nextCursor) {
      throw const FormatException('Invalid payment history continuation');
    }
    final existing = items.map((row) => row.id).toSet();
    if (page.items.any((row) => existing.contains(row.id)) ||
        (page.hasMore && (page.items.isEmpty || page.nextCursor == null)) ||
        (page.items.isNotEmpty && !_isOlder(page.items.first, items.last))) {
      throw const FormatException(
        'Non-advancing payment history; refresh required',
      );
    }
    return TopUpHistory._(
      [...items, ...page.items],
      page.hasMore,
      page.initiationEnabled,
      page.currency,
      page.unavailableReason,
      page.nextCursor,
      page.instructions,
    );
  }
}
