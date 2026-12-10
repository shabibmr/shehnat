# Settlement API and RBAC draft
| Endpoint | Actor | Contract |
|---|---|---|
| POST /api/v1/staff/listings/{id}/settlements | ops | propose immutable calculation |
| GET /api/v1/staff/settlements/{id} | authorized staff | inputs, version, breakdown, diagnostics |
| POST /api/v1/staff/settlements/{id}/submit | ops | expected version, idempotency |
| POST /api/v1/staff/settlements/{id}/decision | finance/owner, not proposer | approval or return, reason |
| GET /api/v1/listings/{id}/settlement | authorized participant | anonymized breakdown |
All mutation endpoints disabled until activation. Amounts decimal cents strings; auth actor derived from token; stale revision 409. Target states draft→submitted→approved→posted or submitted→returned→new revision. Current gate permits draft only. No raw ledger interface to clients. Investor visibility per ADR 0004.
