enum AccountEventKind { wallet, topUpRequest, withdrawalRequest, inbox }

final class AccountEvent {
  const AccountEvent(this.id, this.kind, this.occurredAt, this.amountCents);
  final String id;
  final AccountEventKind kind;
  final DateTime occurredAt;
  final String? amountCents;
}
