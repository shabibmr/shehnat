# SHEHNAT Admin — Listing management

Branch: `feat/admin-listings`

Baseline: `980154ceb7ae308da43c1bba364c055a452ae8e0` (main, includes ADM-006 + ADM-010 API contracts)

Created: 2026-12-11. Assigned tasks: 3. Completed in this workstream: 0 at creation.

Canonical tracker: [Admin TASKS.md](../../TASKS.md). This file is a scoped execution checklist, not a replacement for the canonical tracker. Original task IDs, priorities, status and scope are retained below. All tasks are pending; no implementation or UAT is claimed by this setup commit.

## Assigned tasks

- [ ] **ADM-058** — P0 · 31 Dec — Revised terms UI and Broker acceptance/decline; backend supports three financial terms, not arbitrary term edits. Confirm remaining scope. **[DEV-PARTIAL]** — *Development:* partial; *CI:* workflow pass B31; partial slice only; *Main:* supporting slice merged; task incomplete; *Staging UAT:* not accepted / live evidence outstanding.

- [ ] **ADM-059** — P0 · 31 Dec — Buyer and supplier verification. Backend: missing. **[DEV]** — *Development:* pending; *CI:* no task-level passing evidence identified; *Main:* task not integrated; *Staging UAT:* not accepted / live evidence outstanding.

- [ ] **ADM-066** — P1 · 31 Dec — Resale to a Shareholder: owner approval with market-price check. Backend: missing. **[DEV]** — *Development:* pending; *CI:* no task-level passing evidence identified; *Main:* task not integrated; *Staging UAT:* not accepted / live evidence outstanding.

## Implementation sequence and coordination

Confirm the supported revised-term scope; coordinate with Broker client and Operations (ADM-085) on resale workflow ownership, market-price evidence and approval. Do not bypass policy gates.

## Parallel coordination & reservations

- **Reserved migration prefix(es):** `077`–`078` (`077` buyer/supplier verification `ADM-059`; `078` Shareholder resale `ADM-066`).
- **Occupied prefixes:** `000`–`064` and `066`–`069` are merged on `main`; `065` is reserved by `be-20`; `070`–`073` are reserved by `inv-12`–`inv-15`; `074`–`076` and `079`–`086` are reserved across the other Admin parallel streams.
- **Generated API schema rule:** After any backend route schema change, run `npm run gen:api` in `production/admin` and commit `src/api/schema.d.ts` (never hand-merge `schema.d.ts`; regenerate after rebasing).
- **Canonical tracker rule:** Do not edit root `TASKS.md` or `production/admin/TASKS.md` until final PR integration to prevent cross-stream merge conflicts.

## Common delivery requirements

- Review current code and synchronize with main before implementation; preserve existing functionality and migration history.
- Coordinate unique migration numbering and shared backend/API changes with other streams before committing; do not overwrite other streams' work.
- Implement frontend, backend and database changes only as needed for assigned scope. Keep server authorization and restricted runtime safeguards intact.
- Add focused regression tests, including denied access, invalid input, stale versions, replay and concurrent operations where applicable.
- Run applicable lint/typecheck, unit, build, database and backend integration checks; record exact CI evidence and any remaining blockers.
- Update this scoped tracker and the corresponding canonical Admin tracker entries without replacing or reformatting unrelated tasks. Coordinate canonical tracker updates during PR integration.
- Commit, push and open a pull request when implementation is ready; do not merge without required review/CI.
- Staging UAT and business, financial and Sharia approvals remain separate. No deployment, live migration, financial activation or gate changes without explicit authorization.

## ADM-058 candidate — 2026-12-12
- Added Admin revised-terms panel using existing generated contract, bounded exact cents, confirmation and current review version; server remains authoritative. Unit regression authored, not run. Deal Broker accept/decline client and end-to-end acceptance remain outstanding. ADM-059/066 require verified counterparty evidence and independent resale policy/commands; no invented financial approval or live changes.

## Counterparty review foundation — 2026-12-12
- ADM-059: read-only buyer/supplier projection and listing evidence index, restricted to matching current review revision. No attestation or verification status inferred from names or files. Regression authored, not run. Actual scoped verification command, approved evidence requirements and approval integration remain open.
- ADM-058: revised-terms offer panel retained; Broker accept/decline client remains a cross-workstream dependency. ADM-066: independent shareholder resale approval not implemented. Browser temporarily deferred only on named Admin candidates. No live changes.


## PR #87 engineering checkpoint — 2026-12-12
At synchronized head `158801e80461a0410c89853291b4952d7f139433`, API workflow 48946245849 (job 150542643893) passed generator repeatability, mandatory checked-in drift, contract tests and typecheck. Database 48946245791, backend 48946245832, PG18 48946245798, Admin build 48946245806, dependency evidence 48946245995, security 48946245866, adapters 48946245796 and calculator 48946245795 passed. Investor 48946245813 was still running at this checkpoint. New code requires fresh acceptance. No browser or UAT pass claimed.
ADM-058 revised terms UI and ADM-059 read-only projection remain candidate slices; actual Broker response and buyer/supplier verification remain outstanding. ADM-066 owner/market-price resale workflow remains policy-dependent. No completion claim.


