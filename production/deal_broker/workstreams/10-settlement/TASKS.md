# SHEHNAT Deal Broker — 10-settlement: Settlement and profitability

Status: 0/8 accepted at branch creation. Base: a925bd20eb8a1facbf4803882fff325f503047d1 (feat/deal-broker-app). This is a parallel work package, not a second master backlog. [Canonical tracker](../../TASKS.md).

## Assigned tasks (implementation order)

- [ ] DBR-078 — Listing completion summary
- [ ] DBR-079 — Settlement eligibility and readiness
- [ ] DBR-080 — Settlement proposal visibility
- [ ] DBR-081 — Expected versus actual profit analysis
- [ ] DBR-082 — Manager profit share statement
- [ ] DBR-083 — Capital return and loss allocation statement
- [ ] DBR-084 — Settlement approval and payment status
- [ ] DBR-085 — Historical settlement reports

## Dependencies and ownership

Depends on expenses, sales, funding and approved settlement rules; read-only statements, no posting.

Own the feature module or test scope for this workstream under the Deal Broker app. Coordinate shared app/router/config/API changes through the integration branch; do not overwrite other workstreams. Begin independent work against stable contracts and synthetic fixtures; do not bypass dependencies for actual integration or acceptance. Base predates current main: synchronize with main via the integration branch and reverify CI before merging; do not merge directly into main.

## Applicable legacy requirements (cross-reference only)

- **DB-046 — Settlement and profitability** → DBR-078–085. (P1; 31 Dec). Read-only actual sales/costs, capital/profit/loss and performance share, approved settlement statement; no posting.

## Completion evidence

For each ID record PR/commit, CI runs, applicable unit/widget/API tests, negative authorization and error/retry cases; record unresolved backend, policy, signing and staging/device UAT separately. Preserve server-authoritative amounts and permissions, integer minor units, private evidence and idempotency where relevant. No production financial activation, live migration or deployment without authorization. Update only this checklist for assigned IDs; integration owner reconciles the canonical tracker upon accepted merge.
