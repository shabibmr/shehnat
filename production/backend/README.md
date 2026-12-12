# Production backend

Node >=24, strict TypeScript, Fastify and PostgreSQL. `npm ci`, `npm run build`, `npm test`. Environment configuration and restricted runtime database privileges are required. Use a disposable migrated database for `DATABASE_URL` when running integration tests; tests otherwise explicitly skip those cases.

## Investor participation slice

Adds authenticated read-only `GET /api/v1/listings/:id`, `GET /api/v1/me/portfolio` and `GET /api/v1/me/portfolio/:id`. Reads bind the caller's party from the verified actor, expose approved terms/own contribution records, set `no-store` and keep uploaded evidence and other participants' identities private. Lists are capped with explicit `hasMore` flags.

The existing contribution POST and `fund_listing` remain the only write path used by the client. Its funding gate, permission checks, idempotency, exact ledger posting and database validation are unchanged. Wallet capability now reports that existing gate instead of a hardcoded false value; no setting is changed by this slice.

OIDC provider setup, database policy/runtime grant validation, approved financial disclosures and consent storage, external payments and production deployment remain release work. The backend has no cross-origin browser configuration; use an approved same-origin proxy or add an explicit origin allowlist before deploying the web client.

Production lockfiles are committed (ADM-007); use npm ci. Dependency audit currently reports findings in the optional Swagger UI/static dependency chain and glob/minimatch. An upgrade must be reviewed before public documentation hosting is enabled.

## Local ADM-006 integration
See [local runbook](../local/README.md). LISTEN_HOST may be set to 127.0.0.1 for isolated local startup; default remains 0.0.0.0. Actual JWT verification and restricted runtime checks remain mandatory.

## Historical initial-slice notes

The following original notes predate later KYC, listing, wallet and funding adapters. They are retained as historical context, not a current endpoint inventory.

# Production backend — initial vertical slice
Node 24, strict TypeScript, Fastify, pg. npm install, npm run build, npm test, npm start with environment configuration. No production secrets in source. OIDC provider must be configured to issue signed access tokens with verified email claim for registration; issuer/audience/RS256 or ES256 and token age checked. Provider owns password login/refresh/MFA/session lifecycle; API does not implement these. Local account state checked every request; provider revocation before token expiry and token_version binding not implemented. Staff identity provisioning requires reviewed operator process, no public staff route. No automatic account linking by email.
Implemented: health, public country/product metadata, OIDC registration and local RBAC actor binding, own profile read/display-name update, draft application creation/list, own document metadata list, staff approval queue and assignment actions, read-only owner settings, Swagger optional. KYC submission/encryption, upload/scan/download, approval decisions and domain activation, settings writes, address/bank APIs, worker, deployment grants and production OIDC provider remain outstanding. No money endpoints. Dependency lockfile pending generation; do not call this release-ready. Tests include Fastify injection and CI PostgreSQL integration. Use non-superuser role after privilege review; test role is disposable only.
