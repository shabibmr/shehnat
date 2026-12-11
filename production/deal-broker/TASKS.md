# SHEHNAT — Deal Broker App Task Tracker

Created: 2026-12-11. Scope: production Deal Broker client for iOS, Android and web.
Delivery targets: minimal registration/profile, listing creation, planning and submission/status by 15 December 2026; complete Deal Broker by 31 December 2026. Targets are not acceptance claims.

## Baseline and status

**51 total tasks; 0 completed; 51 pending.** Main contains no production Deal Broker client directory before this tracker; existing backend capabilities and MockUI are not production app implementation. This is an initial proposed decomposition, not an exhaustive code or CI audit.

- [Master TASKS.md](../../TASKS.md) — shared engineering backlog and release blockers.
- [GLOSSARY.md](../../GLOSSARY.md) — current product vocabulary and lifecycle; current decisions override conflicting prototype behavior.
- [Investor tracker](../investor/TASKS.md) and [Admin tracker](../admin/TASKS.md) — shared client patterns and decisions D1–D14.
- [MockUI manager plan](../../docs/MockUI/tasks-manager.md) — screen reference only; preserve Demo and MockUI.

Checkboxes: unchecked = outstanding app implementation/acceptance; checked = explicitly evidenced scoped completion. Track implementation, CI, main integration and staging UAT separately. P0 = milestone/release critical; P1 = full-scope feature. Priorities, IDs, folder and breakdown are proposed. Shared backend dependencies are not additional counted app tasks.

## 1. Foundation and architecture (6 tasks)

- [ ] **DB-001 — App scaffold** (P0; 15 Dec). Flutter iOS/Android/web; feature BLoCs, GoRouter, repositories, shared shehnat_ui; no Riverpod.
- [ ] **DB-002 — Build and CI** (P0; 15 Dec). Pin toolchain and lockfile; strict analysis, unit/widget tests, release web and native build checks.
- [ ] **DB-003 — Configuration and API transport** (P0; 15 Dec). Environment-specific Firebase config, HTTPS typed API client, timeouts, correlation IDs; no privileged credentials.
- [ ] **DB-004 — Navigation and shared UX** (P0; 15 Dec). Home, Listings, Wallet, You; responsive shell, guarded routes, deep links, accessible loading/error/empty states.
- [ ] **DB-005 — Session security** (P0; 15 Dec). Firebase Google login, token freshness, logout/revocation, account switching, secure cache and request isolation.
- [ ] **DB-006 — Account and role selection** (P0; 15 Dec). Shared party identity, distinct broker permissions, registration eligibility and suspension gates.

## 2. Registration, KYC and profile (8 tasks)

- [ ] **DB-007 — Personal identity and KYC** (P0; 15 Dec). Reuse approved identity where permitted; new KYC and renewal; no duplicate party.
- [ ] **DB-008 — Broker registration form** (P0; 15 Dec). Individual/business paths; legal and trading details, residence/registration country, signatory and trading history; reconcile API and approved policy.
- [ ] **DB-009 — Evidence upload** (P0; 15 Dec). Private authorized uploads, scan failures, limits, progress, retries, versioned evidence and isolation.
- [ ] **DB-010 — Agreements and declarations** (P0; 15 Dec). Approved terms/deed, versioned consent and evidence; legal text/document requirements need approval.
- [ ] **DB-011 — Submit and recover** (P0; 15 Dec). Create manager_registration, save permitted progress, submit with versioning and duplicate-safe recovery.
- [ ] **DB-012 — Review status and resubmission** (P0; 15 Dec). Pending/approved/returned/rejected, reason/history; only returned can resubmit, rejected final unless owner reopens.
- [ ] **DB-013 — Broker profile** (P0; 15 Dec). Business and compliance data, exposure, eligibility, version conflicts and approved amendment flows.
- [ ] **DB-014 — Onboarding acceptance** (P0; 15 Dec). Synthetic new/existing users, evidence isolation, Admin review, role activation, return/reject/reopen and expired KYC.

## 3. Home and listing creation (11 tasks)

