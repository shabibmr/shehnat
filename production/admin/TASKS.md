# SHEHNAT Admin App — Task Tracker

Last updated: 2026-12-10. Derived from the root [TASKS.md](../../TASKS.md) at `b6d1014`; scaffold commit `cb4a47f` on `feat/admin-web-scaffold`.
Scope: the staff Admin web app in `production/admin` (React + Vite + TypeScript). Backend, database and policy work appear here only as dependencies; the root TASKS.md remains the master tracker.

## Status convention
- [x] built in the Admin. It is **not** verified against a running backend unless the line says so.
- [ ] remaining work.
- P0 = needed for the milestone or a release blocker; P1 = complete Admin; P2 = later.
- **Backend:** `ready` = the endpoint exists in `production/backend`; `missing` = the endpoint must be built first; `policy` = waits on a business, legal or Sharia decision.

## Milestones
- [ ] P0 Minimal Admin delivered and accepted by **15 Dec 2026**: login/MFA, KYC review, assignment/checks/decision, manager registration, listing review, master data.
- [ ] P0 Complete Admin delivered and accepted by **31 Dec 2026**.
- [ ] P0 Confirm the stack decision (React web for Admin, Flutter for Investor and Deal Broker) with the project owner; the root tracker says "Admin App (web)" and also lists Flutter clients.

## 1. Foundation and tooling
- [x] React 19 + Vite + strict TypeScript project, router, React Query, dev API proxy.
- [x] Fetch client with bearer token, `{code, requestId}` error mapping and plain-language messages.
- [x] BigInt cents formatting and dollar-to-cents input; 6 unit tests passing.
- [x] Brand tokens from `docs/design-system`, logical CSS (RTL-ready), reduced-motion fallback, status shown as words.
- [x] Type-check, unit tests and production build pass locally.
- [ ] P0 Run the Admin against a local backend + PostgreSQL 18 with seeded staff; fix integration issues.
- [ ] P0 Commit a lockfile: the root `.gitignore` excludes `package-lock.json`; agree a change with the backend (root task "Pin dependency lockfile").
- [ ] P0 CI workflow: `npm ci`, typecheck, test, build on changes to `production/admin/**`.
- [ ] P0 Merge `feat/admin-web-scaffold` after review.
- [ ] P1 Generate API types with `npm run gen:api` once backend routes declare response schemas. Backend: missing (response schemas; root task "OpenAPI coverage and client generation").
- [ ] P1 Component tests (React Testing Library) for the decision form, queue and error states; end-to-end tests (Playwright) for the main review flows.
- [ ] P1 Client error reporting and request-ID display for support.

## 2. Sign-in and access
- [x] OIDC authorization code + PKCE, silent renew, sign-out, `/callback` route.
- [x] Dev-only token sign-in (ignored by production builds).
- [x] Staff-only gate using `/api/v1/me` `accountType`.
- [ ] P0 Configure the real OIDC provider and client; test token issuer, audience and 15-minute token age against the backend. Backend: policy (provider not chosen).
- [ ] P0 Enforce staff MFA at the provider and verify it in UAT. Backend: policy.
- [ ] P0 Handle session expiry mid-review without losing typed reasons and notes.
- [ ] P1 Permission-aware navigation: hide screens the staff member's permissions do not cover (server still enforces).
- [ ] P1 Show the signed-in staff member's name and role. Backend: missing (`/me` returns only IDs and permissions).

## 3. Review queue
- [x] Pending approvals list, assign to me, unassign, route by subject type.
- [ ] P0 Verify assign/unassign and `stale_version` handling against the backend.
- [ ] P1 Show requested date, applicant name and step name. Backend: missing (queue returns IDs only).
- [ ] P1 Filters by type and assignment, pagination beyond 100 rows. Backend: missing.
- [ ] P1 Assign to another reviewer and owner override. Backend: ready (`assigneeId`); needs a staff list (missing).

## 4. Investor KYC review
- [x] Review detail: submitted details, documents, checks.
- [x] Secure document open (authenticated blob in a new tab).
- [x] Record identity, address and sanctions checks.
- [x] Approve, return or reject with reason and explicit confirmation.
- [ ] P0 Verify the full flow with a synthetic applicant (register → submit KYC → review → approve). Backend: ready.
- [ ] P0 Type and lay out the decrypted submission fields properly instead of a generic list.
- [ ] P0 Test stale versions, returned and resubmitted applications, and denied document access.
- [ ] P0 Show the compliance-check validity window and expiry (proposed 24 hours). Backend: policy.
- [ ] P0 Integrate approved sanctions/AML screening results when available; manual checks are attestations only. Backend: missing / policy.
- [ ] P1 Inline document preview (PDF/image) instead of a new tab.
- [ ] P1 Review history and audit view per application. Backend: missing.

