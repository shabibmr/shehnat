import 'package:shehnat_investor/models/json_read.dart';

import '../domain/account_event.dart';

List<AccountEvent> readAccountActivity(Map<String, dynamic> json) {
  final seen = <(AccountEventKind, String)>{};
  DateTime? prior;
  final events = reqItems(json, (row) {
    final id = reqString(row, 'id');
    final kind = switch (reqString(row, 'kind')) {
      'wallet' => AccountEventKind.wallet,
      'top_up_request' => AccountEventKind.topUpRequest,
      'withdrawal_request' => AccountEventKind.withdrawalRequest,
      'inbox' => AccountEventKind.inbox,
      _ => throw const FormatException('Unknown account event'),
    };
    final time = DateTime.parse(reqString(row, 'occurred_at'));
    if (!row.containsKey('amount_cents')) {
      throw const FormatException('Missing account event amount field');
    }
    final cents = row['amount_cents'] == null
        ? null
        : reqCents(row, 'amount_cents');
    if (!RegExp(
          r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
        ).hasMatch(id) ||
        !seen.add((kind, id)) ||
        !time.isUtc ||
        (prior != null && time.isAfter(prior!)) ||
        (kind == AccountEventKind.inbox) != (cents == null) ||
        (kind != AccountEventKind.wallet &&
            cents != null &&
            BigInt.parse(cents) <= BigInt.zero)) {
      throw const FormatException('Invalid account event');
    }
    prior = time;
    return AccountEvent(id, kind, time, cents);
  });
  if (events.length > 20) {
    throw const FormatException('Too many account events');
  }
  return List.unmodifiable(events);
}
