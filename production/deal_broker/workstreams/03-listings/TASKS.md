# SHEHNAT Deal Broker — 03-listings: Dashboard and listing management

Status: 0/6 accepted at branch creation. Base: a925bd20eb8a1facbf4803882fff325f503047d1 (feat/deal-broker-app). This is a parallel work package, not a second master backlog. [Canonical tracker](../../TASKS.md).

## Assigned tasks (implementation order)

- [ ] DBR-019 — Deal Broker overview dashboard
- [ ] DBR-020 — My listings, filters and status summaries
- [ ] DBR-021 — Create listing draft
- [ ] DBR-022 — Edit and delete draft listings
- [ ] DBR-023 — Product, sourcing and destination details
- [ ] DBR-024 — Buyer and supplier information

## Dependencies and ownership

Use auth/eligibility and master data contracts; coordinate draft schema with planning.

Own the feature module or test scope for `listings` under the Deal Broker app. Coordinate shared app/router/config/API changes through the integration branch; do not overwrite other workstreams. Begin independent work against stable contracts and synthetic fixtures; do not bypass dependencies for actual integration or acceptance. Base predates current main: synchronize with main via the integration branch and reverify CI before merging; do not merge directly into main.

## Applicable legacy requirements (cross-reference only)

- **DB-015 — Home and exposure** → DBR-019. (P0; 15 Dec). Server-authoritative used/remaining exposure, actions due, pending applications and listing summary.
- **DB-016 — My listings** → DBR-020. (P0; 15 Dec). Owned listings with pagination, statuses, search/filter and server-authorized actions.
- **DB-017 — Listing basics** → DBR-021,023–024. (P0; 15 Dec). Private draft; category, product, buyer/supplier, countries, prohibited goods; live master data.
- **DB-022 — Draft persistence and deletion** → DBR-021–022. (P0; 15 Dec). Save/reload, conflicts, unsaved-change guard, ownership and draft-only deletion if supported.

## Completion evidence

For each ID record PR/commit, CI runs, applicable unit/widget/API tests, negative authorization and error/retry cases; record unresolved backend, policy, signing and staging/device UAT separately. Preserve server-authoritative amounts and permissions, integer minor units, private evidence and idempotency where relevant. No production financial activation, live migration or deployment without authorization. Update only this checklist for assigned IDs; integration owner reconciles the canonical tracker upon accepted merge.

## Implementation checkpoint

Initial code authored for DBR-019–024: overview and owned listing screens using shared SHEHNAT components, exact minor-unit formatting, status/search filtering, versioned draft creation/save repository and BLoC, live country/category reads, listing basics and buyer validation. No automatic draft replay. Tests authored. No acceptance checkboxes changed.

Remaining: detail/editor UI and unsaved-change protection, Group 04 full-plan and router/session wiring, supplier write contract, backend owned-list pagination, authoritative exposure-used/remaining and action summaries, draft deletion contract (no delete route; withdrawal is not deletion), restriction read models, localization and visual review. No unsupported write routes or invented exposure values. Compile/CI/staging pending; no PR or merge.
