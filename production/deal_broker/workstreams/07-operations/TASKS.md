# SHEHNAT Deal Broker — 07-operations: Shipment execution and operations

Status: 0/11 accepted at branch creation. Base: a925bd20eb8a1facbf4803882fff325f503047d1 (feat/deal-broker-app). This is a parallel work package, not a second master backlog. [Canonical tracker](../../TASKS.md).

## Assigned tasks (implementation order)

- [ ] DBR-050 — Active shipments dashboard
- [ ] DBR-051 — Shipment activation after full funding
- [ ] DBR-052 — Shipment schedule and timeline
- [ ] DBR-053 — Step assignment and ownership
- [ ] DBR-054 — Start and complete shipment steps
- [ ] DBR-055 — Upload mandatory step evidence
- [ ] DBR-056 — Step verification status
- [ ] DBR-057 — Stage progression and completion history
- [ ] DBR-058 — Live shipment plan change requests
- [ ] DBR-059 — Shipment delays and incident reporting
- [ ] DBR-060 — Incident resolution and write-off tracking

## Dependencies and ownership

Depends on fully funded listing, plan and evidence contracts; plan revisions and incidents require backend readiness.

Own the feature module or test scope for this workstream under the Deal Broker app. Coordinate shared app/router/config/API changes through the integration branch; do not overwrite other workstreams. Begin independent work against stable contracts and synthetic fixtures; do not bypass dependencies for actual integration or acceptance. Base predates current main: synchronize with main via the integration branch and reverify CI before merging; do not merge directly into main.

## Applicable legacy requirements (cross-reference only)

- **DB-037 — Shipment dashboard** → DBR-050–053,057,059. (P1; 31 Dec). Planned/actual dates, least-advanced stage, assigned actions, late indicators and revised expected dates.
- **DB-038 — Assigned step execution** → DBR-051,054,056. (P1; 31 Dec). Start/complete only authorized broker steps on fully funded listings; evidence, verification, approved skips.
- **DB-039 — Operational evidence** → DBR-055–056. (P1; 31 Dec). Private step documents and proofs, review status and immutable history.
- **DB-040 — Plan change proposals** → DBR-058. (P1; 31 Dec). Live plan change revision, reason and budget diff, independent review; no direct mutation.
- **DB-044 — Incident reporting** → DBR-059–060. (P1; 31 Dec). Lost/seized/rejected/unpaid shipment evidence; track ops write-off/resale/insurance/salvage decisions.

## Completion evidence

For each ID record PR/commit, CI runs, applicable unit/widget/API tests, negative authorization and error/retry cases; record unresolved backend, policy, signing and staging/device UAT separately. Preserve server-authoritative amounts and permissions, integer minor units, private evidence and idempotency where relevant. No production financial activation, live migration or deployment without authorization. Update only this checklist for assigned IDs; integration owner reconciles the canonical tracker upon accepted merge.

## Implementation checkpoint

Initial code authored for DBR-050–057: approved shipment discovery within an owned listing, funding and activation guards, step sequence/ownership, versioned start and completion, mandatory evidence selection contract, independent verification display, server-derived stage and execution history. Shared SHEHNAT UI components and domain regression tests authored. No broker activation or verify commands exposed.

Remaining: cross-listing active dashboard, authoritative actual/revised dates and delay alerts, secure typed step upload and picker (current document API lacks arbitrary required types), BLoC/router/session integration, execution-gate read model, localization and CI/staging. DBR-058–060 remain unimplemented: live plan change and incident/write-off workflows lack broker-authorized server contracts; no fabricated endpoints or local financial decisions. Acceptance boxes unchanged. No PR or merge.

## Corrective checkpoint