## 5. Manager / Deal Broker onboarding review
- [x] Application detail (generic), documents, decision with exposure limit and trading-verified flag.
- [ ] P0 Confirm what Deal Broker means relative to the manager role. Backend: policy.
- [ ] P0 Type the manager application detail and show it properly. Backend: ready (shape to be documented).
- [ ] P0 Confirm approval authority (proposed owner-only final approval) and whether exposure limit and trading verification are required on approve. Backend: policy.
- [ ] P0 Verify the flow end to end with a synthetic manager. Backend: ready.
- [ ] P1 Exposure limit amendments with history, manager suspension and reactivation. Backend: missing.

## 6. Listing review
- [x] Listings-in-review list with funding target, expected sale and cycle.
- [x] Listing detail (generic).
- [x] Listing review: market assessments shown, approve/return/reject.
- [ ] P0 Record a market assessment from the Admin. Backend: ready (`POST /staff/listing-reviews/:id/assessment`).
- [ ] P0 Proper listing detail: terms, shipments, items, steps, costs, evidence requirements, totals. Backend: ready (shape to be typed).
- [ ] P0 Verify approval end to end, including the "effective financial rule + acceptable assessment" refusal and escrow creation. Backend: ready.
- [ ] P0 Reviewer-proposed revised terms and manager acceptance status. Backend: missing.
- [ ] P0 Secure listing evidence access and buyer/supplier verification. Backend: missing.
- [ ] P1 Shareholder buyer/manager flags, deposit waiver proposals and market price checks. Backend: policy.

## 7. Master data and settings
- [ ] P0 Settings view (read-only). Backend: ready (`GET /staff/settings`).
- [ ] P0 Countries and product categories views. Backend: ready (public `meta` reads).
- [ ] P1 Master data CRUD: categories, expense categories, country restrictions, settings edits with versioning. Backend: missing.
- [ ] P1 Workflow and shipment template publication. Backend: missing.

## 8. Treasury and finance (complete Admin)
- [ ] P1 Overdue funding queue and treasury requests list. Backend: ready (`/staff/treasury/overdue`, `/staff/treasury/requests`).
- [ ] P1 Treasury decision and execution with maker-checker and replay-safe idempotency. Backend: ready; execution is gated off until authorized.
- [ ] P1 Treasury balance, exposure, funding history and reconciliation dashboard. Backend: missing.
- [ ] P1 Refund, cancellation and withdrawal queues (owner approval ≥ USD 10,000). Backend: missing.
- [ ] P1 Settlement proposal review, approval and posting views. Backend: missing / policy.

## 9. Operations (complete Admin)
- [ ] P1 Shipment step assignment, verification, evidence review and skip approvals. Backend: missing.
- [ ] P1 Live plan change, expense, receipt and proceeds-utilization approvals. Backend: missing.
- [ ] P1 Incident resolution approvals (write-off, resale, insurance, salvage). Backend: missing / policy.
- [ ] P1 Operations dashboard, schedules, reminders and shipment timelines. Backend: missing.

## 10. IAM and audit (complete Admin)
- [ ] P1 Staff and user management: create, disable, suspend, roles and permissions, role revocation. Backend: missing.
- [ ] P1 Audit log search and export. Backend: missing.
- [ ] P1 Notification inbox for staff. Backend: missing.

## 11. Quality, deployment and acceptance
- [ ] P0 Accessibility pass (keyboard, focus, screen reader labels, contrast) on all minimal-Admin screens.
- [ ] P0 Browser matrix: current Chrome, Edge, Safari, Firefox on desktop; usable on tablet.
- [ ] P0 Deploy to staging on the same origin as the API, with a strict CSP and OIDC `connect-src`. Depends on staging (root section 13).
- [ ] P0 UAT scenarios for each minimal-Admin flow and signed acceptance.
- [ ] P0 Staff guide for reviewers.
- [ ] P1 Arabic localization and RTL verification.
- [ ] P2 Saved filters, keyboard shortcuts, bulk actions.

## Suggested order to the 15 Dec milestone
1. Run the Admin against a local backend with seeded staff; fix integration issues (sections 1, 3, 4).
2. Market assessment recording and typed listing detail (section 6). Without them a listing cannot be approved from the Admin.
3. Typed KYC submission and manager detail (sections 4, 5).
4. Settings and reference data views (section 7).
5. Lockfile, CI, merge and staging deployment (sections 1, 11).
6. Real OIDC provider with MFA, then UAT (sections 2, 11). This depends on a provider decision, so raise it now.

## Counts
Done 17 · Open 60 (P0 32 · P1 27 · P2 1)
