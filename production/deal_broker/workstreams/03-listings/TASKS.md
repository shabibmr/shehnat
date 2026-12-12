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

## Corrective checkpoint

LST-01/02 partial: permission preflight and session-bound navigation callback contract, integration pending. LST-03/05/07 partial: KPI, approved limit as server value, indicative actions and loaded filters; no invented deadlines or exposure. LST-04/06/13/18 blocked: authoritative exposure, owned pagination, deletion and supplier backend contracts. LST-08 partial: in-memory candidate reconciliation with explicit review, no automatic attribution or replay; durable idempotent command still needed. LST-09/10/11/12/14/15/17: detail, basic editor, fresh master data, stale version checks, discard protection and buyer form authored. LST-16 partial: current master data validation and server enforcement; restriction read model missing. LST-19 partial: full-plan editor handoff contract, Group 04 integration pending. LST-20/21/22/23 partial: separate editor BLoC, shared design, bilingual detail and additional unit tests; overview BLoC, full localization, widget tests and visual acceptance outstanding. LST-24 pending SDK/CI. No acceptance boxes changed, no merge or deployment.

## Consolidated PR #95 evidence — 2026-12-12
49005620366 at 7a59dc369ba44a39014a6f1f94d6d4b10a2204f0: validation 150732467761 exact lockfile, zero analyzer issues, 83/83 tests and web passed; iOS 150732467754 and presence 150732391217 passed; Android 150732467730 running at inspection. Five draft creation, seven revised terms and extended positive save/review/submission widget cases passed.
DBR-019/020 partial: own overview and bounded latest 100 with filter/status, authoritative used/available exposure, actions due and pagination absent. DBR-021 exact draft receipt and session-bound recovery tested; durable idempotency across restart missing. DBR-022 atomic full plan edit and stale version/unsaved guard verified; deletion contract absent. DBR-023 live category/country fields and server validation integrated; restriction read model/localization/visual UAT pending. DBR-024 buyer integrated; supplier contract absent. No checklist closure until full scope and acceptance reconciled.
