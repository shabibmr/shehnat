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
- [ ] P0 · 15 Dec — Minimal Admin delivered and accepted in staging (D11): sections 1–9 P0 items.
- [ ] P0 · 31 Dec — Complete Admin delivered and accepted.
- [ ] P1 — Revisit the interim React stack decision (D5) once the Flutter apps exist; keep or migrate.

## 1. Foundation and tooling
- [x] React 19 + Vite + strict TypeScript project, router, React Query, dev API proxy.
- [x] Fetch client with bearer token, `{code, requestId}` error mapping and plain-language messages.
- [x] BigInt cents formatting and dollar-to-cents input; unit tests passing.
- [x] Brand tokens from `docs/design-system`, logical CSS (RTL-ready), reduced-motion fallback, status shown as words.
- [x] Type-check, unit tests and production build pass locally.
- [ ] P0 · 15 Dec — Run the Admin against a local backend + PostgreSQL 18 with seeded staff; fix integration issues.
- [ ] P0 · 15 Dec — Commit a lockfile: the root `.gitignore` excludes `package-lock.json`; change it together with the backend.
- [x] CI workflow `production-admin.yml`: install, typecheck, test, build on changes to `production/admin/**` (uses `npm install` until a lockfile is committed; not yet run on GitHub).
- [ ] P0 · 15 Dec — Merge `feat/admin-web-scaffold` after review.
- [ ] P1 · 31 Dec — Generate API types (`npm run gen:api`) once routes declare response schemas. Backend: missing.
- [ ] P1 · 31 Dec — Component tests for the decision form, queue and error states; end-to-end tests for the main review flows.
- [ ] P1 · 31 Dec — Client error reporting with request IDs for support.

## 2. Sign-in and access (D12)
- [x] OIDC authorization code + PKCE, silent renew, sign-out, `/callback` route.
- [x] Dev-only token sign-in (ignored by production builds).
- [x] Staff-only gate using `/api/v1/me` `accountType`.
- [x] P0 · 15 Dec — Firebase project `shehnat-staging` with Google sign-in; backend `OIDC_*` and Admin `VITE_FIREBASE_*` configured; deployed at https://staging.algoray.tech (2026-12-10). Backend: config only.
- [ ] P0 · 15 Dec — Enforce MFA for staff (needs the Firebase Identity Platform upgrade) and verify it in UAT.
- [x] Session expiry mid-review: a 401 shows sign-in on the same page; typed reasons, check notes, market assessment and exposure limit are kept per tab (cleared on submit and sign-out); sign-in returns to the page it started from.
- [ ] P0 · 15 Dec — Test the backend's 15-minute token-age rule with Firebase token refresh (UAT A3). The Admin refreshes at the 10-minute threshold. Automated token/session tests passed and merged in PR #18; real Firebase UAT A3 remains open.
- [ ] P1 · 31 Dec — Permission-aware navigation (server still enforces).
- [ ] P1 · 31 Dec — Show the signed-in staff member's name and role. Backend: missing.

## 3. Review queue (D8)
- [x] Pending approvals list, assign to me, unassign, route by subject type.
- [x] Subject types shown with product labels ("Deal Broker registration", "Identity KYC").
- [ ] P0 · 15 Dec — Assign to another active reviewer or the owner, with a picker. Backend: ready (`assigneeId`) + missing (active reviewers list endpoint).
- [ ] P0 · 15 Dec — Verify assign/unassign and `stale_version` handling against the backend.
- [ ] P1 · 31 Dec — Show requested date, applicant name and step name. Backend: missing.
- [ ] P1 · 31 Dec — Filters by type and assignment; pagination beyond 100 rows. Backend: missing.

## 4. Investor KYC review (D2, D3)
- [x] Review detail: submitted details, documents, checks.
- [x] Secure document open (authenticated blob in a new tab).
- [x] Record identity, address and sanctions checks.
- [x] Approve, return or reject with reason and explicit confirmation; reject warns that it is final.
- [ ] P0 · 15 Dec — Reject is final and Return allows resubmission, end to end. Backend: missing (current reject semantics to be changed to match GLOSSARY.md).
- [ ] P0 · 15 Dec — Owner-only reopen of a rejected registration, with a reason. Backend: missing.
- [ ] P0 · 15 Dec — Verify the full flow with a synthetic applicant (register → submit KYC → review → approve). Backend: ready.
- [x] Typed KYC submission: date of birth, nationality and residence by country name, occupation, source of funds, ID type and number, declaration.
- [ ] P0 · 15 Dec — Test stale versions, returned and resubmitted applications, and denied document access.
- [ ] P0 · 31 Dec — Show the compliance-check validity window (proposed 24 hours). Backend: policy.
- [ ] P0 · 31 Dec — Show approved sanctions/AML screening results; manual checks are attestations only. Backend: missing / policy.
- [ ] P1 · 31 Dec — Inline document preview (PDF/image).
- [ ] P1 · 31 Dec — Review history and audit view per registration. Backend: missing.

