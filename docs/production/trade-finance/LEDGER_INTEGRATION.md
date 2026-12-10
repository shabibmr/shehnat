# Ledger integration contract (not enabled)
| Operation | Debit | Credit |
|---|---|---|
| Contribution | source wallet/treasury | listing escrow |
| Full refund | listing escrow | original source account |
| Expense payment | listing escrow | external clearing |
| Actual sale receipt | external clearing | listing escrow |
| Proceeds allocation | none | none |
Every cash operation must link a posted exact journal; validate transaction kind, two expected accounts, amount and listing ownership in trusted domain function. Unique ledger_transaction_id per table is not global cross-table exclusivity; enforce domain-specific journal usage in activation migration (e.g. shared typed registry or posting reference uniqueness), and validate no unrelated journal reuse. No generic posting endpoint. Ledger and business records, audit and outbox in same transaction. Cancellation with multiple journals requires prelocking full account set and consistent idempotency order. Settlement uses paid expense and actual receipt aggregates and independent reconciliation with escrow. Current migration gates all four money record inserts; constraints alone do not implement the integration. Financial rules, provider confirmation and privileges remain pending.