OPS-01/06/09/11/12/15/17/19/25: actor and manager preflight, activation history, assignment and command checks, fresh revision checks, evidence validation, verification display, history and BLoC authored. OPS-02/03/04/07/08/10/13/18/26/27/28 partial: cross-listing dashboard (100-list cap), callback routing, aggregate funding screen no longer rejects overrun, server initial-capital guard preserved, actual event dates and indicative delay, assigned actions, history-based recovery (ambiguous evidence cannot be confirmed), stage display, bilingual UI and regression tests. OPS-05/14/16/20–24 blocked on authoritative eligibility, typed evidence API/history, change proposals and incident/write-off contracts. OPS-29 pending compilation and consolidated CI. Acceptance boxes unchanged. No execution gates changed; no backend mutation or merge.

## Consolidated history paging checkpoint — 2026-12-13
49012106919: all four jobs passed, 114/114 tests, exact lockfile, zero analyzer issues, native and web. Effective plan/schedule/incident/history reads integrated; shared offset paging and prefix checks, repository session-revocation and protected shipment route coverage authored. Typed evidence, mutation eligibility, amendment/incident proposals and staff resolution remain gated; no checklist closure. Fresh CI and staging/browser acceptance pending.

## Proposal contract audit — 2026-12-13
Migration 065 and amendments.ts expose amendment/incident proposal APIs, both idempotent by actor/request key; amendment requires exact plan and execution revisions, incident does not. Clean owned amendment_evidence/incident_evidence mandatory. Migration 147 only adds expense_evidence; 058 recovery only identity/address, so typed upload/recovery and incident revision safety remain unresolved. No proposals, execution, staff decision or write-off enabled. Retain all 11 operations requirements.

## Engineering scope and residual register — 2026-12-13
49019553553 at 117335bf04107e105020217c6f288fe8dfca7624 passed all four jobs: presence 150777651134, validation 150777698520 exact lockfile, zero analysis issues, 142/142 tests and web, Android 150777698414, iOS 150777698498.
| ID | Included | Retained residual |
|---|---|---|
| DBR-050 | owned active shipment dashboard, assigned filter | owned pagination (100 cap), partial read handling, staging |
| DBR-051 | activation and server progress read | authoritative initial capital/release eligibility, no broker activation |
| DBR-052 | effective cycle, server expected dates and delays | complete device/visual schedule acceptance |
| DBR-053 | effective owner/assignee/sequence and takeover | restriction and assignment authorization acceptance |
| DBR-054 | gated command repository and version/receipt checks | authoritative write eligibility and typed evidence; disabled |
| DBR-055 | mandatory effective document types | secure typed upload/recovery, optional evidence and submitted history |
| DBR-056 | independent verification status and timestamps | full verifier/negative acceptance |
| DBR-057 | server-derived stage and history, approved skipped status | complete step/history acceptance |
| DBR-058 | paged amendments, before/after revision and planned cost differences | typed amendment_evidence, proposal idempotency and acceptance; disabled |
| DBR-059 | authoritative late flags and paged incidents | typed incident_evidence, incident revision binding and proposal recovery; disabled |
| DBR-060 | server incident state, proposed outcome and decision reason | authoritative executed resolution/settlement/insurance/salvage evidence, staff-only decisions |
New history comparisons/incident disclosures and nine tests await fresh CI. All eleven remain unchecked. Offset pages lack immutable snapshot token. No financial release approval.

## Final widget acceptance candidate — 2026-12-13
49020425242 at 3355a016fdc803e3b794f18b9fb7c23f01a8e441 passed all four latest-attempt jobs: iOS 150782890482 (exact lockfile and Xcode simulator Runner.app), presence 150782891553, validation 150782892371 (151/151 tests, zero analyzer issues, web release), Android 150782942769. Original iOS 150780567414 failed dependency resolution; logs BlobNotFound, retry passed unchanged, exact original cause unconfirmed.
Positive protected shipment route amendment expansion and incident disclosure widget test authored (expected total 152). Fresh exact-head CI required. All 11 operations residuals and eight funding residuals retained, no task closure.