## 5. Deal Broker registration review (D1, D3, D7)
- [x] Registration detail, documents, decision with exposure limit and trading-verified flag.
- [x] Screens say "Deal Broker registration"; route `/deal-broker-registrations/:id`.
- [ ] P0 · 15 Dec — Any assigned reviewer can give final approval (no owner-only step). Backend: missing (change from the proposed owner-only approval).
- [ ] P0 · 15 Dec — Prefill the platform default Exposure limit on approval; only the owner can edit it. Backend: missing (seed `manager.default_exposure_limit`; let approvers read it; owner-only override).
- [x] Typed registration detail: trading name, registration country by name, registration number (or individual trader), activities, experience, previous shipments, declaration.
- [ ] P0 · 15 Dec — Reject final / Return / owner-only reopen, as in section 4. Backend: missing.
- [ ] P0 · 15 Dec — Verify the flow end to end with a synthetic Deal Broker. Backend: ready.
- [ ] P0 · 31 Dec — Confirm the trading verification evidence policy. Backend: policy.
- [ ] P1 · 31 Dec — Exposure limit changes with history; Deal Broker suspension and reactivation. Backend: missing.

## 6. Listing review (D2, D4)
- [x] Listings-in-review list with funding target, expected sale and cycle.
- [x] Listing detail (generic).
- [x] Listing review: market assessments shown; approve, return or reject.
- [x] Record a market assessment (market price, outcome, reasoning) on the Listing review screen. Backend: ready.
- [x] Typed listing detail: terms, parties, plan totals with a mismatch warning, each Shipment's goods and Step plan with costs and required documents; shown on the Listing review screen too.
- [ ] P0 · 15 Dec — Reject is final (Deal Broker lists again from scratch); Return allows edit and resubmit. Backend: missing.
- [ ] P0 · 15 Dec — Verify approval end to end, including the "effective financial rule + acceptable assessment" refusal and escrow creation. Backend: ready.
- [ ] P0 · 15 Dec — Secure listing evidence access. Backend: missing.
- [ ] P0 · 31 Dec — Revised terms: reviewer edits any term, Deal Broker accepts or declines (declined = Returned). Backend: ready (`POST /staff/listing-reviews/:id/terms-offer`, on main since 2026-12-10); kept at 31 Dec by decision.
- [ ] P0 · 31 Dec — Buyer and supplier verification. Backend: missing.

## 7. Shareholders (D6)
- [ ] P0 · 15 Dec — Owner marks an approved Investor or Deal Broker account as a Shareholder (and unmarks). Backend: missing.
- [ ] P0 · 15 Dec — During Listing review, record that the Buyer is a Shareholder and which one. Backend: missing.
- [ ] P0 · 15 Dec — Owner or finance sets a Deposit waiver during Listing review; locked on approval; stand-in treasury Contribution when the Listing goes live. Backend: missing.
- [ ] P0 · 15 Dec — Show "Shareholder Listing" and "deposit waived" clearly on review and listing screens.
- [ ] P0 · 15 Dec — Approve and fund a Shareholder Listing end to end in staging. Backend: missing (lift the "shareholder and waiver rules not activated" gate in staging only).
- [ ] P0 · release gate — Keep the production gate closed until the Shareholder share (75%), Reserve fund (25%) and stand-in (20%) rules and the Sharia view are signed off. Backend: policy.
- [ ] P1 · 31 Dec — Resale to a Shareholder: owner approval with market-price check. Backend: missing.

## 8. Master data and settings (D9)
- [ ] P0 · 15 Dec — Owner edits blocked countries (audited, versioned). Backend: missing.
- [ ] P0 · 15 Dec — Owner edits the prohibited goods list. Backend: missing.
- [ ] P0 · 15 Dec — Owner edits product categories. Backend: missing.
- [ ] P0 · 15 Dec — Owner edits the default Exposure limit. Backend: missing.
- [x] Read-only settings view grouped by category; nav link shown only with `settings.manage`. Backend: ready.
- [ ] P1 · 31 Dec — Money rules (Shareholder share, Reserve fund, stand-in %, deposit timeout) change only by proposing and approving a new financial rule version. Backend: missing / policy.
- [ ] P1 · 31 Dec — Expense categories, workflow and Step plan template publication. Backend: missing.

