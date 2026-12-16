import 'package:shehnat_investor/models/json_read.dart';

final _uuid = RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$');
final _date = RegExp(r'^[0-9]{4}-[0-9]{2}-[0-9]{2}$');
const _kinds = {'opening_balance', 'contribution', 'withdrawal', 'adjustment'};
final _maxCents = BigInt.parse('9223372036854775807');

String _id(String value) {
  if (!_uuid.hasMatch(value)) throw const FormatException('Invalid capital UUID');
  return value;
}

/// One owner-recorded capital entry. Records only; never a ledger posting.
class EquityCapitalEntry {
  EquityCapitalEntry.fromJson(Map<String, dynamic> json)
      : id = _id(reqString(json, 'id')),
        kind = reqString(json, 'entry_kind'),
        amountCents = reqCents(json, 'amount_cents'),
        effectiveDate = reqString(json, 'effective_date'),
        recordedAt = reqString(json, 'recorded_at') {
    final amount = BigInt.parse(amountCents);
    final positive = kind == 'opening_balance' || kind == 'contribution';
    if (!_kinds.contains(kind) ||
        amount == BigInt.zero ||
        amount.abs() > _maxCents ||
        (positive && amount < BigInt.zero) ||
        (kind == 'withdrawal' && amount > BigInt.zero) ||
        !_date.hasMatch(effectiveDate) ||
        DateTime.tryParse(effectiveDate) == null ||
        DateTime.tryParse(recordedAt)?.isUtc != true) {
      throw const FormatException('Invalid capital entry');
    }
  }
  final String id, kind, amountCents, effectiveDate, recordedAt;
}

/// Admin-recorded capital balance and history (POL-11, read-only in v1).
class EquityCapital {
  EquityCapital.fromJson(Map<String, dynamic> json)
      : items = List.unmodifiable(reqItems(json, EquityCapitalEntry.fromJson)),
        nextCursor = optString(json, 'nextCursor'),
        balanceCents = reqCents(json, 'balanceCents') {
    if (reqString(json, 'currency') != 'USD' ||
        reqString(json, 'source') != 'admin_recorded' ||
        reqBool(json, 'ledgerPosted') ||
        !json.containsKey('nextCursor') ||
        BigInt.parse(balanceCents) < BigInt.zero ||
        BigInt.parse(balanceCents) > _maxCents ||
        items.length > 50 ||
        (nextCursor != null &&
            (items.length != 50 || items.last.id != _id(nextCursor!)))) {
      throw const FormatException('Invalid equity capital');
    }
    for (var i = 1; i < items.length; i++) {
      if (items[i].id.compareTo(items[i - 1].id) >= 0) {
        throw const FormatException('Invalid capital order');
      }
    }
  }
  EquityCapital._(List<EquityCapitalEntry> rows, this.nextCursor, this.balanceCents)
      : items = List.unmodifiable(rows);
  final List<EquityCapitalEntry> items;
  final String? nextCursor;
  final String balanceCents;

  /// Appends the next page; the balance must not change between pages.
  EquityCapital append(EquityCapital page) {
    final cursor = nextCursor;
    if (cursor == null ||
        page.balanceCents != balanceCents ||
        page.items.any((row) => row.id.compareTo(cursor) >= 0) ||
        (page.nextCursor != null && page.nextCursor!.compareTo(cursor) >= 0)) {
      throw const FormatException('Invalid capital cursor');
    }
    return EquityCapital._([...items, ...page.items], page.nextCursor, balanceCents);
  }
}
