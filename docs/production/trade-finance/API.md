# Trade finance API draft
All monetary actions disabled until activation migration. Amounts decimal cents strings, actor from token, If-Match, Idempotency-Key, standard error envelope.
| Method/path | Actor | Contract |
|---|---|---|
| POST /api/v1/listings/{id}/contributions | eligible investor | amountCents → contributionId |
| POST /api/v1/me/listings/{id}/deposit | manager owner | approved terms → contributionId |
| POST /api/v1/staff/listings/{id}/funding-requests | ops/owner | type,amount,reason,evidence |
| POST /api/v1/staff/listings/{id}/cancel | ops/owner | reason → refund summary |
| GET /api/v1/listings/{id}/funding | authorized | raised,target,remaining, anonymized sources |
| POST /api/v1/shipments/{id}/expenses | assigned actor | budget/actual proposal |
| POST /api/v1/staff/expenses/{id}/payments | authorized finance | amount,reference,evidence |
| POST /api/v1/shipments/{id}/sales | assigned actor | buyer,invoice,amount |
| POST /api/v1/staff/sales/{id}/receipts | authorized staff | confirmed amount,reference,evidence |
| POST /api/v1/staff/proceeds-utilizations | ops | receipt,expense,amount,reason |
| POST /api/v1/staff/shipments/{id}/resolutions | ops | write-off/resale,reason,evidence |
Approval actions use common engine after typed adapters exist. No API implemented; no client raw ledger access.