- [ ] **DB-015 — Home and exposure** (P0; 15 Dec). Server-authoritative used/remaining exposure, actions due, pending applications and listing summary.
- [ ] **DB-016 — My listings** (P0; 15 Dec). Owned listings with pagination, statuses, search/filter and server-authorized actions.
- [ ] **DB-017 — Listing basics** (P0; 15 Dec). Private draft; category, product, buyer/supplier, countries, prohibited goods; live master data.
- [ ] **DB-018 — Shipment editor** (P0; 15 Dec). Add/remove shipments before approval, goods costs, expected sales, planned starts, validate amounts and quantities.
- [ ] **DB-019 — Step plan editor** (P0; 15 Dec). Per-shipment ordered steps, owners, durations, costs, stage tags, counterparties, evidence; template copy if supported.
- [ ] **DB-020 — Trade evidence** (P0; 15 Dec). Buyer purchase order, supplier sales order, certificates and required documents; secure typed evidence.
- [ ] **DB-021 — Terms and server calculations** (P0; 15 Dec). Investor share, deposit, minimum contribution, funding target, expected profit and cycle; authoritative limits and precision.
- [ ] **DB-022 — Draft persistence and deletion** (P0; 15 Dec). Save/reload, conflicts, unsaved-change guard, ownership and draft-only deletion if supported.
- [ ] **DB-023 — Preview and submit** (P0; 15 Dec). Immutable revision preview, validation/exposure, duplicate-safe submit and recovery.
- [ ] **DB-024 — Listing review and details** (P0; 15 Dec). History, return reason, editable returned draft, final rejection, approval and frozen revision.
- [ ] **DB-025 — Minimal listing acceptance** (P0; 15 Dec). Multi-shipment save/reload/submit, blocked country/product, exposure races, isolation and return/resubmit.

## 4. Revised terms, deposit and funding (6 tasks)

- [ ] **DB-026 — Revised terms** (P1; 31 Dec). Immutable offer and diff, accept/decline with version and recovery; acceptance requires fresh approval, decline returns listing; expiry.
- [ ] **DB-027 — Withdrawal before live** (P1; 31 Dec). Authorized withdrawal, reason/deadline and final state; no money movement; distinguish staff cancellation.
- [ ] **DB-028 — Deposit payment** (P1; 31 Dec). Exact server amount, balance/shortfall, confirmation, durable idempotency and uncertain-result recovery; gated.
- [ ] **DB-029 — Shareholder deposit waiver** (P0; 15 Dec staging / 31 Dec complete). Staff-approved locked waiver, treasury stand-in status; no broker override; staging only until authorized.
- [ ] **DB-030 — Funding progress** (P1; 31 Dec). Target, contributions, overdue, funding completion and planned start; no premature purchase.
- [ ] **DB-031 — Funding and lifecycle acceptance** (P0; 31 Dec). Synthetic deposit/replay/timeout, insufficient funds, restrictions, funding concurrency and expiry; ledger reconciliation.

## 5. Wallet and bank payouts (5 tasks)

- [ ] **DB-032 — Wallet and statement** (P1; 31 Dec). Shared dual-role wallet, balance/holds, paginated history and filters.
- [ ] **DB-033 — Top-up** (P1; 31 Dec). Verified gateway and server-confirmed credit, pending/failure/reconciliation; provider approval prerequisite; no fake credit.
- [ ] **DB-034 — Bank destinations** (P1; 31 Dec). Verified beneficiary and destination selection, masking, ownership and blocked-country checks; confirm contract.
- [ ] **DB-035 — Withdrawals** (P1; 31 Dec). Request, history, holds, approvals, payout status, failed/uncertain recovery; provider and authorization required.
- [ ] **DB-036 — Wallet acceptance** (P0; 31 Dec). Synthetic duplicate/retry, insufficient funds, hold/release, suspension and isolation; exact cents reconciliation.

## 6. Shipment operations and trade finance (9 tasks)

