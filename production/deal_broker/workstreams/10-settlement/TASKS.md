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

## Implementation checkpoint

DBR-078/079/081/085 partial: read-only approved listing completion, diagnostic shipment/collection/escrow readiness, exact expected-versus-observed gross cash comparison, latest listing financial history and shared-design screens. Regression tests authored. DBR-080/082/083/084 blocked: no settlement read route or production-approved calculation/approval/posting adapter exists; statements explicitly unavailable rather than invented. No settlement writes or local fee/profit allocation calculation.

Remaining: authoritative atomic completion/eligibility summary, broker-scoped settlement proposal and statement API, approved financial rules and signed rounding/loss policies, manager allocation/capital/loss/approval/posted history read models, historical pagination, BLoC/router/session integration, localization and compile/CI/staging. Acceptance boxes unchanged. No PR or merge; no activation of financial gates.

## Corrective checkpoint

SET-01/02/05/08/09/11/13/26 code authored: explicit actor/manager scope, approved revision, server collection closure projection, initial/overrun capital, nullable escrow and reconciliation, exact observed revenue/gross cash comparison and read-only BLoC. SET-03/04/06/07/10/12/25/27/28/29 partial: shipment diagnostics, visible unresolved obligations only (bounded history), double-read consistency not atomic, funding target used as labelled planned-cost proxy, filtering capped listing history, route callback and partial Arabic, tests authored not executed. SET-14–24 blocked: settlement read/eligibility, rule version, fee, allocation, approval/posting/history/PDF authoritative statement unavailable. SET-30 pending compilation and CI. No policy activation or mutation; acceptance boxes unchanged. Commit uses [skip ci].

## Batch 4 consolidation candidate — 2026-12-13

Retained implementation imported into the independent draft development candidate from 91bc45ba46c20ecb6aa8684af8dc842bd26296cd. All assigned parent requirements remain open. Current main does not yet include Batch 3; no runtime routes or financial writes are connected. Settlement diagnostics remain staff-scoped; no broker entitlement or settlement execution inferred. Strict analysis, tests and applicable platform builds pending; no acceptance or release claims.

## Batch 4 development iteration 2 — 2026-12-13

Workflow 49035779203 at acd4acea6a443a0abc347e1c8056eb2dcdf738d7: native policy job 150830219058 selected sensitive Web/Android/iOS, no deferred builds; validation 150830267848 passed exact lockfile and failed strict analysis with 20 diagnostics (braces, interpolation, deprecated DropdownButtonFormField.value); tests and builds skipped. Correct observed diagnostics without lint suppression. Expense reads require approved active manager before and after, approved plan binds owner party; read-only expense/sales BLoCs do not access command storage or advertise write eligibility. Signed overrun capital matches current response contract. Four synthetic expense regressions authored; fresh CI required. Migration 147 supports expense_evidence with application.submit and active manager; ownership, storage/scanner and uncertain upload recovery remain to verify before enablement. Migration 057 expense_read is limited to 100 without offset; do not invent pagination or totals. PR #99 still unmerged; no runtime route changes. All requirements and residuals remain open; no merge or financial activation.
