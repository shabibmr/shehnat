# SHEHNAT Admin App — Task Tracker

Last updated: 2026-12-10. Derived from the root [TASKS.md](../../TASKS.md) at `b6d1014`; reviewed against [GLOSSARY.md](../../GLOSSARY.md), the business requirements, the RBAC matrix and the ADRs in a grilling session on 2026-12-10 (decisions below).
Scope: the staff Admin web app in `production/admin`. Backend, database and policy work appear here only as dependencies; the root TASKS.md remains the master tracker.

## Status convention
- [x] built in the Admin. It is **not** verified against a running backend unless the line says so.
- [ ] remaining work.
- **Priority · due:** P0 = needed for that milestone; P1 = complete Admin or later; P2 = nice to have. **15 Dec** = minimal Admin, **31 Dec** = complete Admin.
- **Backend:** `ready` = the endpoint exists in `production/backend`; `missing` = it must be built first; `policy` = waits on a business, legal or Sharia decision.

## Decisions (2026-12-10)
| # | Decision |
|---|---|
| D1 | **Deal Broker** is the product term in screens, glossary and docs. API and database keep `manager` / `company` as legacy names. |
| D2 | Listing review outcomes: approve, Revised terms, **Return**, **Reject**. The same Return/Reject rule applies to Investor and Deal Broker registrations. |
| D3 | **Reject is final.** A Returned item is fixed and resubmitted. Only the owner can reopen a rejected registration, with a reason. |
| D4 | Revised terms is due **31 Dec**; on 15 Dec reviewers Return instead. |
| D5 | React web is the **interim** Admin stack; keep business logic on the server. |
| D6 | Shareholder flows (owner marking, Shareholder Buyer, Deposit waiver, funding) work **fully in staging by 15 Dec**. The production gate stays closed until the Shareholder share / Reserve fund rules and the Sharia view are signed off. |
| D7 | Any assigned **reviewer approves** a Deal Broker registration. The form prefills the platform default Exposure limit; only the owner changes it. |
| D8 | Assigning a review to another active reviewer or the owner is due **15 Dec**. |
| D9 | The owner edits **lists** on 15 Dec: blocked countries, prohibited goods, categories, default Exposure limit. Money rules change only through a versioned, approved financial rule (ADR 0015). |
| D10 | Staff accounts are created by an **audited script** for 15 Dec; owner UI for staff and roles on 31 Dec. |
| D11 | 15 Dec keeps the **full scope** above. Schedule risk accepted by the project owner. |
| D12 | Staff sign-in uses **Firebase Authentication** (Google sign-in; changed 2026-12-10, replaces Auth0). The backend verifies Firebase ID tokens (issuer `https://securetoken.google.com/<project>`, audience `<project>`). Staff MFA requires the Identity Platform upgrade (billing). TOTP enrollment/challenge and server-side opt-in enforcement merged in PR #14; live configuration and UAT remain open. |
| D13 | **Staging** database is a managed Supabase Postgres project (a dedicated staging project, created 2026-12-10, staging only); the backend runs in Docker on the existing demo server with the Admin on the same origin. Replaces PostgreSQL 18 in Docker. |
| D14 | Admin is **English only** on 15 Dec; Arabic later. |

## Milestones
- [ ] P0 · 15 Dec — Minimal Admin delivered and accepted in staging (D11): sections 1–9 P0 items. **[UAT]**
- [ ] P0 · 31 Dec — Complete Admin delivered and accepted. **[UAT]**
- [ ] P1 — Revisit the interim React stack decision (D5) once the Flutter apps exist; keep or migrate. **[DEV]**

## 1. Foundation and tooling
- [x] React 19 + Vite + strict TypeScript project, router, React Query, dev API proxy. **[DONE]**
- [x] Fetch client with bearer token, `{code, requestId}` error mapping and plain-language messages. **[DONE]**
- [x] BigInt cents formatting and dollar-to-cents input; unit tests passing. **[DONE]**
- [x] Brand tokens from `docs/design-system`, logical CSS (RTL-ready), reduced-motion fallback, status shown as words. **[DONE]**
- [x] Type-check, unit tests and production build pass locally. **[DONE]**
- [ ] P0 · 15 Dec — Run the Admin against a local backend + PostgreSQL 18 with seeded staff; fix integration issues. **[UAT]**
- [ ] P0 · 15 Dec — Commit a lockfile: the root `.gitignore` excludes `package-lock.json`; change it together with the backend. **[DEV]**
- [x] CI workflow `production-admin.yml`: install, typecheck, test, build; multiple PR runs passed. Lockfile still missing. **[DONE]**
- [x] P0 · 15 Dec — Admin scaffold merged in PR #8. **[DONE]**
- [ ] P1 · 31 Dec — Generate API types (`npm run gen:api`) once routes declare response schemas. Backend: missing. **[DEV]**
- [ ] P1 · 31 Dec — Component tests for the decision form, queue and error states; end-to-end tests for the main review flows. **[DEV]**
- [ ] P1 · 31 Dec — Client error reporting with request IDs for support. **[DEV]**

