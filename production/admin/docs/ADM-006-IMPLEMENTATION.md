# ADM-006 — Local Admin integration and acceptance

Baseline: 7301ca1110354db4c57c36218974ba2972981a84. Dedicated branch: codex/adm-006-local-integration. P0 / 15 December. Scope: actual React/Vite Admin → HTTP proxy → Fastify Node 24 → restricted PostgreSQL 18, with seeded staff and synthetic business data. Existing PG17 staging baseline is unchanged. ADM-007 lockfiles already merged. Open PRs at inspection: #58 BE-20, #61 native release readiness; recheck main before merging.

## Design
- Disposable Compose project, loopback-bound ports, dedicated data volume, isolated test identity service with ephemeral signing key and trusted ephemeral TLS certificate. No external DB, no shared staging credentials, no application auth bypass. Use existing dev token form only in Vite development; actual JOSE verification and server startup privilege checks remain mandatory.
- npm ci for production packages. Separate migration owner and restricted login (existing capability roles), deterministic synthetic subjects and fixtures. Run complete PG18 validation in separate database from interactive test state. Preserve all PG17 and explicit multi-session concurrency tests.
- Reuse existing commands, fixtures and grants. No real documents/money. All persistent local acceptance gates closed; never activate financial gates outside existing disposable regression suites.
- Browser tests must use actual running frontend/backend and database. Capture server/API/database evidence, negative authorization, role isolation, versions, financial integrity. No API mocks or silently skipped mandatory scenarios.

## Phases and parallelism
Environment A (01–06), DB B (07–12), auth C (13–17), browser foundation 25 and documentation preparation can proceed in parallel; functional scenarios D (18–24) depend on actual environment, credentials and fixtures. E (26–30) integrates and validates. Isolate mutating scenarios and keep shared DB tests sequential. Review shared route/migration/lockfile edits against concurrent PRs; use expected-head updates.

## Acceptance gates
PG18 full fresh migration/seed/smoke/race pass; PG17 retained; restricted runtime starts and denies direct protected writes; real browser sign-in/out, staff-only access, queue assignment, KYC, Broker, listing, shareholder closed gate, master data, evidence denial, stale version and recovery; persisted state assertions; repeatable reset; no required skips; all applicable PR CI success; docs and both trackers updated. Record exact commit, test versions, results, failures and limitations. Do not mark parent complete until verified.

## Exclusions
No live migrations, deployments, external Firebase configuration or financial gate activation. Actual Firebase MFA/refresh UAT, staging acceptance and financial/Sharia approvals remain separate ADM tasks. No new treasury/operations feature scope.

## Runtime acceptance inventory
The nine observed financial release switches are finance.cancellation_refunds_enabled, finance.expense_payments_enabled, finance.internal_funding_enabled, finance.sale_proceeds_enabled, finance.sale_receipts_enabled, finance.shareholder_funding_enabled, finance.treasury_funding_enabled, finance.treasury_overrun_enabled and finance.withdrawal_requests_enabled. All must exist and be explicitly false; any further finance.*enabled setting must also be explicitly false. Shared-volume refusal is verified before reset and the healthy supervisor must remain available. Do not modify any switch to make a test pass.