- [ ] **DB-037 — Shipment dashboard** (P1; 31 Dec). Planned/actual dates, least-advanced stage, assigned actions, late indicators and revised expected dates.
- [ ] **DB-038 — Assigned step execution** (P1; 31 Dec). Start/complete only authorized broker steps on fully funded listings; evidence, verification, approved skips.
- [ ] **DB-039 — Operational evidence** (P1; 31 Dec). Private step documents and proofs, review status and immutable history.
- [ ] **DB-040 — Plan change proposals** (P1; 31 Dec). Live plan change revision, reason and budget diff, independent review; no direct mutation.
- [ ] **DB-041 — Expense proposals and tracking** (P1; 31 Dec). Planned/unplanned costs, evidence and review, payment references and shortfalls; no broker ledger posting.
- [ ] **DB-042 — Sales and receipt tracking** (P1; 31 Dec). Buyer, invoice, receipts and exceptions; authorized evidence submission, staff confirmation separate.
- [ ] **DB-043 — Proceeds and overrun visibility** (P1; 31 Dec). Approved within-listing proceeds and overrun status where exposed; treasury authorization staff-only.
- [ ] **DB-044 — Incident reporting** (P1; 31 Dec). Lost/seized/rejected/unpaid shipment evidence; track ops write-off/resale/insurance/salvage decisions.
- [ ] **DB-045 — Execution acceptance** (P0; 31 Dec). Synthetic funded-to-sold journey, unauthorized step/wrong evidence, late status, plan revision, expenses and stage/financial gates.

## 7. Settlement, communications and release (6 tasks)

- [ ] **DB-046 — Settlement and profitability** (P1; 31 Dec). Read-only actual sales/costs, capital/profit/loss and performance share, approved settlement statement; no posting.
- [ ] **DB-047 — Cancellation and refund status** (P1; 31 Dec). Staff cancellation before goods purchased, refund status, holds and reconciliation; no broker cancellation after live.
- [ ] **DB-048 — Notifications and action inbox** (P1; 31 Dec). Registration/review, terms, deposit, steps, late shipment, payouts and settlement; secure links and read state.
- [ ] **DB-049 — Account settings and support** (P1; 31 Dec). Profile, consent history, locale, accessibility, session/security actions and support; no sensitive logs.
- [ ] **DB-050 — Synthetic demo and staging** (P0; 31 Dec). Isolated synthetic accounts/evidence, no production balances; staging storage/scanner, runtime permissions and deployed revision.
- [ ] **DB-051 — Release acceptance** (P0; 31 Dec). Independent staging UAT with Admin/Investor, native builds/signing, HTTPS, device matrix, accessibility, regression, rollback and owner sign-off.

## Shared dependencies and integration order (not counted)

1. Foundation/auth → KYC/registration and listing wizard (parallel once auth/API contracts are stable); review after submission. Shared UI, evidence and API contracts can run alongside feature streams.
2. Confirm individual/business registration contract, trading verification/deed, exposure defaults and amendments, approved terms and document types. Existing routes include `/api/v1/me/manager-profile`, `/api/v1/me/manager-applications/:id/submit`, shared application/party/KYC APIs. Verify actual payloads and permissions rather than assuming every prototype field is supported.
3. Listing APIs exist for draft/detail/plan/submit, review lifecycle, withdrawal, reopening and terms offers/responses. Verify draft deletion, pagination, typed evidence and ownership. Admin D2/D3/D7 govern Return/Reject and approval. Revised terms belongs to the complete milestone per D4.
4. Wallet and deposit APIs exist; top-up provider, verified bank/payout contract and production acceptance are prerequisites. D6 requires DB-029 waiver flow in staging by 15 Dec. No production financial or shareholder gate activation without explicit approval. Minimal flow must also undergo staging/device verification before acceptance.
5. Shipment execution, expenses, sales, proceeds and overrun backend modules exist; verify exact broker-facing routes, permissions and read models before integration. Staff-only commands must not be repurposed as broker actions. Verify settlement and incident contracts.
6. Staging: verify actual deployed migrations, Firebase, private scanned storage, least-privilege runtime, TLS and synthetic isolation. No deployment, live migration or financial policy approval performed by this tracker.

## Completion evidence

For each completed ID record scoped change/PR and merge SHA, exact successful CI runs and coverage, outstanding dependencies/policies, staging revision/device and UAT result (or explicitly pending). Update counts after each accepted change. Keep master tracker aligned without silently closing shared dependencies.