## Admin Batch 2 synchronized completion checkpoint — 2026-12-12
Previous head cdb4cd20389be90ebfc223c144ba98d6a2e7efcd all 10 workflows passed (48984908521, 48984908562, 48984908548, 48984908563, 48984908512, 48984908515, 48984908669, 48984909158, 48984908603, 48984908576). Main 11e23f1381c54a9a546da53b1e151a7e6818548f includes accepted Backend Batch 3 migrations 139–142; Investor #89 reserves 143. Synchronized exact main blobs, preserving all backend residuals and canonical tracker histories. Batch 3 upgrade anchored to accepted main four-migration delta, with checksum and row assertions preserved; Batch 2 uses merged anchor. Main-generated schema is provisional pending actual combined API regeneration; no manual union. ADM-086 now consumes merged amendment-aware operations activity, including incident/amendment actions and current effective Step status basis; global overdue queue remains open. ADM-085 operations incident and write-off/resale proposals via existing idempotent endpoint with clean evidence reference, explicit confirmation and owner-scoped immutable recovery; no financial resolution added. Remaining safe functionality: cancellation discovery/refund receipts, exact net Treasury exposure, evidence selection, full amendment kinds, Broker decision, counterparty verification, template publication; policy-bound settlement/financial rule/resale/write-off execution and mandatory browser/staging UAT remain. No migration renumber or new migration; 080 deployed history unverified. All 14 Admin tasks remain tracked, all 25 Backend residuals preserved. No deployment, live migration, financial activation or merge.


## Group 05 LST-01/02 candidate — 2026-12-13
Baseline `397f391f09b79159945bcc75ea8b79a025be8a4b` includes PR #87, #100, #108 and merged Deal Broker Batch 3. Current Broker listing review repository and screen already implement accept/decline, comparison of three supported terms, current/expiry checks, server receipt and accepted immutable revision confirmation; no duplicate Broker work. Admin listing review now shares a synchronous exclusive command lock across offer, assessment, shareholder review and final decision, held through cache reconciliation even on errors; controls reflect pending state, no automatic retries, backend versions/permissions and financial gates unchanged. Focused lock and rendered control tests authored, exact hosted CI not yet executed. This is a same-page guard only; cross-tab and server race enforcement remain separate. Actual counterparty evidence verification and resale/eligibility policy remain unresolved. No new migration, API contract, dependency, live operation or canonical checkbox closure.


## Group 05 — LST-01/02/06 verification and next engineering candidate (2026-12-13)
PR #120 prior HEAD `929294fa1ed03bc30b61c4e8f087cafdea882b26`: Admin 49044209951 / 150857529306 passed 140/140 tests (40 files), typecheck and build; all four new tests executed. API 49044209979 / 150857529390 and PG18 49044209955 / 150857529411 passed. Browser jobs skipped, not passed; last integrated checkpoint 9/10. No failure correction or rerun needed. LST-01/02: existing three-term immutable offer and Broker response/review implementation retained; disable editing assessment fields during reconciliation. LST-06: existing 076 owner directory, exact-cent amendments, independent role/profile versions and historical source/reason projection retained. Add fresh matching directory-row check with same-session guard before mutation, same-page exclusion through refresh, explicit profile version in history, and one defensive comparison unit test. Add actual restricted-runtime HTTP regression for two independent owner requests using the same version, exact winner and stale/replay denial, four unauthorized roles, immutable historical override/default event fixtures, isolated paginated history, role-version change and no financial side effects. New tests authored, not yet verified; fixture approvals are synthetic audit projections, not actual provider or business acceptance. LST-03/04 submitted identities/evidence index exists but no approved authoritative verification workflow; LST-05 existing conservative suspension/reactivation is policy-limited; LST-07 existing gated nonposting resale preflight is not approved execution; LST-08/09 existing review/waiver regressions retained, cross-app browser/staging UAT outstanding. No new policy, API contract or migration. ADM-049/058 remain open; canonical 57/102 and all 25 backend residuals unchanged.


## Group 05 — scoped engineering verified, final acceptance candidate (2026-12-13)
PR #120 exact prior HEAD `1254f23a5fa855e7401fd760a8bbe9cb1f0c4f4e`: 10/12 applicable workflow conclusions successful; Investor Web 49044591622 gate 150859515419 and native 49044591690 gate 150861639264 deliberately DEFERRED because draft, not build failures. PG17 49044591628 / 150858792267 and PG18 49044591583 / 150858791691 both 240/240, zero failures/skips, including actual restricted Broker exposure independent-owner race, exact cents, audit history, scoped pagination, unauthorized actor and stale/replay checks. Admin 49044591649 / 150858792112 141/141 (40 files), typecheck and production build; DB 49044591603 all 16 jobs and API 49044591800 / 150858792594 passed. LST-01/02/06 scoped engineering verified; cross-app browser and staging acceptance and policy-dependent completeness remain open. LST-03/04 approved buyer/supplier verification, LST-05 lifecycle policy, LST-07 resale policy remain blocked; LST-08/09 existing review, eligibility and waiver engineering retained, full UAT pending. No canonical checkbox closure (57/102); all 25 backend residuals, migration identities and financial safeguards retained.
Main advanced five commits through PR #119 to `2bd7e04da817edeb3803fb15ecd8c5c21f1268ca`, eight Investor files, zero overlap with the 17 Admin candidate files. Synchronize by two-parent merge, preserving all source blobs and upstream files. Exact ready-head CI required. Main browser batch reached 10/10 and [run 49044719160](https://github.com/shabibmr/shehnat/actions/runs/49044719160) passed actual real-stack 17/17 (150859260448), Investor 11/11 (150859260499), Admin 8/8 (150859260520); closed financial-gate checks passed in real stack. This establishes a new accepted main browser checkpoint, not browser acceptance of the later Admin candidate or authorization for staging deployment. No new source functionality or migration in this synchronization.
