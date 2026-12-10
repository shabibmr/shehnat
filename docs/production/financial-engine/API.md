# Financial engine API draft
Base /api/v1; bearer auth; cents decimal strings; idempotency key for money operations; actor from token; no raw posting endpoint for customers.
| Endpoint | Actor | Contract |
|---|---|---|
| GET /me/wallet | eligible customer | currency,availableCents,heldCents |
| GET /me/wallet/statement | owner of wallet | cursor,limit → posted signed entries |
| POST /me/payment-requests | eligible customer | amountCents → requestId,provider redirect (disabled) |
| POST /webhooks/payments/{provider} | verified provider | raw signed event (disabled) |
| POST /me/withdrawals | eligible customer | bankAccountId,amountCents → withdrawalId,status (disabled) |
| GET /me/withdrawals | customer | own masked records |
| POST /staff/withdrawals/{id}/actions | eligible approver | typed decision (disabled) |
| GET /staff/ledger/reconciliations | owner/finance | redacted report |
| POST /staff/ledger/reconciliations | authorized staff | cutoff → report |
No endpoint implemented. 409 for insufficient funds, duplicate key conflict or stale state; 403 unauthorized; 422 invalid input. Never leak destination snapshot, provider secrets or other parties' data.
