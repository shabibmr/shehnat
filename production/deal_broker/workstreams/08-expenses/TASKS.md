# SHEHNAT Deal Broker — 08-expenses: Expenses and trade finance

Status: 0/9 accepted at branch creation. Base: a925bd20eb8a1facbf4803882fff325f503047d1 (feat/deal-broker-app). This is a parallel work package, not a second master backlog. [Canonical tracker](../../TASKS.md).

## Assigned tasks (implementation order)

- [ ] DBR-061 — Planned expense management
- [ ] DBR-062 — Unplanned expense requests
- [ ] DBR-063 — Expense evidence and supporting documents
- [ ] DBR-064 — Expense submission and approval status
- [ ] DBR-065 — Escrow-funded expense payment status
- [ ] DBR-066 — Planned versus actual expense analysis
- [ ] DBR-067 — Budget variance and overrun requests
- [ ] DBR-068 — Treasury overrun contribution tracking
- [ ] DBR-069 — Shipment financial statement

## Dependencies and ownership

Depends on shipment execution and Treasury contracts; no broker ledger posting.

Own the feature module or test scope for this workstream under the Deal Broker app. Coordinate shared app/router/config/API changes through the integration branch; do not overwrite other workstreams. Begin independent work against stable contracts and synthetic fixtures; do not bypass dependencies for actual integration or acceptance. Base predates current main: synchronize with main via the integration branch and reverify CI before merging; do not merge directly into main.

## Applicable legacy requirements (cross-reference only)

- **DB-041 — Expense proposals and tracking** → DBR-061–068. (P1; 31 Dec). Planned/unplanned costs, evidence and review, payment references and shortfalls; no broker ledger posting.
- **DB-043 — Proceeds and overrun visibility** → DBR-068,076. (P1; 31 Dec). Approved within-listing proceeds and overrun status where exposed; treasury authorization staff-only.

## Completion evidence

For each ID record PR/commit, CI runs, applicable unit/widget/API tests, negative authorization and error/retry cases; record unresolved backend, policy, signing and staging/device UAT separately. Preserve server-authoritative amounts and permissions, integer minor units, private evidence and idempotency where relevant. No production financial activation, live migration or deployment without authorization. Update only this checklist for assigned IDs; integration owner reconciles the canonical tracker upon accepted merge.

## Implementation checkpoint

Initial code authored for DBR-061–069: typed planned/unplanned expense proposals, strict amount/step/evidence validation, durable actor-scoped intent contract and same-key retry, approval versus posted payment display, server paid total and approved budget comparison, read-only overrun quote/request and Treasury contribution/reconciliation display, shared SHEHNAT financial components, domain regression tests. No ledger, approval, overrun proposal or payment command exposed to the broker.

Remaining: broker-authorized active expense category read and clean expense_evidence upload (current API lacks these), actual draft form/picker, concrete durable command store, approved budget retrieval and complete shipment financial statement, per-step commitment variance and pagination, BLoC/router integration, localization, compile/CI and staging. Overrun proposal remains Operations-only; no broker override. Acceptance boxes unchanged; no PR/merge.
