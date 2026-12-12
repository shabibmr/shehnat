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

## Implementation checkpoint

Partial code authored for DBR-025–033: immutable multi-shipment/item/step models, ownership and five-stage validation, exact cost/term/gross/cycle estimates, generic clean listing evidence upload, versioned save, server revision preview and submission recovery guard. Shared ShehnatPanel, ShehnatMoneyRow, ShehnatCallout, ShehnatButton and spacing tokens used. Tests authored, not executed. No acceptance checkboxes changed.

Remaining: interactive shipment/step editor and template support, BLoC and router integration with Groups 01/03, typed buyer/supplier documents and certificates (generic evidence contract only), exposure read model, approved return/deposit policy and investor return calculation, complete revision detail review, localization and CI/staging. No invented financial gates or unsupported routes. No PR or merge.

## Corrective checkpoint

PLN-02–15 editor and saved hydration, multi-shipment/item/step ordering, terms, aggregate precision, live estimates and server reconciliation authored. PLN-17 generic file selection and upload; PLN-20 expanded saved review; PLN-21/22 stale save and no automatic replay, read-after-error status recovery; PLN-23 BLoC separate events/states; PLN-24 shipment copy. PLN-01 callback handoff contract only; PLN-16/18/19 blocked approved distribution/deposit rules, typed evidence and exposure read model. PLN-25/26/27 partial responsive/shared design bilingual editor and unit tests; full localization/widget/security acceptance pending. PLN-28 lockfile regeneration and compile/CI pending. No acceptance checkboxes changed. No merge/deployment.

## Consolidated PR #95 evidence — 2026-12-12
49005620366 at 7a59dc369ba44a39014a6f1f94d6d4b10a2204f0: validation 150732467761 exact lockfile, zero analyzer issues, 83/83 tests and web passed; iOS 150732467754 and presence 150732391217 passed; Android 150732467730 running at inspection. Five draft creation, seven revised terms and extended positive save/review/submission widget cases passed.
DBR-025–028 interactive multi-shipment/step/cost/stage planning and atomic saved revision integration; extended ownership/template and visual/negative acceptance pending. DBR-029–030 exact terms and gross projections, no authoritative deposit/return policy or investor distribution invented. DBR-031 generic private evidence supported by migration 027 and scanner; additional application.submit and document/version ID verification/tests authored; app upload disabled pending CI and recovery, typed PO/SO/certificate and owned recovery absent. DBR-032 local validation and server submit guards; authoritative exposure utilization absent. DBR-033 exact reviewed submission receipt and positive widget flow passed; uncertain outcomes require reload, no automatic replay; staging acceptance pending. No checkboxes closed.
