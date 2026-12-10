# Trade API draft
| Method/path | Actor | Contract |
|---|---|---|
| POST /api/v1/me/listings | approved manager | create draft, returns id/version |
| PUT /api/v1/me/listings/{id}/draft | owning manager | terms and shipment plan → new revision |
| POST /api/v1/me/listings/{id}/submit | owning manager | expected version → review state |
| GET /api/v1/me/listings | owning manager | cursor → own records |
| GET /api/v1/staff/listings | eligible staff | review queue |
| POST /api/v1/staff/listings/{id}/decision | reviewer | disabled pending typed approval |
| GET /api/v1/listings | eligible investor | live opportunities only (disabled) |
| GET /api/v1/listings/{id} | authorized | redacted public financial details |
| POST /api/v1/staff/shipments/{id}/steps/{stepId}/actions | eligible operator | disabled |
| POST /api/v1/shipments/{id}/plan-changes | owner/ops | propose revision (execution disabled) |
USD cents strings, UUID identifiers, If-Match, idempotency on mutations, no actor supplied by client. Validate ownership and eligibility, hide documents and identities. No endpoints implemented.
