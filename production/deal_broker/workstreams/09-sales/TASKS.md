# SHEHNAT Deal Broker — 09-sales: Sales, receipts and proceeds

Status: 0/8 accepted at branch creation. Base: a925bd20eb8a1facbf4803882fff325f503047d1 (feat/deal-broker-app). This is a parallel work package, not a second master backlog. [Canonical tracker](../../TASKS.md).

## Assigned tasks (implementation order)

- [ ] DBR-070 — Record shipment sales and invoices
- [ ] DBR-071 — Upload sales supporting documents
- [ ] DBR-072 — Record buyer payment and receipts
- [ ] DBR-073 — Partial receipts and outstanding amounts
- [ ] DBR-074 — Receipt verification status
- [ ] DBR-075 — Payment shortfall and exceptions
- [ ] DBR-076 — Sale proceeds utilization requests
- [ ] DBR-077 — Actual revenue and collection summary

## Dependencies and ownership

Depends on shipment and Treasury contracts; staff verifies receipts, no broker ledger posting.

Own the feature module or test scope for this workstream under the Deal Broker app. Coordinate shared app/router/config/API changes through the integration branch; do not overwrite other workstreams. Begin independent work against stable contracts and synthetic fixtures; do not bypass dependencies for actual integration or acceptance. Base predates current main: synchronize with main via the integration branch and reverify CI before merging; do not merge directly into main.

## Applicable legacy requirements (cross-reference only)

- **DB-042 — Sales and receipt tracking** → DBR-070–075,077. (P1; 31 Dec). Buyer, invoice, receipts and exceptions; authorized evidence submission, staff confirmation separate.
- **DB-043 — Proceeds and overrun visibility** → DBR-068,076. (P1; 31 Dec). Approved within-listing proceeds and overrun status where exposed; treasury authorization staff-only.

## Completion evidence

For each ID record PR/commit, CI runs, applicable unit/widget/API tests, negative authorization and error/retry cases; record unresolved backend, policy, signing and staging/device UAT separately. Preserve server-authoritative amounts and permissions, integer minor units, private evidence and idempotency where relevant. No production financial activation, live migration or deployment without authorization. Update only this checklist for assigned IDs; integration owner reconciles the canonical tracker upon accepted merge.

## Implementation checkpoint

Initial code authored for DBR-070–077: invoice proposal and returned correction contracts, scoped clean sales evidence uploads, receipt observations and returned receipt correction, exact server collection/outstanding amounts, verification and exception status, visible shortfalls, proceeds request/reconciliation repository, durable intent interface and same-key retry, shared-design sales/collection screen and regression tests. No staff confirmation, approval, shortfall decision or ledger posting exposed.

Remaining: actual invoice/receipt form and file picker, broker-safe approved receiving account selector, concrete durable intent storage and recovery tests, proceeds request UI and target-expense selection, receipt correction UI, binary evidence viewing, pagination, BLoC/router integration, localization, compile/CI/staging. Staff-only exception details not exposed. Acceptance boxes unchanged; no PR or merge.