## 2. Sign-in and access (D12)
- [x] Firebase Google sign-in, session restoration and sign-out supersede the original OIDC/PKCE callback implementation. **[DONE]**
- [x] Dev-only token sign-in (ignored by production builds). **[DONE]**
- [x] Staff-only gate using `/api/v1/me` `accountType`. **[DONE]**
- [x] P0 · 15 Dec — Firebase project `shehnat-staging` with Google sign-in; backend `OIDC_*` and Admin `VITE_FIREBASE_*` configured; deployed at https://staging.algoray.tech (2026-12-10). Backend: config only. **[DONE]**
- [ ] P0 · 15 Dec — TOTP implementation merged (#14); enable Identity Platform, configure TOTP and enforce staff MFA; verify in UAT. **[CONFIG]**
- [x] Session expiry mid-review: a 401 shows sign-in on the same page; typed reasons, check notes, market assessment and exposure limit are kept per tab (cleared on submit and sign-out); sign-in returns to the page it started from. **[DONE]**
- [ ] P0 · 15 Dec — Test the backend's 15-minute token-age rule with Firebase token refresh (UAT A3). The Admin refreshes at the 10-minute threshold. Automated token/session tests passed and merged in PR #18; real Firebase UAT A3 remains open. **[UAT]**
- [ ] P1 · 31 Dec — Permission-aware navigation (server still enforces). **[DEV-PARTIAL]**
- [ ] P1 · 31 Dec — Show the signed-in staff member's name and role. Backend: missing. **[DEV]**

## 3. Review queue (D8)
- [x] Pending approvals list, assign to me, unassign, route by subject type. **[DONE]**
- [x] Subject types shown with product labels ("Deal Broker registration", "Identity KYC"). **[DONE]**
- [x] P0 · 15 Dec — Eligible reviewer picker and reassignment UI. Backend eligible-reviewers endpoint and assignment checks ready (#31, migration 047). **[DONE]** Implemented and merged in PR #35 (724dfe9), Admin CI passed; live UAT separate.
- [ ] P0 · 15 Dec — Verify assignment/unassignment and stale versions in staging; backend regression tests exist. **[UAT]**
- [ ] P1 · 31 Dec — Show requested date, applicant name and step name. Backend: missing. **[DEV]**
- [ ] P1 · 31 Dec — Filters by type and assignment; pagination beyond 100 rows. Backend: missing. **[DEV]**

## 4. Investor KYC review (D2, D3)
- [x] Review detail: submitted details, documents, checks. **[DONE]**
- [x] Secure document open (authenticated blob in a new tab). **[DONE]**
- [x] Record identity, address and sanctions checks. **[DONE]**
- [x] Approve, return or reject with reason and explicit confirmation; reject warns that it is final. **[DONE]**
- [ ] P0 · 15 Dec — Verify Return/resubmit and final Reject end to end in staging. Backend merged (#26); Investor form dependency remains. **[UAT]**
- [x] P0 · 15 Dec — Owner-only reopening with reason: backend migration 041/043 and Admin rejected registrations screen merged (#26/#29); live verification covered by acceptance. **[DONE]**
- [ ] P0 · 15 Dec — Verify the full flow with a synthetic applicant (register → submit KYC → review → approve). Backend: ready. **[UAT]**
- [x] Typed KYC submission: date of birth, nationality and residence by country name, occupation, source of funds, ID type and number, declaration. **[DONE]**
- [ ] P0 · 15 Dec — Verify stale versions, returned/resubmitted applications and denied document access in staging; automated coverage exists, broader races in open PR #30. **[UAT]**
- [ ] P0 · 31 Dec — Show the compliance-check validity window (proposed 24 hours). Backend: policy. **[POLICY]**
- [ ] P0 · 31 Dec — Show approved sanctions/AML screening results; manual checks are attestations only. Backend: missing / policy. **[POLICY]**
- [ ] P1 · 31 Dec — Inline document preview (PDF/image). **[DEV]**
- [ ] P1 · 31 Dec — Review history and audit view per registration. Database history command exists (049); verify API and integrate UI. **[DEV-PARTIAL]**

## 5. Deal Broker registration review (D1, D3, D7)
- [x] Registration detail, documents, decision with exposure limit and trading-verified flag. **[DONE]**
- [x] Screens say "Deal Broker registration"; route `/deal-broker-registrations/:id`. **[DONE]**
- [ ] P0 · 15 Dec — Verify assigned reviewer final approval on staging; backend implementation merged (#31, 044). **[UAT]**
- [x] P0 · 15 Dec — Prefill default Exposure limit and allow owner-only override in Admin. Backend returns exposure capability/default and enforces override rules (#31, 044); current UI still has manual limit input. Include required override reason. **[DONE]** Implemented and merged in PR #35 (724dfe9), Admin CI passed; live UAT separate.
- [x] Typed registration detail: trading name, registration country by name, registration number (or individual trader), activities, experience, previous shipments, declaration. **[DONE]**
- [ ] P0 · 15 Dec — Verify Broker Return/Reject/owner reopen end to end; backend and Admin reopening merged (#26/#29). Broker client remains dependency. **[UAT]**
- [ ] P0 · 15 Dec — Verify the flow end to end with a synthetic Deal Broker. Backend: ready. **[UAT]**
- [ ] P0 · 31 Dec — Confirm the trading verification evidence policy. Backend: policy. **[POLICY]**
- [ ] P1 · 31 Dec — Exposure limit changes with history and Deal Broker suspension/reactivation. Default exposure command exists; per-broker lifecycle UI/API still needed. **[DEV-PARTIAL]**

## 6. Listing review (D2, D4)
- [x] Listings-in-review list with funding target, expected sale and cycle. **[DONE]**
- [x] Listing detail (generic). **[DONE]**
- [x] Listing review: market assessments shown; approve, return or reject. **[DONE]**
- [x] Record a market assessment (market price, outcome, reasoning) on the Listing review screen. Backend: ready. **[DONE]**
- [x] Typed listing detail: terms, parties, plan totals with a mismatch warning, each Shipment's goods and Step plan with costs and required documents; shown on the Listing review screen too. **[DONE]**
- [ ] P0 · 15 Dec — Verify final listing rejection and returned revision resubmission end to end. Database/API merged (#27/#31); broker client dependency remains. **[UAT]**
- [ ] P0 · 15 Dec — Verify approval end to end, including the "effective financial rule + acceptable assessment" refusal and escrow creation. Backend: ready. **[UAT]**
- [x] P0 · 15 Dec — Secure listing evidence access. Migration 052, authenticated binary endpoint, Admin download controls and database/API regression tests authored; CI pending. **[DONE]** PR #41 merged (2a4f26d), all four CI workflows passed; staging UAT remains separate.
- [ ] P0 · 31 Dec — Revised terms UI and Broker acceptance/decline; backend supports three financial terms, not arbitrary term edits. Confirm remaining scope. **[DEV-PARTIAL]**
- [ ] P0 · 31 Dec — Buyer and supplier verification. Backend: missing. **[DEV]**

## 7. Shareholders (D6)
- [x] P0 · 15 Dec — Owner marks an approved Investor or Deal Broker account as a Shareholder (and unmarks). Designation, revocation, suspension and restoration; scoped Admin UI/API and unchanged ledger regression verified in merged PR #44 (migration 059). **[DONE]**
- [x] P0 · 15 Dec — During Listing review, record that the Buyer is a Shareholder and which one. Owner selection, current revision eligibility, versioning and audit verified in merged PR #44. **[DONE]**
- [ ] P0 · 15 Dec — Owner or finance sets a Deposit waiver during Listing review; locked on approval; stand-in treasury Contribution when the Listing goes live. Non-executable review authorization merged in PR #44; locking and stand-in execution remain open, policy gated. **[DEV-PARTIAL]**
- [ ] P0 · 15 Dec — Show "Shareholder Listing" and "deposit waived" clearly on review and listing screens. Review and queue indicators merged in PR #44; actual locked waiver and full listing detail verification remain open. **[DEV-PARTIAL]**
- [ ] P0 · 15 Dec — Approve and fund a Shareholder Listing end to end in staging. Backend: missing (lift the "shareholder and waiver rules not activated" gate in staging only). **[DEV]**
- [ ] P0 · release gate — Keep the production gate closed until the Shareholder share (75%), Reserve fund (25%) and stand-in (20%) rules and the Sharia view are signed off. Backend: policy. **[POLICY]**
- [ ] P1 · 31 Dec — Resale to a Shareholder: owner approval with market-price check. Backend: missing. **[DEV]**

## 8. Master data and settings (D9)
- [x] P0 · 15 Dec — Owner blocked-country editor. Backend read/add/revoke commands and API ready (#31, 045). **[DONE]** PR #37 merged (35a4eaf), Admin CI passed; staging acceptance remains separate.
- [x] P0 · 15 Dec — Owner prohibited goods editor. Backend API ready (#31, 045). **[DONE]** PR #37 merged (35a4eaf), Admin CI passed; staging acceptance remains separate.
- [x] P0 · 15 Dec — Owner product category editor. Backend API ready (#31, 045). **[DONE]** PR #37 merged (35a4eaf), Admin CI passed; staging acceptance remains separate.
- [x] P0 · 15 Dec — Owner default Exposure limit editor. Backend versioned PATCH API ready (#31, 044). **[DONE]** PR #37 merged (35a4eaf), Admin CI passed; staging acceptance remains separate.
- [x] Read-only settings view grouped by category; nav link shown only with `settings.manage`. Backend: ready. **[DONE]**
- [ ] P1 · 31 Dec — Money rules (Shareholder share, Reserve fund, stand-in %, deposit timeout) change only by proposing and approving a new financial rule version. Backend: missing / policy. **[DEV]**
- [ ] P1 · 31 Dec — Expense categories, workflow and Step plan template publication. Backend: missing. **[DEV-PARTIAL]**

## 9. Staff accounts (D10)
- [x] P0 · 15 Dec — Audited staff provisioning CLI bound to Firebase identities (`oidc_issuer`, `oidc_subject`) with owner/reviewer/operations/finance roles, dry-run, role/status changes and audit log. PR #15 merged after CI; real operator provisioning/UAT remains separate. **[DONE]**
- [ ] P1 · 31 Dec — Owner staff/role management UI. Provision/status database commands exist (047); verify API coverage and complete role grant/revoke integration. **[DEV-PARTIAL]**

## 10. Treasury and finance (31 Dec)
- [ ] P1 · 31 Dec — Overdue funding queue and treasury requests. Backend: ready. **[DEV-PARTIAL]**
- [ ] P1 · 31 Dec — Treasury decision and execution with maker-checker and replay-safe idempotency. Backend: ready; gated off in production. **[DEV-PARTIAL]**
- [ ] P1 · 31 Dec — Overrun fill requests (ops) and approvals (finance or owner). Backend: missing. **[DEV]**
- [ ] P1 · 31 Dec — Treasury and Reserve fund balances, exposure, funding history and reconciliation. Backend: missing. **[DEV-PARTIAL]**
- [ ] P1 · 31 Dec — Withdrawal approvals (finance; owner at USD 10,000 and above) and Cancelled-listing refunds. Backend: missing. **[DEV]**
- [ ] P1 · 31 Dec — Settlement review: proposed by ops, approved by a different staff member (finance or owner), or sent back with a reason. Backend: missing / policy. **[DEV]**

## 11. Operations (31 Dec)
- [ ] P1 · 31 Dec — Step assignment, state changes, verification, required documents and skip approvals. Backend: missing. **[DEV]**
- [ ] P1 · 31 Dec — Live Step plan changes (reviewer approval; finance for cost changes) and unplanned Step costs. Backend: missing. **[DEV]**
- [ ] P1 · 31 Dec — Sale proceeds, shortfalls and finance approval to use proceeds for later Shipments. Backend: missing. **[DEV]**
- [ ] P1 · 31 Dec — Write-off and Resale proposals (ops) and approvals (a different staff member). Backend: missing / policy. **[DEV]**
- [ ] P1 · 31 Dec — Late and Overdue flags, Timeline view and operations dashboard. Backend: missing. **[DEV]**

## 12. IAM and audit (31 Dec)
- [ ] P1 · 31 Dec — Audit log search and export (owner). Backend: missing. **[DEV-PARTIAL]**
- [ ] P1 · 31 Dec — Staff notification inbox. Backend: missing. **[DEV]**

## 13. Staging, quality and acceptance (D13, D14)
- [ ] P0 · 15 Dec — Staging: Supabase Postgres (dedicated staging project) for the database; Docker backend on the existing demo server; Admin static build on the same origin; TLS; strict CSP allowing Google/Firebase sign-in. Staging is live on PostgreSQL 17 (migrations through 039); do not re-run migrations. *Progress 2026-12-10: Google/Firebase sign-in confirmed by operator; read-only catalog checks passed for restricted login shehnat_api (including inherited privileges), anon/authenticated public relations and public SECURITY DEFINER functions; both funding gates false. Baseline CSP/anti-framing merged in PR #14; full CSP and public-origin verification pending. Real ClamAV probe merged in PR #17, not yet deployed. Data API setting, shared-host Docker risk and actual runtime TLS evidence remain open.* **[CONFIG]**
- [ ] P0 · 15 Dec — Seed staging with synthetic data only; never real money. **[CONFIG]**
- [x] Accessibility in code: focus moves to the page heading on navigation; queue and document buttons name their item; amount fields link their error with `aria-invalid` and `aria-describedby`. **[DONE]**
- [ ] P0 · 15 Dec — Accessibility check on staging: keyboard-only, screen reader and contrast (UAT H1, H2). **[UAT]**
- [ ] P0 · 15 Dec — Browser check: current Chrome, Edge, Safari and Firefox on desktop. **[UAT]**
- [x] UAT scenarios for each 15 Dec flow, including a Shareholder Listing: [docs/uat-scenarios.md](docs/uat-scenarios.md). **[DONE]**
- [ ] P0 · 15 Dec — Run the UAT scenarios on staging and get signed acceptance. **[UAT]**
- [x] Short reviewer guide (Return vs Reject, assignment, Shareholder recording): [docs/reviewer-guide.md](docs/reviewer-guide.md). **[DONE]**
- [ ] P1 · 31 Dec — Production deployment, runbook and rollback for the Admin. **[CONFIG]**
- [ ] P1 — Arabic localization and RTL verification. **[DEV]**
- [ ] P2 — Saved filters, keyboard shortcuts, bulk actions. **[DEV]**

## Backend work the 15 Dec Admin depends on
Handed off to the backend session in the root [TASKS.md](../../TASKS.md) section 12b; the Admin session does not change `production/backend` or `database/`.
1. Reject final / Return resubmittable for registrations and Listings; owner-only reopen.
2. Reviewer final approval of Deal Broker registrations; seeded and readable default Exposure limit; owner-only override.
3. Active reviewers list endpoint.
4. Shareholder marking, Shareholder Buyer, Deposit waiver APIs; lift the Shareholder/waiver gate in staging only.
5. Owner CRUD for blocked countries, prohibited goods, categories, default Exposure limit.
6. Staff seeding script bound to Firebase identities; staff MFA (Identity Platform).
7. Staging: Supabase Postgres database, Docker backend on the demo server.
8. Response schemas on routes so API types can be generated (registration and listing detail are typed by hand from the handlers for now).

## Counts
Actual checklist items: 102 (excluding the two status-convention examples). Done 42; open 60 (36 development, including 12 partial; 16 UAT; 4 configuration/deployment; 4 policy). Due 15 Dec: 22 open (4 DEV, 15 UAT, 3 CONFIG). Due 31 Dec: 34 open (29 DEV, 1 UAT, 1 CONFIG, 3 POLICY). Later/release: 4 (3 DEV, 1 POLICY).

### Task 01 security execution checkpoint (2026-12-10)

| ID | Evidence / outstanding acceptance |
|---|---|
| SEC-001 / 002 | Read-only staging catalog checks passed for restricted role and public grants. |
| SEC-003 | Confirm Supabase Data API disabled in console. |
| SEC-004 | Catalog restrictions passed; runtime TLS and connection identity verification merged in PR #20 (b216d8c), all CI passed; actual staging deployment evidence pending. |
| SEC-005 | Identity Platform/TOTP provider setup pending. |
| SEC-006 / 007 / 008 / 011 | PR #14 merged (605fd33), CI passed; live MFA enablement and security headers UAT pending. |
| SEC-009 | PR #18 merged (307a3db), CI passed; real session refresh/recovery UAT pending. Additional staff cache/draft isolation and stale-request handling merged in PR #24 (f466c31), Admin CI passed; browser UAT pending. |
| SEC-010 | PR #17 merged (25820b5), CI passed; real scanner and authenticated upload UAT pending. |
| SEC-012 | PR #15 merged (803ddc3), CI passed; operator UID verification and actual synthetic staff provisioning pending. |
| SEC-013 | Both finance funding gates verified false in staging; no changes. |
| SEC-014 | Automated public security acceptance script, regression tests and manual sign-off runbook merged in PR #22 (eea1471), CI passed; deployment and reviewer sign-off pending. See [staging security acceptance](../staging/SECURITY_ACCEPTANCE.md). |

### Task 02 registration lifecycle checkpoint (2026-12-10)

APR-001–005: migration 041 and owner-only `POST /api/v1/staff/registrations/:id/reopen` authored, with disposable DB smoke tests. Returns can be resubmitted; rejection requires explicit owner reopening, with reason, version checks and audit. Duplicate unresolved applications blocked. Legacy duplicate histories require reconciliation before migration. CI and deployment pending; listing lifecycle and Admin/Investor UI integration remain open. Task 01 live acceptance remains open.

APR-001–005 merged in PR #26 (504734a), all four CI workflows passed after correcting JWT test timing. APR-006–007: migration 042, listing status guards, returned-only reopen, terms response changes and database/backend regression tests authored; CI and merge pending. Treasury and financial approval guards retained. No live migrations applied. Admin actions, client contracts and final concurrency/UAT remain open.

APR-006–007 merged in PR #27 (c18c04c), all four CI workflows passed. APR-008–009 partial: owner-only rejected registration discovery and reopening screen, participant decision reason contract, Investor KycApplication action predicates, and API regression tests authored. CI pending; full Investor form/status integration and Deal Broker app UI not yet complete. APR-010 concurrency and live UAT pending. No live migration applied.

## Reconciliation and prioritized execution plan — 2026-12-10

Baseline main `f66edd3e5346640ba5d4a2bcb639d88c9fac9b92`, PR #31 merged (backend build/integration, database validation, adapter unit CI passed). Migrations 041–049 exist in main; actual staging last reported through 039, not reverified. PR #30 open; exclude unmerged work from completion. Earlier checkpoint notes above are historical, not current status. DONE means original item implemented at its stated scope, not live acceptance. UAT includes cross-client acceptance dependencies; CONFIG includes environment operations; DEV-PARTIAL means some supporting implementation exists, not a completed UI. Counts include milestone acceptance and the React decision, not the appended historical subtask IDs, and each row has one primary category to avoid double counting. No milestone scope removed.

### 15 December — dependency order (five calendar days remaining)
1. Dec 10–11: verify PR #30 and reconcile with #31; pin reproducible npm dependencies; integrate default exposure/owner override reason and eligible reviewer picker (backend 044/047); run restricted-runtime tests.
2. Dec 11–12: owner master-data editors (blocked countries, prohibited goods, product categories, default exposure); secure listing evidence download with scope, audit and scan enforcement. Integrate existing APIs, add version/conflict handling.
3. Dec 12–13: shareholder marking, buyer selection, deposit waiver, badges and stand-in treasury staging-only flow. Confirm financial and Sharia requirements with owner before activation; retain production gates. This is critical path and schedule risk, not approved policy.
4. Dec 13–14: controlled staging deployment plan: backup, migration preflight/reconciliation, apply only missing migrations after explicit approval, strict runtime TLS, Data API off, Identity Platform/TOTP and CSP checks, scanner probe, synthetic staff/applicant data. Coordinate Investor KYC and Broker client submission readiness separately.
5. Dec 14–15: synthetic end-to-end registration/listing/shareholder tests, stale/denied access, assignment, MFA/session isolation, keyboard/screen reader/contrast, browser matrix, fix blockers, obtain explicit acceptance. No acceptance claims before evidence.

### 31 December — dependency order
- Dec 16–19: staff IAM UI, role-aware navigation, review history, queue metadata/filter/pagination, component tests, API schemas, support request IDs; revised terms UI and evidence preview. Confirm AML/trading evidence validity policy.
- Dec 20–23: treasury queue/decisions, balances and reconciliation, overrun/withdrawal/refunds and settlement workflow; financial-rule publication, expenses/workflow/step templates; buyer/supplier verification. Secure policy-dependent execution behind gates.
- Dec 24–27: operations step assignment/verification/skip, live plan amendments, costs, proceeds/shortfalls, write-off/resale, timeline/dashboard; audit export and notification inbox; per-broker exposure and suspension.
- Dec 28–31: cross-role UAT, replay/concurrency/rollback tests, deployment runbook and release sign-off; production financial gates remain closed without required approvals. Arabic, optional enhancements and React migration decision are later items.

Dates are target sequencing, not capacity-validated estimates. Five days to first milestone and shareholder/backend/client dependencies create substantial schedule risk; owner must explicitly approve any scope change. No staging change made by this reconciliation.

### Task 03/04 implementation checkpoint
ManagerReviewPage now displays the backend default exposure and setting version, limits explicit overrides to server-authorized owners, validates amounts and evidence verification, and requires a reason for overrides. ApprovalsPage now retrieves eligible reviewers per request, supports explicit reassignment with optional reason, rejects stale selection versions and refreshes the queue after assignment attempts. Policy regression tests added; Admin CI and live UAT pending. Keep original checklist counts until CI and merge confirm completion. PR #30 tracker conflict persists, no fresh CI reported; do not merge until resolved. No live migrations/deployment.

### Task 05 checkpoint
PR #35 merged after Admin CI passed (724dfe9); exposure and eligible reviewer UI development complete, live acceptance open. PR #30 preserved on clean replacement PR #36 based on latest main, awaiting fresh CI and Flutter verification. Task 05: owner master-data panels for country restrictions (add/revoke), prohibited goods (add/edit/deactivate), product categories (add/edit/deactivate, parent, sort, immutable code), default exposure (exact cents, versioned PATCH); mandatory reasons, pagination, optimistic version checks and regression tests authored. CI pending. Parent selector currently limited to current page plus existing parent; unsafe JSON numeric exposure displayed as unavailable rather than rounded. No live migrations or deployment.

### Task 06 checkpoint
PR #36 merged (9c2b5e6), backend CI passed; superseded PR #30 closed. Flutter validation remains separate. PR #37 merged (35a4eaf), four master-data items reconciled. Task 06 migration 052 limits metadata and download to authorized current review and clean, active, owned linked evidence; binary API validates decrypted size/hash, transactional audit and no-store/attachment/nosniff headers; Admin attachment download controls and disposable DB/API regression tests authored. CI pending; do not count as completed until verified and merged. Pending-scan test covers unlinked evidence (linking non-clean files is prohibited by existing guards); live scanner UAT pending. No live migrations or deployments.

### Task 07 checkpoint
PR #44 merged (7cbcdba), all four CI workflows passed at 083f7ac. Migration 059; designation, revocation, suspension/restoration, scoped read models, Buyer selection, non-executable waiver authorization, review/queue indicators, audit and version controls verified in CI. Ledger account, balance and journal snapshots unchanged across tested Shareholder lifecycle. Two original checklist items completed; waiver locking/stand-in and final listing-detail indicators remain partial. Staging UAT and policy acceptance open. No live migrations, deployment or funding activation.

### Tasks 62–64 — classification correction (draft)
Migration 062 adds manager-only classification, permits the same eligible party as Buyer and Deal Broker, preserves owner/finance authorization and explicitly blocks manager-only approval until funding policy is implemented. Scoped review/listing detail flags and Admin indicators updated; synthetic SQL regression authored. Immutable waiver locking, atomic treasury stand-in, approved-state privacy projections, concurrent funding regression and staging UAT remain open. No completion count changed. No live migration or gate changes.

### Tasks 62–64 — atomic funding draft
Migration 063 authors immutable approved Shareholder terms, explicitly approved rule parameters (basis points; no default or fractional-cent rounding), disabled gate, independent waiver authorization, stand-in through the existing ledger and funding requests, anonymous approved disclosures and rollback-based regression. Scoped approved staff detail is limited to the original reviewer/owner authorization predicate. CI and concurrency/HTTP/UI acceptance are pending; no checklist completion or live changes.

Concurrent disposable restricted-role approval test and gate-aware review/confirmation/read models authored; original source refund path and zero manager deposit for waived Listings integrated. Fresh CI and browser/HTTP acceptance remain open.