## 9. Staff accounts (D10)
- [x] P0 · 15 Dec — Audited staff provisioning CLI bound to Firebase identities (`oidc_issuer`, `oidc_subject`) with owner/reviewer/operations/finance roles, dry-run, role/status changes and audit log. PR #15 merged after CI; real operator provisioning/UAT remains separate.
- [ ] P1 · 31 Dec — Owner UI: create staff, grant and revoke roles, disable and suspend. Backend: missing.

## 10. Treasury and finance (31 Dec)
- [ ] P1 · 31 Dec — Overdue funding queue and treasury requests. Backend: ready.
- [ ] P1 · 31 Dec — Treasury decision and execution with maker-checker and replay-safe idempotency. Backend: ready; gated off in production.
- [ ] P1 · 31 Dec — Overrun fill requests (ops) and approvals (finance or owner). Backend: missing.
- [ ] P1 · 31 Dec — Treasury and Reserve fund balances, exposure, funding history and reconciliation. Backend: missing.
- [ ] P1 · 31 Dec — Withdrawal approvals (finance; owner at USD 10,000 and above) and Cancelled-listing refunds. Backend: missing.
- [ ] P1 · 31 Dec — Settlement review: proposed by ops, approved by a different staff member (finance or owner), or sent back with a reason. Backend: missing / policy.

## 11. Operations (31 Dec)
- [ ] P1 · 31 Dec — Step assignment, state changes, verification, required documents and skip approvals. Backend: missing.
- [ ] P1 · 31 Dec — Live Step plan changes (reviewer approval; finance for cost changes) and unplanned Step costs. Backend: missing.
- [ ] P1 · 31 Dec — Sale proceeds, shortfalls and finance approval to use proceeds for later Shipments. Backend: missing.
- [ ] P1 · 31 Dec — Write-off and Resale proposals (ops) and approvals (a different staff member). Backend: missing / policy.
- [ ] P1 · 31 Dec — Late and Overdue flags, Timeline view and operations dashboard. Backend: missing.

## 12. IAM and audit (31 Dec)
- [ ] P1 · 31 Dec — Audit log search and export (owner). Backend: missing.
- [ ] P1 · 31 Dec — Staff notification inbox. Backend: missing.

## 13. Staging, quality and acceptance (D13, D14)
- [ ] P0 · 15 Dec — Staging: Supabase Postgres (dedicated staging project) for the database; Docker backend on the existing demo server; Admin static build on the same origin; TLS; strict CSP allowing Google/Firebase sign-in. Staging is live on PostgreSQL 17 (migrations through 039); do not re-run migrations. *Progress 2026-12-10: Google/Firebase sign-in confirmed by operator; read-only catalog checks passed for restricted login shehnat_api (including inherited privileges), anon/authenticated public relations and public SECURITY DEFINER functions; both funding gates false. Baseline CSP/anti-framing merged in PR #14; full CSP and public-origin verification pending. Real ClamAV probe merged in PR #17, not yet deployed. Data API setting, shared-host Docker risk and actual runtime TLS evidence remain open.*
- [ ] P0 · 15 Dec — Seed staging with synthetic data only; never real money.
- [x] Accessibility in code: focus moves to the page heading on navigation; queue and document buttons name their item; amount fields link their error with `aria-invalid` and `aria-describedby`.
- [ ] P0 · 15 Dec — Accessibility check on staging: keyboard-only, screen reader and contrast (UAT H1, H2).
- [ ] P0 · 15 Dec — Browser check: current Chrome, Edge, Safari and Firefox on desktop.
- [x] UAT scenarios for each 15 Dec flow, including a Shareholder Listing: [docs/uat-scenarios.md](docs/uat-scenarios.md).
- [ ] P0 · 15 Dec — Run the UAT scenarios on staging and get signed acceptance.
- [x] Short reviewer guide (Return vs Reject, assignment, Shareholder recording): [docs/reviewer-guide.md](docs/reviewer-guide.md).
- [ ] P1 · 31 Dec — Production deployment, runbook and rollback for the Admin.
- [ ] P1 — Arabic localization and RTL verification.
- [ ] P2 — Saved filters, keyboard shortcuts, bulk actions.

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
Done 31 · Open 73: P0 due 15 Dec 34 · P0 due 31 Dec 6 · release gate 1 · P1 30 · P2 1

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

APR-008 owner reopening UI and APR-009 API contracts merged in PR #29 (3df5511), four reported CI workflows passed; Flutter CI not reported. Investor status screen now loads authenticated identity application records and participant reasons, with refresh and status messages; full document upload/submission form and Deal Broker UI remain open. APR-010 concurrent duplicate decision, reopen and resubmit API tests authored, CI pending. Task 01 live acceptance and migrations 041–043 deployment remain open. No live changes.
