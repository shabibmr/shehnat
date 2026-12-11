# SHEHNAT Deal Broker — 04-planning: Shipment planning and listing submission

Status: 0/9 accepted at branch creation. Base: a925bd20eb8a1facbf4803882fff325f503047d1 (feat/deal-broker-app). This is a parallel work package, not a second master backlog. [Canonical tracker](../../TASKS.md).

## Assigned tasks (implementation order)

- [ ] DBR-025 — Multiple shipment planning
- [ ] DBR-026 — Shipment step planning and ownership
- [ ] DBR-027 — Planned costs and expense estimation
- [ ] DBR-028 — Shipment duration and stage planning
- [ ] DBR-029 — Manager capital and investor profit-share terms
- [ ] DBR-030 — Financial projections and expected return preview
- [ ] DBR-031 — Listing documents, certificates and evidence
- [ ] DBR-032 — Listing validation and exposure checks
- [ ] DBR-033 — Submit listing for review

## Dependencies and ownership

Depends on listing draft contract; use server calculations, secure evidence and versioned submit.

Own the feature module or test scope for `planning` under the Deal Broker app. Coordinate shared app/router/config/API changes through the integration branch; do not overwrite other workstreams. Begin independent work against stable contracts and synthetic fixtures; do not bypass dependencies for actual integration or acceptance. Base predates current main: synchronize with main via the integration branch and reverify CI before merging; do not merge directly into main.

## Applicable legacy requirements (cross-reference only)

- **DB-018 — Shipment editor** → DBR-025,027–030. (P0; 15 Dec). Add/remove shipments before approval, goods costs, expected sales, planned starts, validate amounts and quantities.
- **DB-019 — Step plan editor** → DBR-026,028. (P0; 15 Dec). Per-shipment ordered steps, owners, durations, costs, stage tags, counterparties, evidence; template copy if supported.
- **DB-020 — Trade evidence** → DBR-031. (P0; 15 Dec). Buyer purchase order, supplier sales order, certificates and required documents; secure typed evidence.
- **DB-021 — Terms and server calculations** → DBR-029–032. (P0; 15 Dec). Investor share, deposit, minimum contribution, funding target, expected profit and cycle; authoritative limits and precision.
- **DB-023 — Preview and submit** → DBR-032–033. (P0; 15 Dec). Immutable revision preview, validation/exposure, duplicate-safe submit and recovery.

## Completion evidence

For each ID record PR/commit, CI runs, applicable unit/widget/API tests, negative authorization and error/retry cases; record unresolved backend, policy, signing and staging/device UAT separately. Preserve server-authoritative amounts and permissions, integer minor units, private evidence and idempotency where relevant. No production financial activation, live migration or deployment without authorization. Update only this checklist for assigned IDs; integration owner reconciles the canonical tracker upon accepted merge.
