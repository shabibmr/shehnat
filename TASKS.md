# SHEHNAT — Master Development Task Tracker

Last updated: 2026-12-11. Reviewed main commit: `dacf65487bdb69d2d7fedb2ebf82f2f2d8e1e874`. Original baseline commit: `4c90dcf477c964e311323bea558df5839329938c`.
This is the consolidated engineering backlog, not a production release certificate. Update it after every implementation and verified CI run. Preserve Demo/, MockUI/, accepted business requirements and migration history.

## Status convention
- [x] means the specifically named deliverable is implemented or authored; where it says tested, the corresponding test result was verified.
- [ ] means remaining work, including validation of authored features. A checked implementation item does not imply security, policy or production acceptance.
- Priorities: P0 release blocker / immediate dependency; P1 core functionality; P2 enhancement or later operational work. Priorities are proposed, subject to project owner confirmation.

## Delivery scope and milestones
- [x] Document management-level scope for Investor App and Deal Broker App (iOS, Android, web), Admin App (web).
- [x] Document internal ledger wallet/escrow, Sharia-compliant operating context and separate financial rules specification.
- [ ] P0 Confirm mapping of business Deal Broker to manager role and exact responsibilities.
- [ ] P0 Deliver and obtain acceptance for Investor App, minimal Admin and minimal Deal Broker by 15 December 2026 (target, not achieved).
- [ ] P0 Deliver and obtain acceptance for complete Deal Broker and Admin by 31 December 2026 (target, not achieved).
- [ ] Reconfirm delivery scope and dates against actual readiness; no live financial operation merely to meet schedule.

## 1. Requirements, architecture and database
- [x] Consolidated business requirements, project context, glossary and architecture decisions.
- [x] Original PostgreSQL 18 single-schema design baseline: UUIDv7 IDs, UTC timestamps, USD integer minor units, versioned rules, append-only histories.
- [x] Database architecture, standards, schema catalogue, data dictionary, ERDs, constraints/indexes, migration strategy.
- [x] Functional specs for IAM, party, master data, configuration and onboarding; API/RBAC/validation/state/test specifications.
- [x] Migrations 001 foundation (10 tables), 002 parties (11), 003 common services (16), 004 financial engine (9), 005 trade management (15), 006 trade finance (9), 007 settlement (4): 74 baseline tables.
- [x] Migration 008 integrity hardening and competing wallet debit test; validation runner and CI.
- [x] Migration 009 typed listing/settlement subject and document relationships, draft submission command.
- [x] Migration 010 OIDC identity binding.
- [x] Migration 011 shared listing approval, 012 alias correction, 013 wallet provisioning, 014 internal funding, 015 treasury overdue funding.
- [x] Reference seeds 001–006, including draft approval workflows and shipment template.
- [x] PostgreSQL 18 validation through migration 027 passed (48460491182); PostgreSQL 17 validation is a separate gate.
- [x] PostgreSQL 17 compatibility implementation: migration 000 UUIDv7 bootstrap, validation minimum version, CI images and UUID regression smoke authored; existing migrations preserved.
- [x] PostgreSQL 17 database and backend CI passed (48466685222, 48466685229) at 8b0321087193901c745853c8ca72c24b63943640.
- [x] P0 Verify PostgreSQL 17 staged deployment with restricted runtime credentials. *Verified on staging 2026-12-10: Supabase PostgreSQL 17.12; backend runs as the restricted `shehnat_api` login and passes its startup privilege guard.*
- [x] Migrations 016 listing terms offers, 017 listing review permissions and 018 final approval revalidation implemented and verified (see section 6).
- [ ] P0 Review all forward migrations against an existing deployment, backup/restore and upgrade scenarios; migration version ledger and deployment tooling.
- [x] Migration 019 financial read and funding-command roles verified (48452484371, 48452484326).
- [x] HTTP server startup rejects elevated/owner identities, inherited raw journal and direct financial write privileges; CI passed (48452759535, 48452759616).
- [x] Migration 020 customer registration command verified (48452994886, 48452994901, 48452994940). Remaining profile, KYC and approval mutations require further refactoring.
- [x] Migration 021 profile and assignment commands verified (48453193808, 48453193807, 48453193795).
- [x] Migration 022 listing decisions verified (48453364151, 48453364229, 48453364235).
- [x] Migration 023 identity KYC decisions verified (48453669009, 48453669051, 48453669007).
- [x] Migration 024 manager registration decisions and activation verified (48454005551, 48454005388, 48454005391).
- [x] Migration 025 encapsulates identity KYC compliance check recording, version increments and audit; database, adapter and backend integration CI passed (48454366534, 48454366488, 48454366544).
- [ ] P0 Refactor remaining direct IAM/approval writes to constrained commands; provision application, worker and migration owner identities, bind restricted capabilities and verify all APIs under non-owner credentials; audit actor binding.
- [x] Migration 026: constrained treasury proposal, assignment and decision commands; treasury API uses these commands. Database, adapter and backend integration CI passed (48457300989, 48457300987, 48457301009). Smoke covers PUBLIC ACL, unknown actor, invalid amount and missing request; positive restricted-login workflow remains pending.
- [x] Migration 027: constrained KYC evidence metadata/upload and identity submission commands authored; backend routes refactored. PostgreSQL 18 database, adapter and backend CI passed (48460491182, 48460491193, 48460491155); positive/restricted-login regression verification remains pending. Scanner and encrypted snapshot remain trusted API responsibilities.
- [ ] P0 Verify Migration 027 database and backend CI, including positive submission, cross-party evidence, stale version and restricted-login scenarios.
- [x] Migration 028: constrained manager submission command and backend adapter authored; negative SQL smoke coverage added. PostgreSQL 18 database, adapter and backend CI passed (48469366772, 48469366774, 48469366758); positive submission and restricted-login verification pending.
- [ ] P0 Verify Migration 028 positive submission, cross-party trading evidence and restricted-login execution.
- [x] Migration 029: constrained draft application creation and audit command, backend adapter and SQL regression tests authored; PostgreSQL 18 database, adapter and backend CI passed (48469604573, 48469604513, 48469604511).
- [ ] P0 Verify Migration 029 restricted-login execution.
- [x] Migration 030: constrained listing draft creation, manager authorization, audit command, backend adapter and SQL regression coverage authored; corrected KYC fixture and CI passed (48470569608, 48470569613; adapter 48470115422).
- [ ] P0 Verify Migration 030 restricted-login execution.
- [x] Migration 031: constrained listing plan, shipment planning, recomputed totals and evidence ownership; backend adapter and SQL smoke authored; CI passed (48471147685, 48471147729, 48471147641).
- [ ] P0 Verify Migration 031 cross-party and restricted-login execution.
- [x] Migration 032: atomic listing submission and approval creation command, backend adapter and regression smoke authored; initial CI failed on unpublished fixture workflow; test-only publication and fail-closed coverage added, corrected CI passed (48471708334, 48471708351).
- [ ] P0 Verify Migration 032 restricted-login execution.
- [x] Migration 033: constrained recovery and reopening commands, backend adapters and regression coverage authored; initial CI failed on ambiguous PL/pgSQL role alias; alias corrected; database and backend CI passed (48472831127, 48472831186).
- [ ] P0 Verify Migration 033 CI, missing-request recovery, positive reopening and restricted-login execution.
- [x] Migration 034: constrained market assessment command, backend adapter and negative SQL regression coverage authored; initial CI failed due to malformed smoke-test dollar delimiter, corrected; rerun pending.
- [ ] P0 Verify Migration 034 positive assigned-reviewer assessment, stale version and restricted-login execution.
- [x] Migration 035: constrained terms offer and response commands, backend adapter and negative SQL regression coverage authored; CI pending.
- [ ] P0 Verify Migration 035 positive offer, acceptance/decline, cloned revision integrity, concurrency and restricted-login execution.
- [x] Migration 036: initial NOLOGIN onboarding capability with explicit column/function grants; disposable CI login and IAM endpoint/security tests authored, CI pending. No production login or worker grants.
- [x] Migration 037: restricted application staff review, queue, document authorization/audit and decision commands; KYC/manager integration fixtures use non-owner API login in CI; initial CI failed due to function schema, corrected; database and backend CI passed (48475828369, 48475828291).
- [ ] P0 Verify restricted KYC/manager detail, decision, download and cross-party evidence tests.
- [x] Migration 038: scoped trade runtime grants and actor-checked listing detail/review locks; CI login membership and negative security tests authored; initial CI failed on incorrect listing-plan function signature; corrected grant; database and backend CI passed (48475828369, 48475828291).
- [ ] P0 Verify positive restricted listing, wallet, treasury and funding gate workflows; reduce broad trusted-service reads where practical.
- [ ] P0 Provision and test actual non-owner API login and separate migration/worker identities; existing owner-based integration fixtures do not establish restricted runtime readiness. No new runtime grants in migrations 020–026. Include positive treasury proposal/review tests with the restricted login.
- [ ] P0 Resolve cross-domain journal uniqueness, row locking order and race conditions with administrative restriction updates.
- [ ] P1 Complete full ISO country data, approved country restrictions, reference and template governance.
- [ ] P1 Capacity/performance tests, index analysis, monitoring and retention.

## 2. Financial rules and technical architecture
- [x] Draft Financial Business Rules Specification and BigInt reference calculator (cash basis, service fee, signed largest-remainder allocation, conservation).
- [x] Calculator unit tests and financial-rules CI passed at initial commit.
- [x] Technical Architecture Specification and modular-monolith ADR: Node 24, strict TypeScript, Fastify, pg, REST/OpenAPI, OIDC, Flutter clients, outbox worker design.
- [ ] P0 Obtain formal approval of financial rule versions, fee and rounding rules, loss allocation, manager capital rounding, exact remainder, eligibility, currency and legal treatment.
- [ ] P0 Obtain qualified Sharia and legal/compliance review of shareholder buyer/manager profit allocations, waivers, market price and hidden discount concerns, treasury losses and investment structure.
- [ ] P0 Finalize shareholder profit diversion and reserve split, dual shareholder cases, zero-escrow settlement, compliance-held payouts and overrun treatment.
- [ ] P0 Confirm production jurisdiction, licensing, KYC/AML, privacy, data residency and record retention requirements.
- [ ] P1 Finalize providers, deployment topology, RPO/RTO and operational service levels.

## 3. Backend foundation, IAM and shared services
- [x] Fastify app, server, environment config, database pool, transaction wrapper, Dockerfile, strict TS config, health APIs, central errors, helmet/rate limit, Swagger.
- [x] OIDC JWT signature/issuer/audience/expiry/age verification and local issuer+subject binding; active account check, role permissions and actor ownership.
- [x] Registration, /me, own profile read/display-name update, draft application create/list, document metadata list.
- [x] Public country/product category reads, staff settings reads.
- [x] Shared approval workflows/steps/subjects/requests/actions, assignment, maker-checker, audit and document metadata/versioning; onboarding workflow adapters.
- [x] Common service schema for audit, notifications, comments, legal documents/consents, idempotency, outbox.
- [x] Initial build/integration CI and Fastify injection tests; compilation fix 56b682c.
- [ ] P0 Select/configure real OIDC provider; access-token profile, login/refresh/logout/session revocation, staff MFA, staff provisioning, account recovery, issuer binding tests.
- [ ] P0 Pin dependency lockfile, npm ci, dependency vulnerability checks, reproducible container builds, production secret manager. ADM-007 lockfiles/npm ci and repeat-install/image-build CI complete via PR #60; vulnerability checks, deployment artifact/base-image pinning and production secret manager remain open.
- [ ] P0 Add least-privilege DB grants, TLS, trusted proxy/CORS config and security hardening.
- [ ] P0 Complete IAM admin APIs (staff, users, roles/permissions, disable/suspend, role revocation) and audit.
- [ ] P1 Complete contact/address/bank account CRUD, encrypted bank details, bank verification and safe changes.
- [ ] P1 Complete master data CRUD, expense categories, country restriction management, settings validation/versioning, workflow/template publication UI/API.
- [ ] P1 Implement legal consent/version acceptance APIs, comments, audit search, notification inbox and read status.
- [ ] P0 Implement outbox worker, retries/leases/dead letter, email/push integrations and deduplication.
- [ ] P1 Complete pagination, API response contracts, request IDs, OpenAPI coverage and client generation. ADM-010 initial read contracts and offline declaration generation on `feat/admin-api-contracts`: five PR workflows passed at `f2fee65` (contract run 48679586261); exact generated artifact checked in, mandatory drift check and six read wrapper adoptions authored; not merged or accepted. All five workflows at `157d47a` passed; seven additional approval/registration response contracts authored. Exact regenerated artifact 16473692611 checked in, generated command receipt types adopted and backend-change triggers extended to Investor/database/financial/security CI; previous contract drift failure corrected; all nine workflows at `b22d723` passed; 14 more master/shareholder/review contracts authored; exact regenerated artifact 16474795716 checked in and master/shareholder wrapper adoption authored; all nine workflows at `0655ded` passed; synchronized with merged ADM-006; eight new listing/evidence contracts authored; verified artifact 16476258936 checked in and generated listing/review types adopted; ten further treasury/withdrawal/expense contracts authored; exact regenerated artifact 16477525246 checked in; prior listing/review contract workflow 48691135940 and PG18 passed; fresh CI pending. Full staff coverage, remaining generated types adoption, cross-client integration acceptance, ADM-011 and ADM-012 remain outstanding.

## 4. Investor KYC
- [x] File upload endpoints: PDF/JPEG/PNG, 5 MiB limit, canonical base64, magic-byte checks, SHA256, random private file IDs, AES-GCM encryption, ClamAV command adapter; fail closed when not configured.
- [x] Identity KYC submission: age/country/ownership checks, encrypted immutable revision, clean document links, published workflow request, audit/outbox.
- [x] Admin review detail, secure evidence download, recorded manual identity/address/sanctions checks, reviewer decisions, rejection/return, investor activation and notifications.
- [x] Synthetic registration-to-KYC-approval regression passed (48442949841).
- [ ] P0 Complete full address/contact and consent checks, identity verification policy, KYC expiry/renewal, investor registration policy separate from identity KYC if required.
- [ ] P0 Real scanner integration tests (malware, timeout, malformed files), private object storage or hardened filesystem, KMS/key rotation, encrypted backup, orphan reconciliation.
- [ ] P0 ClamAV on staging and production backend hosts: install it, keep signatures current (`freshclam` on a schedule) and set `KYC_CLAMSCAN_PATH` with the other `KYC_*` evidence settings. Without it every upload fails closed (`document_storage_unavailable` or `scanner_unavailable`), so KYC and Deal Broker registration cannot be tested. `kyc_upload_evidence` (migration 027) records `scan_status='clean'` on the API's word, so it must only be callable by the backend's runtime role after a successful scan. *Staging done 2026-12-10: ClamAV and the freshclam update daemon run in the staging stack; EICAR detected in the backend's stdin scan mode. Production host still open.*
- [ ] P0 Configure approved sanctions/AML screening and trained review process; manual attestations are not regulatory certification.
- [ ] P0 Confirm proposed 24-hour compliance-check validity; recheck policy and blocked countries at activation.
- [ ] P0 Test rejected/returned resubmissions, concurrent approvals, cross-party access, stale versions, denied document access logs, suspension and expiry.
- [ ] P1 Historical review/audit view, document version replacement and secure preview, privacy/retention/deletion rules.

## 5. Manager / Deal Broker onboarding
- [x] Reuse one party/login and approved KYC; manager registration encrypted revision and trading evidence.
- [x] Manager profile read, submit, admin detail/download, approval/rejection/return and atomic manager role/profile activation.
- [x] Positive exposure limit stored in integer cents, proposed owner-only final approval.
- [x] Synthetic manager onboarding integration CI passed (48443352444).
- [ ] P0 Confirm manager approval authority and trading verification evidence policy.
- [ ] P1 Manager exposure limit amendments with approvals/history, restrictions, profile amendments/re-onboarding, manager suspension/reactivation.
- [ ] P0 Validate manager listing exposure under concurrent submissions and final approval.

## 6. Listing and shipment planning
- [x] Manager-only listing draft CRUD slice (create/list/detail/save plan), versioned listing terms.
- [x] Multiple shipments, items, configurable steps, owner kinds, duration/cost, stage tags and required evidence types.
- [x] Server-calculated funding target, expected sale, cycle and gross profit; listing plan totals/derived stage views.
- [x] Draft submission with manager exposure, role, restrictions, country and plan validation; current revision frozen on submission.
- [x] Staff review queue/detail, investor live-only summary discovery; synthetic listing API CI passed (48444120637).
- [x] Listing review subject/workflow, review request, reviewer assignment reuse, market assessment, approve/reject/return and reopen.
- [x] Effective approved financial rule and acceptable market assessment required; escrow account created atomically upon final approval.
- [x] Positive SQL approval/escrow regression passed (48447439742).
- [x] Revised financial terms offer, append-only manager response, accepted revision copy and fresh approval API implemented; regression subsequently passed.
- [x] Revised terms acceptance regression passed (48451585269, 48451585280).
- [ ] P0 confirm 14-day offer expiry policy and implement explicit withdrawal/expiry lifecycle, dedicated permissions and broader amendment scope.
- [x] Atomic API submission + approval request implemented; existing recovery endpoint retained. Integration regression subsequently passed.
- [x] Atomic submission regression passed (48450467040, 48450467051).
- [ ] P0 Address legacy orphaned in-review listings if present.
- [x] Dedicated listing review/approval permissions and assigned-reviewer detail isolation verified (48451843010, 48451843057, 48451843121).
- [ ] P0 Secure listing evidence access and buyer/supplier verification.
- [x] Final approval exposure, eligibility, country, rule and market revalidation with manager/profile locks and retry on contention verified (48452251509, 48452251609, 48452251464).
- [ ] P0 Verify final approval regression, concurrent submissions and restriction mutation serialization.
- [ ] P1 Support decimal percentages to DB precision; template copy, listing images/certificates, product/buyer/supplier details.
- [ ] P0 Shareholder buyer/manager identification, deposit waiver proposal/approval and market price checks (policy gated).
- [ ] P1 Investor listing detail, stage/progress visibility, search/filter/pagination, expected versus actual figures and anonymized contribution transparency.

## 7. Ledger, wallet and internal funding
- [x] Immutable signed double-entry ledger, protected balances, exact reversals, idempotent ledger posting, ordered locks and reconciliation schema.
- [x] Existing wallet debit concurrency regression passed.
- [x] Automatic zero-balance wallet provisioning and backfill on approved investor/manager activation; shared dual-role wallet.
- [x] Own wallet balance/hold and paginated transaction history APIs; wallet smoke/integration CI passed (48446771620).
- [x] Dedicated listing escrow and typed contribution schema.
- [x] Migration 014 internal funding command: exact manager deposit, activation, investor contribution, exact remainder below minimum, oversubscription checks, journal match, audit/outbox, release gate default false.
- [x] Manager deposit, investor contribution and funding progress APIs with idempotency keys.
- [x] Sequential synthetic SQL regression: actual listing approval, synthetic credits, incorrect/valid manager deposit, replay, duplicate deposit rejection, investor contribution, overfunding/below-minimum rejection, exact remainder and wallet/escrow reconciliation; passed (48447439742).
- [ ] P0 Confirm proposed manager ceil-to-cent rounding and prohibition on investing in own listings.
- [ ] P0 Concurrent investor versus investor and investor versus treasury tests; insufficient balance, rollback, cross-listing idempotency conflict, role/restriction race tests.
- [ ] P0 Stable replay response and request digest, API-level funding tests, full financial posting privileges and journal reuse protection.
- [ ] P0 Implement full funding completion timestamp/event, shipment-start scheduling and prevent funding after target.
- [ ] P0 Verified external wallet credit adapter, signed webhook processing, provider event deduplication, amount/currency matching, fees, reconciliation and chargebacks; provider undecided.
- [ ] P0 No arbitrary manual wallet credit or fabricated provider confirmation; approved bank/manual funding procedure only if explicitly agreed.
- [ ] P1 Investor portfolio, contribution details, wallet activity filters and statements.

## 8. Treasury funding
- [x] Migration 015 typed treasury_funding subject, finance/owner permission, independent approval, one open overdue request per listing, separate gated execution.
- [x] Overdue queue, proposal, request queue, assignment/decision, execution endpoints.
- [x] Exact remaining funding validation, treasury-to-escrow journal, contribution reference, immutable request, audit/outbox and replay handling authored.
- [x] Migration 015 database validation and closed-gate smoke passed (48447812900); backend adapter unit tests passed (48447812909).
- [x] Treasury backend integration verified (48447813005).
- [x] Positive treasury approval/execution regression passed (48449267858, 48449267926).
- [x] Concurrent treasury/investor funding race regression passed (48449469809, 48449469821).
- [ ] P0 Deferred: cancel/replace stale approved treasury requests and release one-open constraint; production release blocker.
- [ ] P0 Implement approved waiver stand-in and overrun capital only after policy/expense approvals; treasury overrun uncapped only with approved evidence and financial authorization.
- [ ] P1 Treasury balance, exposure, funding history, forecast and reconciliation dashboard.

## 9. Cancellation, refunds and withdrawal
- [ ] P0 Listing withdrawal before live, approved deposit/terms timeouts (14 days per current requirements), pending review closure.
- [x] Implement typed cancellation approval and preflight safeguards (migration 054); release and full acceptance remain open.
- [x] Implement gated atomic original-source contribution refunds and zero-escrow reconciliation (054, extended by 063). Restricted destinations and existing refunds fail closed; verify all locking and policy edge cases separately.
- [ ] P0 Cancellation/replay, concurrent investment versus cancellation, failure rollback and full reconciliation tests.
- [x] Implement gated withdrawal request, verified destination snapshot, wallet hold, eligibility checks, finance approval and independent owner approval at >= USD 10,000 (055). External payout remains disabled.
- [ ] P0 External payout provider/verified bank process, idempotent confirmation, hold consumption/release, failed or uncertain payout recovery, audit.
- [ ] P0 Withdrawal maker-checker, concurrent spend, duplicate payout and compliance hold tests.
- [ ] P1 Cancellation and withdrawal UI/history, notifications and staff queue.

## 10. Shipment execution and trade finance
- [x] Schema for shipment steps, milestones, plan changes, expenses, payments, sales, receipts, proceeds utilization and incident resolutions.
- [x] Derived stage and finance summary views; current execution gates and proposal guards.
- [x] Implement gated funded approved shipment execution prerequisite (056; PR #47). Verify complete scheduling and staging acceptance separately.
- [x] Implement role-scoped sequential step execution, clean evidence and independent verification (056; PR #47).
- [ ] P0 Complete assigned-user changes, reviewer-approved skips, evidence transport and remaining amendment integration (PR #58).
- [x] Implement stage history and execution verification guards (056); full multi-shipment and completion acceptance remains open.
- [ ] P0 Live plan change approval, reviewer and finance cost-change checks, revised budgets and audit.
- [x] Implement evidence-backed expense proposals, independent finance decisions, budget guard and gated exact escrow payments (057; PR #48; extended by 061/064).
- [ ] P0 Complete remaining unplanned expense and payment evidence acceptance, including amendment and overrun policy.
- [x] Implement sale confirmation, receipt verification and gated ledger posting (060; PR #52).
- [ ] P0 Complete compatible legacy journal exclusivity, verified bank accounts and correction/exception acceptance (PR #67 and follow-up policy).
- [x] Implement gated same-listing receipt-to-expense allocation, independent approval, limits and atomic consumption (061; PR #54). Further Admin mutation/UAT acceptance remains open.
- [x] Implement gated treasury overrun contribution, independent authorization and contribution tracking (064; PR #57; 067 PR #63).
- [ ] P0 Approve and implement final settlement loss/profit treatment.
- [ ] P0 Incident write-off/resale/insurance/salvage approvals, shareholder resale owner approval and resolution evidence.
- [ ] P0 End-to-end trade execution tests, insufficient escrow, duplicate receipt/payment, concurrent payment/utilization, wrong shipment evidence and approval tests.
- [ ] P1 Operations dashboard, schedules, reminders, shipment timelines and document management.

## 11. Settlement and profit distribution
- [x] Settlement schema: header, version, allocations and distributions, validation view, immutable revisions and draft-only gates.
- [x] Draft financial rules and pure reference calculator for normal non-shareholder settlement.
- [ ] P0 Approve financial rules and exact rounding, fee cap, manager/pool split, loss cases and shareholder/treasury treatment.
- [ ] P0 Validate all shipments sold or written off, actual receipts collected, expenses paid, escrow and source contributions reconciled.
- [ ] P0 Ops settlement proposal with immutable snapshot/hash, versioned calculator and deterministic allocation; verify against actual ledger.
- [ ] P0 Typed settlement approval, independent finance/owner decision, freeze proposed data and validate current revision.
- [ ] P0 Atomic settlement posting in single journal to wallets, treasury, revenue, reserve and approved shareholder destinations; zero-balance/non-posting handling.
- [ ] P0 Compliance/suspended party credit and hold policy; correct hold accounting and payout restrictions.
- [ ] P0 Settlement posting exact-once, reversal/correction policy, listing completion, stage 6, notifications and statements.
- [ ] P0 Golden vectors, loss, zero profit, rounding ties, shareholder split, reserve and extreme values; concurrent settlement/replay, conservation and rollback tests.
- [ ] P1 Settlement report, investor returns, manager profitability, treasury profit and accounting exports.

## 12. Client applications and UX
- [ ] P0 Audit existing Demo/ and MockUI/ assets; preserve demo, decide reusable Flutter architecture and actual production client repository.
- [ ] P0 Flutter responsive app foundation, navigation, auth, environment config, API client, state management, secure token storage, localization and error/loading handling.
- [ ] P0 Investor App iOS/Android/web: login, profile/KYC, upload, review status, discovery/detail, wallet, investment, portfolio, shipment progress, returns and notifications.
- [ ] P0 Minimal Admin web: login/MFA, users/KYC review, assignment/checks/decision, manager registration, listing review, master data.
- [ ] P0 Minimal Deal Broker App iOS/Android/web: registration/profile, listing creation and shipment planning, submission/status.
- [ ] P1 Complete Admin: role/config/workflow management, market assessment, finance/treasury/refund/withdrawal/settlement queues, audit, operations dashboard.
- [ ] P1 Complete Deal Broker: revised terms acceptance, wallet/deposit, shipment operations, expense/evidence/receipt tracking, incident management, settlement views.
- [ ] P0 Client integration against staging APIs; accessibility, responsive layouts, localization, device/browser matrix, error recovery.
- [ ] P0 User acceptance scenarios, demo data isolated from real data, app store signing/distribution and web hosting.

## 12a. Admin feature branch progress and integration dependencies
Reviewed `feat/admin-web-scaffold` at `c9f6194848a449e69cc35d996dd3a9cb67f1dcbe`; not merged into main. Its CI passed (48458630718). Branch-only work is recorded separately; the main client milestone remains open.
- React 19/Vite/TypeScript scaffold, OIDC PKCE and silent renewal, staff gate, approval queue, KYC/Deal Broker/listing review routes, listing plan and settings views, reviewer guide and UAT scenarios. Source and branch tracker indicate implementation, not staging acceptance.
- [Admin branch tracker](https://github.com/shabibmr/shehnat/blob/c9f6194848a449e69cc35d996dd3a9cb67f1dcbe/production/admin/TASKS.md) records decisions including Firebase Authentication (Google sign-in; MFA pending), interim React Admin and same-origin Docker staging. Reconcile with main requirements; configuration and UAT remain outstanding.
- [ ] P0 Review and integrate Admin feature branch, resolve tracker/glossary conflicts, verify local and staging API integration and CI on merged code.
- [ ] P0 Reconcile branch-recorded workflow decisions with main: final Reject vs resubmittable Return, owner-only registration reopen, assigned-reviewer Deal Broker approval with default exposure and owner override, active reviewer picker.
- [ ] P0 Reconcile and implement staging shareholder/deposit-waiver scope, owner master-data edits and audited staff provisioning; keep production financial gates closed pending approval. Existing main policy tasks remain open.

## 12b. Backend work the 15 Dec Admin depends on (handoff, 2026-12-10)
The Admin web app (`production/admin`, branch `feat/admin-web-scaffold`) and its decisions D1–D14 are tracked in [production/admin/TASKS.md](production/admin/TASKS.md). The Admin session does not change `production/backend` or `database/`; these items are for the backend session. GLOSSARY.md now defines Deal Broker (legacy code name: manager/company), Returned and a final Rejected.
- [ ] P0 **Reject final / Return resubmittable (D2, D3).** Today both `reject` and `return` set `applications.status='rejected'` (migrations 023, 024) and allow resubmission. Add a distinct returned state: only returned registrations and Listings can be edited and resubmitted; rejected ones are final. Add an owner-only reopen of a rejected registration with a required reason, audited.
- [ ] P0 **Reviewer approves Deal Broker registrations (D7).** Approval currently requires the owner, `tradingVerified` and an explicit `exposureLimitCents` (`owner_verification_and_exposure_required`). Let any assigned reviewer with `application.approve` approve; default the Exposure limit to setting `manager.default_exposure_limit` (seed it); accept a different value only from the owner; include `defaultExposureLimitCents` in `GET /staff/manager-applications/:id`.
- [ ] P0 **Active reviewers list (D8).** Endpoint returning active staff eligible for a request's current step (`common_can_review`), so the Admin can assign to another reviewer or the owner via `POST /staff/approvals/:id/actions`.
- [ ] P0 **Shareholders in staging (D6).** Owner marks/unmarks an approved Investor or Deal Broker party as a Shareholder (audited); the Listing review records a Shareholder Buyer (`listing_parties.is_shareholder`, `party_id`); owner or finance sets a Deposit waiver (`listing_deposit_waivers`), locked on approval, with the 20% stand-in treasury Contribution at go-live. Put the existing "shareholder and waiver rules not activated" / "shareholder or waiver funding disabled" guards behind a release-gate setting that is false by default and true **only in staging**; production stays closed until the Shareholder share/Reserve fund rules and the Sharia view are signed off.
- [ ] P0 **Owner master data editing (D9).** Audited, versioned owner endpoints for blocked countries (`country_restrictions`), a prohibited goods list (no table yet), product categories and `manager.default_exposure_limit`. Money rules (Shareholder share, Reserve fund, stand-in %, deposit timeout) are not directly editable; they change only through an approved financial rule version.
- [ ] P0 **Staff seeding script (D10).** Audited script creating staff users bound to Firebase identities (`oidc_issuer`, `oidc_subject`; the first owner was bootstrapped by hand with SQL on 2026-12-10) with owner/reviewer/ops/finance roles, usable with the least-privilege runtime.
- [ ] P0 **Firebase Authentication (D12, changed 2026-12-10).** Project `shehnat-staging`, Google sign-in and backend `OIDC_*` config are done and deployed at https://staging.algoray.tech. Outstanding: staff MFA (needs the Identity Platform upgrade) and UAT of the 15-minute token-age rule (the Admin refreshes tokens older than 10 minutes).
- [ ] P0 **Staging (D13, changed 2026-12-10).** Database: a dedicated Supabase project (managed Postgres, staging only, synthetic data only). Backend in Docker on the existing demo server, Admin `dist/` on the same origin, TLS. Before running migrations: (1) use PostgreSQL 17 with migration 000 UUIDv7 bootstrap; verify CI and staging compatibility; (2) turn off the Supabase Data API, or at least stop exposing `public`, because Supabase grants its public `anon` key access to new `public` tables and Shehnat has no row-level security; (3) connect through the session pooler (port 5432; the transaction pooler breaks transactions and prepared statements; the direct host is IPv6 only); (4) give the backend its own least-privilege login role and keep the connection string only as a server secret. Free-plan limits (pauses when idle, no point-in-time recovery) are acceptable for staging; Supabase has no UAE region, so production hosting and data residency stay open. *Progress 2026-12-10: deployed at https://staging.algoray.tech (Docker, Apache TLS, Supabase session pooler with the Supabase root CA, `sslmode=verify-full`). Still open: the Data API check, the checks above that were not re-verified, and the shared-host risk (the deploy user can run Docker).*
- [ ] P1 **Response schemas** for `GET /staff/manager-applications/:id` (and other staff routes) so the Admin can generate types; please announce breaking changes to `/api/v1/staff/*`, which the Admin calls.

## 13. Deployment, release and operations
- [x] CI workflows: production-database, financial-rules, backend-adapters, production-backend.
- [x] Dockerfile and env example authored.
- [ ] P0 Build reproducibly with lockfile and pin deployment artifacts; scan images/dependencies and secrets. PR #60 validates lockfile installation and disposable container builds; deployment artifact pinning and image/dependency/secret scans remain separate.
- [ ] P0 Provision staging and production networks, DB, private storage, OIDC, secret management, TLS, migrations, workers and backups.
- [ ] P0 Deploy non-superuser runtime and separate posting privileges; test RLS/ownership as applicable.
- [ ] P0 Monitoring/logging/metrics/tracing, health/readiness, alerts, incident response and audit retention.
- [ ] P0 Backup restore, disaster recovery, load/concurrency and security penetration testing.
- [ ] P0 Confirm financial reconciliation, provider contracts, operational policies, legal/Sharia and release acceptance before enabling any financial gate.
- [ ] P0 Keep internal funding and treasury release gates false in production until explicitly authorized; never seed synthetic production balances.
- [ ] P0 Final UAT, deployment/runbook, rollback strategy, staff training and signed acceptance.
- [ ] P1 Post-release support, maintenance, versioning and reporting.

## Verified CI snapshot
| Check | Status | Evidence |
|---|---|---|
| PostgreSQL 18 migrations 001–015, configured seeds/tests and competing debit | Passed | [48447812900](https://github.com/shabibmr/shehnat/actions/runs/48447812900) |
| Backend adapter tests | Passed | [48447812909](https://github.com/shabibmr/shehnat/actions/runs/48447812909) |
| Positive internal funding regression + prior backend integration | Passed | [48447439742](https://github.com/shabibmr/shehnat/actions/runs/48447439742), [48447439733](https://github.com/shabibmr/shehnat/actions/runs/48447439733) |
| Treasury backend build/integration | Passed | [48447813005](https://github.com/shabibmr/shehnat/actions/runs/48447813005) |
| Latest main PostgreSQL 18 validation through 026 | Passed | [48457300989](https://github.com/shabibmr/shehnat/actions/runs/48457300989) |
| Latest main backend adapters | Passed | [48457300987](https://github.com/shabibmr/shehnat/actions/runs/48457300987) |
| Latest main backend build and integration | Passed | [48457301009](https://github.com/shabibmr/shehnat/actions/runs/48457301009) |
| Admin feature branch build (not main) | Passed | [48458630718](https://github.com/shabibmr/shehnat/actions/runs/48458630718) |
| Financial rules reference tests | Previously passed | [48440676760](https://github.com/shabibmr/shehnat/actions/runs/48440676760) |


## Current development checkpoint (reviewed 10 December 2026)
- Backend foundation, onboarding, listing planning/review, wallet reads, internal funding and overdue treasury funding have implemented slices with synthetic CI evidence.
- Historical checkpoint superseded: restricted staging API login and disposable restricted-runtime tests are recorded above and in the 11 December reconciliation below. Remaining capability audit, worker identity and full acceptance are open. Financial release gates remain closed; no production authorization implied.
- Cancellation/refunds, withdrawal, shipment execution, settlement posting, production client integration and release acceptance remain open; existing schema or demo assets do not establish feature completion.
- Scope of review: main tree inventory, Migration 026 and smoke test, validation runner, selected backend mutation paths and privilege documentation, main push CI, Admin branch comparison, selected source and tracker, and branch CI. No independent test execution or review of uncommitted development.

## Immediate next execution order
1. Verify PostgreSQL 17 compatibility CI; secure Supabase API exposure before staging migrations, provision restricted runtime, configure ClamAV and staff MFA, and complete KYC/treasury restricted-login regressions. Then constrain manager submission, draft application and listing mutations.
2. Resolve stale treasury approvals (deferred P0), remaining listing terms lifecycle, financial privilege and journal integrity gaps; implement cancellation/refunds.
3. Complete verified wallet funding, external provider decisions and withdrawal controls.
4. Implement shipment execution, expense/receipt approvals and overrun funding.
5. Implement settlement and financial reconciliation.
6. In parallel, review/merge the Admin branch, reconcile its recorded policy decisions and backend dependencies, and integrate Investor/Admin/Deal Broker vertical slices against staging; confirm milestones and UAT.
7. Complete compliance, security and operational release gates.

## Manual bank Top-up and Withdrawal (ADR 0025, added 2026-12-14)
Interim route until a payment gateway is ready: two-person approval, off by default. Detail: [task list](docs/production/financial-engine/MANUAL_BANK_TASKS.md).

- [x] Decision and task list ([ADR 0025](docs/adr/0025-manual-bank-money-movement.md)).
- [x] P0 MB-10–13 Party bank accounts, verification, receiving account and screens — built and tested locally on `feat/manual-bank-accounts`; not merged or deployed ([plan](docs/production/financial-engine/BANK_ACCOUNTS_PLAN.md)).
- [x] P0 MB-20–21, 30–31 Manual Top-up (money in) — built and tested locally on `feat/manual-bank-accounts`; switch off, not merged or deployed.
- [x] P0 MB-22, 32 Manual Withdrawal payout (money out) — built and tested locally on `feat/manual-bank-accounts`; switches off, not merged or deployed.
- [x] P1 MB-23, 33 Reversals — built and tested locally on `feat/manual-bank-accounts`; not merged or deployed.
- [x] P1 MB-36 Deal Broker Wallet history and Withdrawal screens — built and tested locally on `feat/manual-bank-accounts`; not merged or deployed.
- [x] P0 MB-40–45 Acceptance tests — pass locally on `feat/manual-bank-accounts`; CI not run.
- [ ] P0 MB-46 Staging run and daily bank-to-ledger reconciliation.
- [ ] P0 MB-02 Legal confirmation on holding client funds before real money.

## Reference
- [Business requirements](business-req/BUSINESS_REQUIREMENTS.md)
- [Production documentation](docs/production/README.md)
- [Database baseline](docs/production/DATABASE_BASELINE_STATUS.md)
- [Database migrations](database/migrations/)
- [Database tests](database/tests/)
- [Backend source and tests](production/backend/)
- [GitHub Actions](https://github.com/shabibmr/shehnat/actions)


- [x] Restricted listing and wallet integration tests switched to actual CI runtime login; owner retained for fixture setup/assertions only. Backend integration CI passed (48478885425).
- [x] Restricted treasury lifecycle and financial gate API integration test authored with disposable synthetic fixtures; CI pending.
- [x] Restricted KYC/manager upload and download integration coverage authored: real encrypted storage, synthetic scanner stub, unauthorized/foreign evidence denial and audit rollback on corrupt evidence. CI pending.
- [x] Restricted KYC and manager encrypted evidence integration CI passed within run 48479325620 (treasury test failed separately).
- [x] Migration 039: fix deferred ledger trigger execution context without expanding API grants; smoke coverage authored.
- [x] Restricted treasury commit/replay and Migration 039 CI passed (48479727513, 48479727415).
- [x] Supabase staging project shehnat (PostgreSQL 17.12) migrated through 039; scoped API role membership and RLS read policies applied, public grants blocked and funding flags disabled; real login verification pending.
- [x] Staging Docker/ClamAV/reverse proxy deployment package and manual CI workflow authored; host setup and deployment verification pending.


## BE-17 — Shipment sales and receipts (PR #52, merged; financial release gated)
Baseline main f218481; migration 060. Four confirmed decisions: one original sale, manual independent verification, approved partial shortfall, operational Stage 5 separate from collection.
- [x] Author sale creation/return/correction, immutable confirmation, scoped encrypted/scanned evidence, manual receipt verification, independent shortfall and audited reopening, gated atomic ledger posting, shared incoming-payment identity/journal uniqueness.
- [x] Author multi-shipment activation correction, investor-safe collection projection, staff reconciliation and informational settlement preconditions, scoped payment/shortfall read models.
- [x] Author and run disposable DB concurrency and restricted-runtime HTTP regressions. At b51804b all three workflows passed (48593695111, 48593695326, 48593695167); logs verify one receipt posting/no overcollection and concurrent idempotent submissions.
- [x] Verify previous final-head CI at 8e2f73a (48594455530, 48594455285, 48594455282); all three passed.
- [x] Author persistent overpayment exception and independent verification, scoped finance exception history, closure blocking, duplicate protection and expanded synthetic/HTTP/race regressions.
- [x] Final synchronized head 8cc47bd passed database validation 48598060123, backend integration 48598060185 and adapter tests 48598060197. PR #52 merged at 4543ea7. No live migration or gate activation.
- [ ] Separate release dependencies: receiving account provisioning, provider canonical bank reference semantics, actual bank verification and storage/scanner UAT. Verified excess disposition and late/post-settlement corrections remain follow-up policy scope; unresolved excess persists and fails closed. No live migrations or financial gate activation. Existing wallet credit gate remains closed.
See [BE-17 specification](docs/production/trade-finance/SHIPMENT_SALES_RECEIPTS.md).


## BE-18 — Sale proceeds utilization (PR #54 merged; release gated)
Baseline 5fe884f (BE-17 merged). Migration 061; no live deployment.
- [x] Author scoped receipt-to-expense proposals, independent decisions, receipt/expense limits, audited cancellation and idempotent replay.
- [x] Author aggregate capital and escrow checks; atomic consumption linked to existing expense payment, preserving budget, funding and payment gates; protected runtime, scoped evidence and reporting.
- [x] Author synthetic rollback, cross-listing, two-session allocation race and restricted-runtime HTTP tests.
- [x] Final synchronized head 331fbf1 passed database 48601791130, integration 48601791110 and adapter 48601791103; merged at 580ef8d. No live migration or gate activation.
- [ ] Separate release dependencies: real bank/evidence acceptance, approved financial rules, overrun/incident/settlement policies; no live migration or gate activation.
See [BE-18 specification](docs/production/trade-finance/SALE_PROCEEDS_UTILIZATION.md).


## BE-19 — Treasury overrun funding (PR #57 merged; release gated)
Baseline 8090742, BE-18 merged. Migration 064 avoids concurrent PR #55 migrations 062/063.
- [x] Author independent typed overrun request, clean evidence, versioned approve/execute/cancel, exact budget and funding gap snapshots, zero-gap authorization.
- [x] Author gated atomic treasury contribution, immutable initial funding target, BE-18 allocation integration, pro-rata contribution tracking and reconciliation, scoped API and runtime safeguards.
- [x] Author SQL rollback, independent-session race and restricted-runtime HTTP regression tests.
- [x] Synchronized head 1140872 passed database 48604766267, integration 48604766313 and adapter 48604766294; actual concurrent execution and restricted-runtime HTTP regressions passed. PR #57 merged at 8250c49. No live migration or gate activation.
- [x] Revalidate combined shareholder/overrun guards on PR #55 integration: c1bd637 passed database, restricted backend HTTP, adapter, Admin and Investor CI; staging UAT remains pending.
- [ ] Separate release dependencies: financial rule approval, staging UAT and live bank/evidence acceptance; no live migrations, deploy or activation.
See [BE-19 specification](docs/production/trade-finance/TREASURY_OVERRUN_FUNDING.md).

## Historical Admin Shareholder classification checkpoint (draft at time of entry)
Migration 062 and Admin review/list detail changes prepare Tasks 62–64: classify Shareholder Deal Brokers, permit same-party Buyer and Deal Broker, preserve disabled approval guard and existing permissions. Waiver locking and atomic funding remain blocked in code pending implementation; no production policy approval, deployment, live migration or gate activation. CI pending. See production/admin/TASKS.md.

## Historical Shareholder funding draft checkpoint (superseded by merged acceptance below)
Migration 063 authors gated approved snapshots and atomic treasury stand-in with existing approval, ledger, contribution and refund commands. The new gate defaults false; no approved rule is seeded. Legacy plan waiver guards remain closed. Disposable regression and anonymous projections authored; CI, explicit rule acceptance, restricted-runtime/concurrency and staging UAT remain outstanding. No deployment or live activation.

Restricted-role concurrent approval test and gate-aware Admin/funding summaries authored. Do not count as validated until CI passes; no live UAT or policy activation.

PR #55 draft: first corrected head c1c1bc1 passed all four workflows; additional projection/privacy assertions and BE-18 main integration require fresh CI. No release or staging action.

PR #55: synchronized with merged BE-18, prior SQL syntax defect corrected; database/backend/Admin checks passed at 0e00e55. Additional restricted HTTP, anonymous projection, Admin component and authorization race hardening pending fresh CI. No live migrations, deployments or financial activation.

PR #55: DB/backend/Admin/adapter push CI passed at 8c20551. Cross-client disclosure follow-up adds typed anonymous Investor model, visible waived terms before participation, and model/widget regressions. Fresh Investor CI pending; no live activation.

PR #55 correction: PR-triggered CI at 8c20551 failed existing restricted treasury lifecycle (48603588323, shared-fixture deadlock); restricted shareholder HTTP passed. Admin 48603588340, database 48603588416 and adapter 48603588465 passed. Commit 4285aa9 serializes files sharing a disposable database; explicit multi-session concurrency suites remain enabled. Added UI fail-closed approval guard and regression tests. Preserve incoming Investor disclosure implementation; fresh applicable workflows required. No live changes or main completion increase.

PR #55: all five PR workflows passed at 0078e04 (backend 48604650379, Admin 48604650688, adapter 48604650510, database 48604650665, Investor 48604650748). Main advanced with BE-19 migration 064, so combined validation is required. No live action.

## PR #55 — Shareholder classification and waiver funding (merged; release gated)
- [x] ADM-062/063: migrations 062/063, gated immutable approved terms, independent waiver authorization, exact treasury stand-in and original-source refunds, scoped Admin and anonymous Investor disclosure integrated in main f812a07.
- [x] All five CI workflows on synchronized c1bd637 passed: database 48605579079, backend 48605579211 (44/44 tests, zero skipped), Admin 48605579189, adapter 48605579105, Investor 48605579053. Combined proceeds/overrun/waiver race suites passed. BE-18/19 integrated; restricted-runtime safeguards preserved.
- [ ] ADM-064 staging end-to-end acceptance; ADM-065 approved financial rule/Sharia release; no live migration, deployment or financial activation. ADM-078 engineering merged in PR #63; staging UAT remains open. ADM-084 engineering merged in PR #67; staging UAT remains open.

### ADM-007 dependency reproducibility (development branch)
Actual npm v3 lockfiles generated by Node 24/npm on disposable read-only GitHub Actions run 48629893299, package-lock-only with lifecycle scripts disabled. Both production manifests have committed lockfiles; root ignore fixed, Admin/backend CI and all three production/staging Dockerfiles use npm ci (backend runtime dependency reinstall with --omit=dev). Added two-clean-install dependency-tree comparison and no-deploy container build checks. Backend test-file isolation unchanged. CI and merge pending; no staging deployment, migrations or gate changes. Base-image digests, vulnerability scanning and production secret manager remain separate release controls.

### ADM-007 merged acceptance (supersedes development checkpoint)
PR #60 merged at 7e503cc9600639842281167c44145b1336d2b477 from 2802c29. Actual npm-generated Admin and backend v3 lockfiles originate from read-only CI run 48629893299. All five PR workflows passed (Admin 48630229600, backend 48630229604, adapters 48630229619, staging security acceptance scripts 48630229659, dependency reproducibility 48630230122). Two clean npm ci installs produced identical dependency trees for each app and all three images built without deployment. Disposable backend integration/race tests and test-file isolation retained; separate vulnerability scanning, base-image digest/artifact pinning, secret management and staging UAT remain outstanding. No live migrations, deployments or gate activation.

## ADM-078 — Admin overrun funding workbench

- [x] PR #63 merged at 879194672736bf4f917b3011d2e34e0bd0018328 from f0c4fa85ef63dc2c04657688cc4163ee8b31ee17, synchronized with beb4343. Four workflows passed: database 48668132374, Admin 48668132330, adapter 48668132238, backend 48668132353 (46/46 tests, zero skipped; job 149586661079). Migration 067 adds scoped capability/discovery, exact quote binding, immutable actor-scoped durable journal, independent review, evidence validation, replay, concurrent decision locking and versioned abandonment. Restricted runtime protections retain investment and shipment amendment guards. Engineering complete at gated scope; staging UAT, actual evidence and financial policy/release approval outstanding. ADM-084 remains open. No live migration, deployment or gate activation.
- [ ] Staging end-to-end acceptance with authorized staff and actual evidence; retain all disabled financial release gates pending approval.

## ADM-084 — Admin sales and proceeds workbench

- [x] PR #67 squash-merged at 73b8b310af26ee3ab8e9b416b29252653ee37bb3 from c2beff7e6e4779a0741f869bf5b3ec4012b69f13, synchronized with 396bc0a. Four PR workflows passed: database 48674405785 (job 149608523951), backend 48674405831 (job 149608524327, 46/46 tests, zero skipped), Admin 48674405771, adapter 48674405819. Migration 068 and Admin workbench provide scoped sales/receipt/shortfall/reservation review, exact-cent source balance checks, evidence context, payment exceptions, immutable durable command outcomes, legacy journal wrappers, authorization on replay, canonical payloads and restricted-runtime concurrency/reconciliation regressions. Earlier backend job 149603797097 at ba7c294 failed manager submission with 404; root cause unconfirmed, not reproduced at c2beff7 after adding draft persistence, identity ownership and cross-customer denial assertions. No claim of a confirmed root-cause fix. Engineering accepted at gated scope; staging end-to-end UAT, actual evidence and financial release/policy approvals remain open. No live migrations, deployment or financial gate activation.
- [ ] Staging end-to-end acceptance with authorized staff, actual evidence, and approved financial release policies; retain disabled financial gates.

### ADM-006 local integration (draft)
Dedicated branch codex/adm-006-local-integration; 30-task register and plan committed. Isolated PG18 Compose, local-only actual backend, restricted runtime, signed HTTPS test JWTs, synthetic KYC/Broker/listing fixtures and initial real-browser suite authored. PG18 and browser CI pending; full decisions, stale/concurrent UI, evidence recovery and persisted-state acceptance remain open. Existing PG17 CI and closed financial gates retained. No live migration/deploy/financial activation.

### ADM-006 verified checkpoint — e355109 (draft PR #64)
PG18 PR run 48643855026 job 149500442632 and push run 48643846919 job 149500410441 passed migrations through 064, SQL/race validation and 45/45 backend tests, zero skipped. PG17 backend, Admin and adapter PR checks passed. Both browser jobs reached actual restricted backend startup and signed KYC submission, then failed on malformed Broker fixture SQL; no browser scenarios executed. Correction write blocked; no implementation completion or merge. Detailed evidence and updated 30-task register are in production/admin/docs/ADM-006-ACCEPTANCE.md and ADM-006-TASKS.md. Parent ADM-006 remains UAT pending. No live environment or financial actions.

### ADM-006 — manual correction and first browser acceptance checkpoint
Manual correction 52b58b3 resolved fixture bootstrap. PG18 PR/push and PG17 validation passed. Browser run 48668410578 job 149587615427 executed 7 tests: 3 passed, 4 failed. Full request identity and exact selectors corrected at d0146c9; fresh CI pending. Register: 13 done, 16 partial, 1 open. ADM-006 parent remains open. Preserve ADM-078 acceptance and migration 067 from main; no live actions or gate activation.

### ADM-006 ten-scenario acceptance checkpoint
PR #64 at 61dec2a: both PG18 jobs passed; real browser jobs 149592785955 and 149592751162 passed 7 of 10, including reviewer concurrency, two shipments and individual Broker approval. Scoped KYC check projection fixed in migration 069; tests paced under the unchanged rate limiter. Register 15 verified, 14 partial, 1 open. Additional decision, company, evidence and master-data scenarios authored; full acceptance and merge remain pending. No staging or financial activation.

### ADM-006 migration 069 and remaining acceptance checkpoint
PR #64 at a8ceeea: PG17 and both PG18 validation jobs passed 46/46, no skips/failures; browser runs pending. Extended Broker correction lifecycle, authenticated PDF transport recovery, independent closed Shareholder gate reconciliation, guarded Compose ownership and exact closed-gate checks. Register 15 done, 14 partial, 1 open until actual browser and reset verification. No live environment or financial activation.

### ADM-006 successful intermediate browser checkpoint
00f52a9 push run 48670875361 job 149596253198 passed 10/10 browser scenarios, exact exposure audit, KYC/listing return, actual restricted ledger pre/post checks and clean reset/second startup. Register 17 DONE, 12 PARTIAL, 1 OPEN. Expanded 16-scenario suite and shared-volume guard remain pending; ADM-006 parent open, draft PR #64 unmerged. No live actions.

### ADM-006 shared-volume checkpoint
PR/push browser startup logs at 8d669d2 and 6bc01f2 verified shared-volume refusal and healthy endpoint. Exact gate assertion then failed because the test used a non-existent overrun key and an incomplete inventory; logs showed nine actual switches all false. 99a76f8 corrects the required inventory and verifies every matching switch explicitly false without altering data. Register 18 DONE, 11 PARTIAL, 1 OPEN. Expanded suite still unverified; no merge or live actions.

### ADM-006 verified 15-scenario checkpoint
PR #64 a8ceeea PR job 149597427183 and push job 149597405551 passed 15/15 including KYC lifecycle, company Broker override, listing decisions and master-data audit; guarded reset and healthy second startup passed. 9ac1b43 PG17/PG18 46/46 passed including scoped KYC projection and listing evidence regression. Register 22 DONE, 7 PARTIAL, 1 OPEN. Expanded Broker lifecycle, transport recovery, independent gate denial and strengthened exact financial snapshots await CI. Migration 069 collision with later PR #69 requires coordination before combined acceptance. Parent ADM-006 and staging UAT remain open. No live actions.

### ADM-006 16-scenario checkpoint
9ac1b43 PR/push browser jobs 149602986204 and 149602955694 both passed 15/16. Broker correction lifecycle and independent Shareholder 422 denial passed; nine closed gates and shared-volume protection verified. Sole failure is transport alert locator; corrected with exact intercepted request, failed-request and audit/no-store retry assertions. Register 23 DONE, 6 PARTIAL, 1 OPEN; final exact financial snapshots and all CI still required. Migration collision coordination posted on PR #69 (comment 7604225563). No live changes; staging UAT outstanding.


ADM-006 synchronized with main 2d7e875, retaining merged ADM-084 migration 068 and its gated engineering and staging UAT records. Fresh combined CI required.

### ADM-006 exact reconciliation checkpoint
68b0e58 PR browser job 149605695125 passed 14/16. Independent Shareholder HTTP 422 full-state snapshot passed. Ordinary approval legitimately created a single empty escrow account (migration 063); exact delta assertion corrected to require that account only and unchanged all other rows. Transport alert correction retained. Register 24 DONE, 5 PARTIAL, 1 OPEN. Main 2d7e875 synchronized with ADM-084 migration 068. Latest combined CI required before merge; staging UAT and closed gates preserved.

### ADM-006 combined backend regression — db8ef16
PG17 job 149612674579 and PG18 PR job 149612675602 each failed 1/46: committed manager draft assertion returned 0 rows immediately after HTTP 201; PG18 push 149612637440 passed 46/46. Root cause identified in app.ts: reply.send(201) inside tx callback precedes COMMIT. Same pattern in listing draft route corrected; response now emitted after awaited transaction. Added real delayed-COMMIT observation to both draft regressions and preserved immediate committed ownership/cross-customer denial. No change to grants, ownership, migrations, financial policy or gates. Prior browser push 149605674560 confirmed 14/16, same transport and legitimate empty escrow delta failures. Latest browser fixes and combined backend correction require fresh CI. Register 24 DONE, 5 PARTIAL, 1 OPEN; ADM-006 and staging UAT remain open. Migration #69 collision coordination outstanding.


### ADM-006 commit-order and exact escrow verification
At 3b5a579, PG17 job 149615300181 and PG18 PR/push 149615300228 / 149615279034 passed 46/46, no failures/skips, including real delayed-COMMIT application/listing regressions. Browser jobs 149612675191, 149612637924, 149615300801 and 149615279539 each passed 15/16: exact ordinary empty escrow delta and independent full-state Shareholder denial passed, nine gates and shared-volume guard passed before browser. Evidence test now passes real injected request failure, visible alert, no failed-download audit and actual retry HTTP 200, but Playwright response.body returned empty. Cause of empty inspection not established. Observe original application Blob at URL.createObjectURL handoff, preserve actual network and navigation, require MIME, exact fixture bytes, equality to earlier authenticated API bytes and existing no-store and exactly-one-audit checks. Fresh CI needed; no production evidence behavior changed. Main synchronized through d8dca92 (staging changes preserved); staging UAT remains outstanding. PR #69 migration conflict remains unresolved. Register 24 DONE, 5 PARTIAL, 1 OPEN. No live actions.


### ADM-006 full local browser acceptance — 5c4e3b9
PR workflow 48680144614 browser job 149628526384 (9.4m) and push workflow 48680137896 browser job 149628503281 (9.5m) each passed all 16 scenarios with no failures or skips. Scenario 4 verified exact authenticated PDF bytes at the real Blob viewer handoff, application/pdf, exact size, equality with authenticated API bytes, no-store, one failed request and no failed-download audit, one successful retry audit and cleared error. Independent Shareholder 422 denial preserved exact financial and workflow state; ordinary approval provisioned only the expected empty escrow account; rejection preserved full state. Actual restricted-runtime login, protected ledger SQLSTATE 42501 denial, nine closed gates, unconfirmed/remote/duplicate/shared-volume refusals, confirmed reset and healthy second startup passed in both runs. PG17 job 149628532011 and PG18 PR/push jobs 149628525990 / 149628503796 each passed 46/46 backend tests, zero failures/skips; PR Admin 48680144959, adapters 48680144900, database 48680144619 also passed. Register 29 DONE at this tested checkpoint, 1 OPEN for final synchronized CI, migration coordination and merge. Main advanced by unrelated Deal Broker tracker change a9bc038; preserve it. #69 still contains 069_investor_top_up_history.sql, conflicting with #64 069_staff_kyc_check_read_model.sql; prior coordination comment 7604225563 remains outstanding. No applied migration identity changed. Keep ADM-006 parent open until merge, and actual staging UAT outstanding. No live actions.


### ADM-006 final engineering closure — merged PR #64
PR #64 merged into main at ff3f7fec44be728651b0670bd657678b1a059de1 from validated head e54c12445a98e4da6f5e266301b3896a6401d22f (synchronized main a9bc038, zero commits behind). All five final PR workflows succeeded: Admin integration 48683400125, Admin build 48683400146, database validation 48683400059, backend integration 48683400089 and adapter tests 48683400052. PR browser job 149639843898 and push job 149639821580 each passed 16/16 (9.5m), including exact authenticated PDF recovery, no-store and audit, independent Shareholder denial, protected runtime, nine closed financial gates, shared-volume refusal and verified reset/second startup. PG18 PR/push jobs 149639843447 and 149639821244 passed. Migration coordination resolved by PR #69 commit 8c8d136d1735c0a0f69d3710fc1297f020af02bb: unmerged top-up migration reserved 073 with identical SQL blob 2080e3d2dfd8391d2b3f27e815ad52efdbe02568; 069 retained for ADM-006. Read-only accessible staging migration history through 039 plus staging setup and absent top-up-history function supported the rename. Other operator-managed inventories must be reconciled before deployment; #69 combined fresh/upgrade CI and provider acceptance remain outstanding. All 30 local engineering tasks accepted; actual staging UAT, Firebase/MFA, real scanner and live release remain outstanding. Parent UAT checkbox stays open. No live migrations, deployment, Firebase changes or financial activation.

## Local verification pipeline (12 December 2026)
- [x] Add macOS repository-local verification entry point at `scripts/verify_all.sh`: discover production Flutter packages, run dependency resolution, non-mutating format checks, static analysis, unit/widget tests with coverage, and run npm test scripts for production Node packages with lockfiles.
- [x] Add operator runbook at `docs/development/LOCAL_VERIFICATION_MACOS.md` with prerequisites, command, report locations and explicit boundaries for Supabase, device integration tests, native signing and staging UAT.
- [x] Ignore local verification output in Git; generated reports and coverage must not be committed by default.
- [ ] P0 Run the script on the developer's macOS machine, fix all failures, and attach the consolidated summary. This repository-side environment cannot execute the user's local Mac test suite.
- [ ] P0 Audit all production package manifests and add explicit backend, Supabase pgTAP, integration/device and native checks where the corresponding local services and test harness are available. Never run destructive database resets against shared or production environments.
- [ ] Keep task completion and release acceptance separate: a local green run does not establish live staging UAT, signed-device acceptance or financial policy approval.

## Backend reconciliation — 2026-12-11 (historical checkpoint; see 12 December delta below)
Reviewed main `396bc0a9644b3d939ee6eec6a937cccd42e824de`: recursive inventory, selected actual SQL commands (054–057, 066), backend app/config/server and investor read source, PR metadata and exact-head Actions results. This is a targeted static review, not independent execution of the complete backend or an exhaustive security audit. Historical pending entries above remain evidence of earlier checkpoints; do not treat them as the latest status.

### Merged engineering evidence
- [x] Migrations 040–053, 058–059 exist on main, with registration/listing lifecycle, Deal Broker exposure, master data, staff IAM, consent, approval history, wallet validation, treasury, shareholder and evidence recovery implementation/test files. Full per-task positive/restricted acceptance is not established by inventory alone.
- [x] BE-15 PR #47, head 1a35e3d: database 48569779556, backend 48569779564, adapter 48569779622 passed; merge bffb51a. Remaining evidence and concurrency acceptance stays open.
- [x] BE-16 PR #48, head 2beaa21: database 48570789052, backend 48570788850, adapter 48570788738 passed; merge 1c48028. Remaining unplanned/overrun integration acceptance stays open.
- [x] INV-09 PR #62 merged beb4343; migration 066 reviewed funding wrappers, immutable receipt and legacy replay. Final head 42cbc38 passed database 48658138453, backend 48658138264, adapter 48658138363, Investor 48658138460, native 48658138427. Legal/risk policy and real UAT remain open.
- [x] ADM-078 PR #63 merged; preserve engineering acceptance and outstanding staging UAT as recorded above.
- [x] Latest inspected main push 396bc0a: Admin run 48668716362 passed. This docs commit did not provide fresh full backend CI.

### Open draft integration snapshot (exact inspected heads)
| PR | Head | Actions result | Remaining |
|---|---|---|---|
| #58 BE-20 | c657094 | 3 passed: 48633232474, 48633232461, 48633232518 | sync, remaining incident disposition and amendments |
| #64 ADM-006 | f63f633 | 3 passed; 48671861436 and 48671861446 running | browser/restricted integration acceptance |
| #65 hardening | 970a40f | 3 passed: 48663571352, 48663571404, 48663571471 | deployment compatibility and combined review |
| #66 INV-10 | d6b76fa | 48669669087 passed; 48669669311 failed | native failure and actual DB reconciliation |
| #67 ADM-084 | eb1416f | 4 passed: 48671782019, 48671782028, 48671782143, 48671782231 | remaining mutations/recovery acceptance |
| #68 INV-11 | 2b4f5ae | 48669541108, 48669541130 passed | shared integration and UAT |
| #69 INV-12 | e5b65a94 (tested code) | 10/10 passed; fresh + late PG18 upgrade, 17/17 browser and native smoke | readiness engineering accepted; provider and staging UAT blocked; migration 073 collision resolved |
| #70 INV-13 | e13036e | 48671566171, 48671566214 passed; 48671566293, 48671566150 failed; 48671566111 running | correct failures; bank and payout acceptance |

### P0 findings and remaining backend acceptance
- [ ] Production configuration currently defaults staff MFA to false (production/backend/src/config.ts:7–8); verified DB TLS is opt-in and server binds 0.0.0.0 (server.ts:4–9). Integrate PR #65, validate explicit production defaults, LISTEN_HOST, staging proxy and restricted TLS integration; do not weaken local synthetic tests.
- [ ] Investor holdings aggregation joins refunds before summing contributions/counting rows (investor-read.ts:14–24); verify refund cardinality and aggregate per contribution to prevent fan-out if multiple refund rows exist. PR #65 candidate; require actual-schema reconciliation regression before acceptance.
- [ ] Migration numbering coordination: main contains the explicitly grandfathered 052 pair and skips reserved 065; PR #58 owns 065, #64 and #69 both introduce 069. The historical 052 pair is not a new collision. Verify applied migration inventory and runner identity, coordinate unique pending names without renaming applied migrations, test fresh and existing-schema upgrades.
- [ ] Complete PR #58 gated amendment/incident engineering acceptance; separately complete BE-20-R1–R5 after policy approval and retain staging UAT. Do not invent financial rules.
- [ ] Complete settlement execution, deterministic approved allocation, reconciliation and immutable posting; schema/reference calculator are not execution acceptance.
- [ ] Complete external wallet credit/payout provider decisions, verified bank processing, operational recovery, approved financial/Sharia/legal rules, staging/manual UAT and production release controls.
- [ ] Complete combined restricted-runtime tests, actor binding, migration/worker identity separation, outbox worker, backup/restore, deployment and security acceptance. Preserve all financial release gates disabled pending explicit approval.

No application code changes, live migrations, deployments, Firebase changes or financial gate activation in this reconciliation. Open PRs remain separate workstreams; no merge authorized by this tracker review.


### Iteration 2 — current integration and acceptance delta (11 December 2026)
Main unchanged at 396bc0a. PR #71 remains documentation-only. This snapshot supersedes earlier CI rows for changed heads.
| PR | Exact head (short) | Current observed Actions evidence |
|---|---|---|
| #64 | 9ac1b43 | 48672796658, 48672796604, 48672796632, 48672796609 passed; browser 48672796655 running |
| #65 | ba3d32f | 48673231409, 48673231323, 48673231413 queued |
| #67 | ba7c294 | backend 48673035642 failed; 48673035958, 48673035844, 48673035908 queued |
| #70 | 253241a | 48672964513, 48672964531, 48672964454 passed; 48672964561, 48672964489 queued |
| #72 INV-14 | af341ae | 48672363565, 48672363350, 48672363284, 48672363547 passed; native 48672363200 running |
| #73 INV-15 | c32232f | 48673010727, 48673010749, 48673010773, 48673010715, 48673010902 queued/running |

- [ ] PR #67 actual failure: job 149603797097, npm test, tests/manager.test.mjs:2 manager onboarding with preapproved synthetic identity and clean trading evidence; expected HTTP 200, got 404 not_found (req-9). Investigate fixture and routing/authorization root cause without relaxing assertions; not established as a production defect.
- [ ] PR #66 native run 48669669311 had failed previously; latest job query showed Android 149602642772 unfinished and iOS 149602645930 successful. Verify retry conclusion.
- [ ] Migration reservation coordination (proposal, not authorization): 065 #58, 068 #67, 069 #64, 070 #70, 071 #72, 072 #73; move pending #69 top-up to 073 only after checking all active reservations and applied inventories. Do not rename applied migrations. database/check-migration-identities.sh:8–11 explicitly allows only the historical 052 pair; database/validate.sh:8 requires empty public schema, so upgrade testing remains separate.
- [ ] Shared-file integration: #58/#67 db.ts and sales.ts; #69/#70 wallet.ts; #58/#72/#73 app.ts; #64 server.ts overlaps production hardening #65. Preserve every capability and verify combined CI before merging.
- [ ] Settlement execution confirmed absent: migration 007 lines 94–105 explicitly disallows non-draft state; backend app.ts:89–103 registers no settlement adapter. docs/production/settlement/POSTING_APPROVAL.md specifies typed approval subject, input locks/hash, exact allocation, one journal, zero-balance path and compliance hold policy as future work. Separate engineering implementation from financial policy approval. No fabricated settlement results or activation.
- [ ] Notification inbox (#72) and equity/treasury read views (#73) remain draft-only; do not confuse read projections with settlement posting or outbox delivery.
- [ ] Complete canonical BE-01–32 task mapping against the original roadmap; current main TASKS.md does not enumerate all 32 IDs. No invented task labels or completion counts.


### Iteration 3 — recovered original BE roadmap (11 December 2026)
Original titles BE-01–29 recovered from prior project discussion on 10 December 2026 12:42 UTC; BE-30–32 subsequently recovered from 10 December 2026 14:06 UTC roadmap discussion (iteration 4). Status is source-level unless exact CI is referenced in preceding sections; no blanket acceptance. Original BE-19 differs from later implementation numbering, preserve both.

| ID | Original title | Status | Evidence / remaining |
|---|---|---|---|
| BE-01 | Staging security and authentication | Partial | config.ts/server.ts; #65 pending, MFA/UAT |
| BE-02 | IAM and user administration | Implemented slice | 047; staff-iam tests; actual provisioning acceptance |
| BE-03 | Approval engine completion | Implemented slice | 037/043/049; approval-lifecycle tests; complete cross-domain acceptance |
| BE-04 | Investor registration and KYC | Implemented slice | 027/041/048/058; restricted-onboarding and evidence tests; #64 UAT |
| BE-05 | Deal Broker registration | Implemented slice | 028/041/044; manager test; #67 regression |
| BE-06 | Master data and configuration | Implemented slice | 045/master-data.ts; master-data tests |
| BE-07 | Listing lifecycle completion | Implemented slice | 030–035/042/046/052/059; listings tests; policy acceptance |
| BE-08 | Investor read API completion | Partial | 040/050/investor-read.ts; #65/#66/#73 |
| BE-09 | Wallet and investment validation | Merged gated slice | 051/066; #62 five passing workflows recorded above |
| BE-10 | Staging integration and regression testing | Open | ADM-006 #64; actual staging UAT |
| BE-11 | Treasury funding completion | Merged gated slice | 015/026/039/052; restricted-treasury tests; stale requests acceptance |
| BE-12 | Shareholder management and deposit waivers | Merged gated slice | 053/059/062/063; #55 five passed above; policy/UAT |
| BE-13 | Listing cancellation and refunds | Implemented gated slice | 054/063; exact refund and source reconciliation; edge cases open |
| BE-14 | Withdrawal and approval engine | Implemented gated slice | 055; #70 reviewed destination and UI pending; payout absent |
| BE-15 | Shipment execution and step management | Merged gated slice | 056 #47 three passed above; remaining evidence/concurrency |
| BE-16 | Expense management and approvals | Merged gated slice | 057 #48 three passed above; 061/064 extensions |
| BE-17 | Sales invoices and receipt management | Merged gated slice | 060 #52 three passed above; #67 command acceptance |
| BE-18 | Escrow and proceeds utilization | Merged gated slice | 061 #54 three passed above; #67 workbench |
| BE-19 | Live shipment plan amendments | Draft / numbering changed | Original scope #58; later BE-19 treasury overrun #57 merged 064 |
| BE-20 | Incident, loss and write-off management | Partial — authorized scope separation | #58 gated amendment/incident/zero-recovery/preflight candidate requires fresh CI; BE-20-R1–R5 policy and implementation, staging UAT remain open |
| BE-21 | Settlement calculation and approval | Partial — authorized scope separation | Gated reference calculation, evidence and diagnostic review integrated in PR #86 candidate; BE-21-R1/R2 outstanding; 007 draft guard retained |
| BE-22 | Profit distribution and ledger posting | Partial — authorized scope separation | Exact-cent allocation and journal preview/revalidation integrated in PR #86 candidate; BE-22-R1/R2 outstanding; no posting adapter enabled |
| BE-23 | Notifications and background workers | Partial — authorized scope separation | Scoped in-app worker and withdrawal notice acceptance in PR #86 candidate; BE-23-R1/R2 outstanding; no external provider or production worker activation |
| BE-24 | Dashboards and reporting APIs | Partial — authorized scope separation | Bounded reporting and export API foundations in PR #86 candidate; BE-24-R1/R2 outstanding; no production processor activation |
| BE-25 | External payment integration adapters | Open | #69 readiness only; #70 hold only; provider undecided |
| BE-26 | Database backup, restore and migration management | Open | validate.sh fresh only; upgrade/restore acceptance missing |
| BE-27 | Dependency security and reproducible builds | Partial | #60 five passed above; vulnerability scans/pinning pending |
| BE-28 | Monitoring, logging and alerting | Partial | app.ts health endpoints; operations acceptance absent |
| BE-29 | Performance, concurrency and security testing | Partial | DB explicit race scripts and restricted tests; combined/load/penetration pending |
| BE-30 | Financial reconciliation and release validation | Partial — authorized scope separation | Noncertifying diagnostics and immutable history in PR #86 candidate; BE-30-R1/R2 outstanding; no release certification |
| BE-31 | Production infrastructure and deployment | Open | Production secrets, network, verified TLS, restricted roles, backup/restore and approved deployment |
| BE-32 | Final UAT and release acceptance | Open | Actual authorized staging UAT, signed acceptance and release prerequisites |

Fresh exact-head CI delta: #58 c657094 3 passed; #64 68b0e58 five pending (48673586114, 48673586101, 48673586125, 48673586237, 48673586104); #65 e27d711 adapter 48673850638 passed, backend 48673850640 and staging 48673850660 queued; #66 native 48669669311 running, Investor 48669669087 passed; #67 ba7c294 three passed 48673035958/48673035844/48673035908, backend 48673035642 failed; #68 two passed; #69 five passed including native 48670979062; #70 253241a three backend/database/adapter passed, Investor 48672964561 failed, native 48672964489 queued; #72 af341ae all five passed including native 48672363200; #73 c32232f three backend/database/adapter passed, Investor 48673010902 failed, native 48673010727 queued; new #74 isolated demo 239e76b two pending 48673473769/48673473755. Main unchanged. No new merge acceptance.
- PR #67 manager failure stack precisely tests/manager.test.mjs:24:305, initial submission POST, not evidence download. manager.ts:28 maps P0002 to 404; migration 028 historical command selects actor-owned application FOR UPDATE and raises P0002 when missing. Inspect effective replacement in 041, actual draft response ID and actor ownership; no proven root cause yet. Preserve existing authorization. #70 job 149603567147 failed flutter test; #73 job 149603718373 failed flutter test (expected hit-testable Switch, found zero); no backend failure inferred from these UI failures.
- Settlement specification ST-01–09 requires all obligations resolved, exact snapshot/hash, independent approval, one atomic journal, compliance hold and stage 6 only after posting. FINANCIAL_RULES_DRAFT.md explicitly leaves fee rounding, excess losses, corrections, unpaid obligations, shareholder Sharia and compliance hold treatment unresolved. Do not invent approved rules. Migration 007:94–105 draft-only guard is intentional; not a defect to bypass.
- Preserve proposed top-up 073 reservation only after all PRs (including #74) and applied inventory verified; no renames or cross-branch mutations in this review.


### Iteration 4 — full original roadmap recovered; ADM-084 merged
Main inspected 73b8b310af26ee3ab8e9b416b29252653ee37bb3. Original BE-30–32 recovered from previous roadmap discussion (2026-12-10 14:06 UTC). All 32 titles known; original BE-19 numbering distinction remains. Earlier pending snapshots are historical.
- [x] ADM-084 PR #67 merged at 73b8b31 from c2beff7e6e4779a0741f869bf5b3ec4012b69f13. Final PR workflows passed: Admin 48674405771, backend 48674405831, adapter 48674405819, database 48674405785. Migration 068 and durable sales/proceeds command journal integrated; staging UAT and financial release remain open.
- [ ] Prior manager submission 404 superseded by passing final CI: final commit adds persisted draft identity and ownership assertions and foreign submission denial before legitimate submission. Effective migration 041:132–137 resolves authenticated actor and locks only owned application; missing application produces P0002. No production registration command change in final fix; intermittent original root cause not proven. Repeat isolated and combined tests without weakening authorization.
- [ ] Main push at 73b8b31: adapter 48675121060 passed; database 48675121093, backend 48675121024, Admin 48675121159 queued at inspection.
| PR | Inspected head | Current CI evidence |
|---|---|---|
| #58 | c657094 | 3 passed (previous exact IDs) |
| #64 | 68b0e58 | 48673586237/48673586104/48673586101/48673586125 passed; 48673586114 running |
| #65 | e27d711 | 48673850638/48673850660/48673850640 passed |
| #66 | d6b76fa | 48669669311/48669669087 passed |
| #68 | 2b4f5ae | 48669541108/48669541130 passed |
| #69 | 08b480b | all five passed (previous IDs) |
| #70 | 75128d6 | 48674355191/48674355190/48674355229/48674355266 passed; 48674355186 queued |
| #71 | 0b79b1f | no PR-triggered workflows returned; docs only |
| #72 | af341ae | all five passed (previous IDs) |
| #73 | 9b87992 | 48674336184/48674336075/48674336072/48674336047 passed; 48674335955 running |
| #74 | e37cd67 | 48674443357 passed; 48674443425 running |
| #75 | 465c72f | 48674517117 queued; 48674517137 running |
| #76 | 8be056f | 48674678130 running |

- [ ] Migration coordination: 068 now merged. #64/#69 still collide at 069; 070 #70, 071 #72, 072 #73 confirmed, #75/#76 add no migrations in inspected file lists. Proposed 073 top-up remains unassigned in code; confirm deployed inventory before change. 065 remains reserved by #58. Preserve historical 052 pair.
- [ ] Runtime review: db.ts:39–55 checks reachable roles, ownership, raw posting and protected table writes including sales_command_journal. Verify explicit denied execution of renamed internal sales/proceeds functions and ownership of SECURITY DEFINER routines, including indirect memberships; current startup guard only explicitly checks two raw posting functions. No demonstrated runtime bypass from inspection alone.
- [ ] Evidence recovery: migration 058:6–12 scopes to active customer, application.submit and own active clean evidence metadata, caps at 100 ordered by ID. No proof of actual encrypted blob availability in that query. Test missing/corrupt blobs, deterministic ordering and >100 evidence versions; verify storage/scanner UAT separately.
- [ ] Funding replay: migration 066:28–43 checks gate, actor, listing, advisory key and prior review equality before delegating to underlying command; immutable receipts and revoked raw funding grants exist. Verify combined restricted-runtime and lock ordering after #58 and #67. Gate-closed replay intentionally fails closed; no policy override.
- [ ] Financial reconciliation: BE-30 remains open; run combined cancellation, expense, receipt, proceeds, treasury and investment race suites, exact journal/escrow reconciliation, upgrade and settlement acceptance. BE-31/32 remain open. No live operations.


### Iteration 5 — post-merge regression and synchronized tracker (11 December 2026)
Main inspected 2d7e875b6b92d42c37d26fdec4460fb3d4412ed3. Preserved main ADM-084 tracker changes and Admin tracker untouched. Original 32-task mapping retained; implementation slices are not release acceptance.
- [ ] P0 BE-05/07/10/29: main 73b8b31 post-merge backend workflow 48675121024 failed (job 149611009270), manager.test.mjs:28 expected one persisted draft row, found zero after successful 201. Database 48675121093, Admin 48675121159, adapter 48675121060 passed. Latest docs main 2d7e875 Admin push 48675230729 passed; not a fresh backend run.
- [ ] Root cause at source level: app.ts:58 calls reply.code(201).send inside tx callback; db.ts:35 commits after callback returns. Migration 029 returns inserted application ID and audit within same transaction; migration 041 correctly denies nonexistent/foreign application. Premature 201 can race visibility on another connection. listings.ts has equivalent draft response defect. #64 3b5a579 includes both fixes and deterministic delayed-COMMIT fixture; #65 c572df4 includes application fix. Coordinate shared app.ts/server.ts with both branches, retain delayed-COMMIT tests for both routes, verify commit failure yields no success, no weakened ownership checks. Do not duplicate implementation or certify until merged main CI passes.
- [ ] ADM-006 #64 browser 48676352592 job 149615300801: 15/16 passed. admin.spec.mjs:120 authenticated recovery HTTP 200 but body empty rather than %PDF-. PG18 job 149615300228 passed. Keep exact payload and audit assertions, investigate response capture/transport before claiming backend storage defect.
| PR | Inspected head | Exact current workflow evidence |
|---|---|---|
| #58 | c657094 | 48633232518/48633232474/48633232461 passed |
| #64 | 3b5a579 | 48676352740/48676352587/48676352571/48676352727 passed; 48676352592 failed |
| #65 | c572df4 | 48676371457/48676371409/48676371594 passed |
| #66 | d6b76fa | 48669669311/48669669087 passed |
| #67 | c2beff7 | merged; final PR evidence retained, main regression above |
| #68 | 2b4f5ae | 48669541108/48669541130 passed |
| #69 | 08b480b | 48670979299/48670979082/48670979316/48670979062/48670979008 passed |
| #70 | 75128d6 | 48674355186/48674355190/48674355229/48674355266/48674355191 passed |
| #72 | af341ae | 48672363547/48672363200/48672363565/48672363350/48672363284 passed |
| #73 | 9b87992 | 48674336047/48674336075/48674336072/48674336184/48674335955 passed |
| #74 | e37cd67 | 48674443425/48674443357 passed |
| #75 | 465c72f | 48674517117/48674517137 passed |
| #76 | 8be056f | 48674678130 passed |

- [ ] BE-26: #64 latest files still reserve 069 for staff KYC, #69 top-up also 069; proposal 073 remains pending deployed inventory and branch owner coordination. Historical 052 pair explicitly exempt; do not rename applied migration. Fresh schema runner is not an upgrade ledger.
- [ ] BE-29/30: migration 068:80–101 revokes PUBLIC and trade runtime execute from 11 renamed internal sales/proceeds commands; 155–156 grants scoped public wrappers. 105–115 locks actor journal row then sale/shortfall for relevant commands; 217–218 legacy path acquires actor/key advisory lock then journal row. Migration 066:31–36 locks party, listing, advisory funding key. No demonstrated inversion from these excerpts alone; build full cross-domain lock graph and verify effective ACL across reachable roles and direct denied calls, including #58 combined tests.
- [ ] BE-04/10: 058 metadata recovery bounded to 100 clean own documents, order by UUID ID; deterministic latest selection and actual encrypted file existence/integrity must be tested, not inferred from metadata. No relaxation of evidence checks.
- [ ] BE-21/22/30: settlement draft-only guard and approved-rule prerequisites remain; independent approval, exact journal conservation, zero-escrow and compliance holds pending. No financial policy invented or gate activation.
- [ ] BE-31/32: actual staging UAT, deployment credentials/security, restore, production authorization and signed release remain open. Documentation reconciliation does not certify failed main.

- [x] Parallel PR #77 merged at dacf654 (staging preflight, MFA acceptance tooling, synthetic customer tooling ADM-017/089/090); main push Admin 48678256478 and staging security 48678256475 passed. Actual staging MFA, credentials, operator UAT and production approval remain open. No backend source or root tracker change in #77; preserve all staging/Admin files in synchronization. No live action performed.


### 12 December 2026 — PR reconciliation delta
Reviewed main `71dd63ed7dc023f8812b4abf0a9a969e143cafb5` and PR heads; retain all earlier observations as historical, not current acceptance. PR #64 and #65 are merged; the main tracker above records #64's full local engineering acceptance and migration 069 coordination with #69 (073). PR #68 closed as superseded by #81 at 7a3aeddc; its exact head is an ancestor of #81. PR #81 remains open with combined integration and conflict resolution outstanding. #58 remains draft at 961138b2, with no exact-head PR/push workflow runs returned and unresolved incident disposition policy. #84 at e3b825c1 corrects migration 074 dollar quoting; fresh CI pending. #83 at 1e5232e8 has nine successful hosted-runner workflows and three in progress at inspection. Preserve all staging UAT, upgrade, settlement, worker and financial release gates. No application files changed in this reconciliation; no live migration, deployment or activation.

### 12 December 2026 — hosted CI and consolidation update
Main synchronized to `54768fdbb1a690b4eb72650893d3e56b7ea6b594` (PR #83, validated head `1e5232e8e4f5ab09b72692b8e5ddaeb60b2f3204`, all 12 PR workflows passed, including browser/PG18 48918878239 and Investor native 48918878230). Preserve the complete GitHub-hosted runner configuration and manual-only staging deployment. PR #81 conflict resolved at 86b97266 and #75/#76 superseded at c5c366d0; their original heads remain in the combined candidate's ancestry, not independently accepted or merged into main. PR #84 at 426c88b3 includes adapted synthetic browser source tests; generation 48918279848 was interrupted by runner shutdown, not a proven contract defect. Fresh exact generation, integration acceptance and staging UAT remain outstanding. This PR changes only TASKS.md relative to synchronized main; historical test observations are not release approval. No live migration, deployment or financial activation.

**PR #69 acceptance checkpoint (12 December 2026):** synchronized head `3dede7474afa8df3155371c5c16f55ff6db83e19` against main `93e32c5e`; Admin contracts 48926222584 (generation, exact checked-in declaration comparison and typecheck), database 48926222583 (fresh migration 073), backend 48926222609 and PG18 job 150477254610 (real actor ownership/no-posting regression) passed. Security 48926222595, adapter 48926222715, financial reference 48926222585, Admin build 48926222640, Investor 48926222603 and isolated demo 48926218422 passed. Native 48926222735 and browser job 150477254830 were still in progress at this checkpoint. A dedicated disposable PG18 late-application regression is authored because the standard validator only accepts a fresh schema; no upgrade execution claim until its job passes. Migration 073 stays unchanged; provider/funding policy and staging UAT remain outstanding. No live migration, deployment, financial activation or other PR modifications.

**PR #69 final engineering acceptance (12 December 2026):** tested head `e5b65a943cb6cc4dd0eea020e68785dc15bee1e7`, synchronized main `93e32c5e`, passed all ten PR workflows: database/upgrade 48927463584 (jobs 150481328608 and 150481328733), PostgreSQL 18/browser 48927463667 (jobs 150481329671 and 150481329844, 17/17 real scenarios in 10.6m), native 48927463513 (Android 150481328565, 55.7 MB disposable signed APK; iOS 150481328916, 24.5 MB unsigned Runner.app), API generation/drift 48927463551, backend 48927463564, Investor 48927463570, Admin build 48927463512, security 48927463622, financial calculator 48927463550 and adapter 48927463587. Late migration 073 succeeded against a baseline including 074, 075, 076, 085 and 086, preserving existing payment records, exact cents, ownership and financial state. No provider, initiation, posting, new financial write permissions or gate activation. Provider selection, fee/finality/reconciliation policy, payment adapter, actual staging/device UAT and operator-managed migration inventory remain open. Engineering readiness only; merge status is tracked by PR #69. This documentation-only reconciliation changes no executable inputs.


## Investor WS-01 — Portfolio and wallet integration (INV-019/020)

Candidate only: combine PR #66 d6b76fac and PR #68 2b4f5aeb on main 980154ce. Both independent heads passed Investor and native CI (48669669087/48669669311 and 48669541108/48669541130). Shared Flutter files reconciled; fresh combined tests, positive PostgreSQL and actual Flutter integration acceptance, exact ledger reconciliation and staging UAT remain open. No live migrations, deployments or financial gate activation.


### WS-01 version and settlement source audit (11 December 2026)
At 2403fb72 all nine workflows were queued (48807533402, 48807533482, 48807533371, 48807533676, 48807533647, 48807533640, 48807533420, 48807533378, 48807533525). Effective funding 046/066 and listing guard 063 pin the approved revision; cancellation 054 is terminal. Detail now rejects ambiguous historical groups before journal reads and binds the selected listing version; portfolio ordering includes a version tie-breaker. Read BLoC clears on explicit version conflict. Migration 007 still rejects all non-draft settlement states; positive actual posted-settlement acceptance is backend-dependent, not simulated by disabling triggers. PR #58 migration 065 extends progress JSON without removing existing keys; combined CI and effective schedule/collection acceptance remain pending. Keep staging UAT, all release gates and original PRs open.

WS-01 follow-up: add real draft allocation exclusion under `SET LOCAL ROLE shehnat_api_trade` in a rolled-back disposable transaction, assert settlement approval denial and retain actual restricted HTTP read checks. Client validates posted allocation arithmetic using BigInt and holding identity. Positive **posted** settlement cannot be generated by the effective production producer yet; no disabled triggers or fabricated financial posting. Fresh combined CI remains required.


### WS-01 CI recovery and synchronization (12 December 2026)
Previous candidate a09dee86 and compatibility 5d8556af had 29 failed runs with missing execution evidence. Main now 2634354b (PR #66 merged), self-hosted macOS ARM64 shehnat runner; main Investor 48832886264 and native 48832887156 passed, and PR #68 head 33098e17 Investor 48849673688/native 48849673629 passed. Preserve all main workflow/local PostgreSQL changes, every #66 implementation, latest #68 session-revocation/filter/view regressions, and WS-01 version/settlement/ledger/actual-route safeguards. Integrated engineering acceptance, BE-20 combined acceptance and staging UAT remain pending. Do not activate financial gates. Positive posted settlement remains backend-dependent. Wallet deduplication assumes one wallet entry per transaction for a party; revisit if multi-entry same-wallet postings are introduced. No obsolete reruns.

### WS-01 main synchronization — 12 December 2026
PR #68 is closed as superseded, with its exact head retained in this candidate's ancestry. Previous head 7a3aeddc passed eight of nine PR workflows; local Admin integration 48892575870 failed. Preserve all existing acceptance requirements, including BE-20 compatibility, actual ledger reconciliation, missing posted settlement producer and staging UAT. Fresh synchronized CI required; no gate activation.

**PR #81 synchronization checkpoint (12 December 2026):** Candidate head `c5c366d0` had eight successful PR workflows; Admin local PostgreSQL 18 integration 48920025881 failed because its browser job 150456629749 used `wait -n` on macOS Bash 3.2. Main `21607d81` contains the portable supervision fix and hosted-runner configuration; preserve these, the merged top-up and notification contracts, and both branches' historical evidence. Fresh combined workflow, migration compatibility, financial reconciliation and route/session acceptance remain required. Positive posted settlement remains dependent on an approved backend producer; multi-entry wallet deduplication remains a separate backend dependency. Staging UAT, provider approvals and financial gates stay outstanding. No live actions.

## BE-20 main synchronization checkpoint — 2026-12-12
- Integrate candidate 961138b2 with main 93e32c5e (merged #84); preserve hosted CI, accepted Admin contracts and all existing migration identities. Prefix 065 is reserved and absent from main; no live inventory or application attempted. Preserve original migration 065 and its three smoke suites, explicit amendment race and restricted HTTP fixture. Add three exact SQL-derived staff command receipt schemas, including nullable amendment revision/cycle and replay-optional fields, extending the strict ADM-010 inventory to 85 staff + 3 common + 9 shared = 97 operations. Keep current main's generated artifact intact until actual combined generator output is available; mandatory byte comparison remains enabled. Fresh CI required, no pass claimed.
- No scope reduction or invented financial policies. Resale, verified insurance/salvage recovery and late recovery disposition remain pending approval and implementation; retain draft and no merge of incomplete BE-20 scope. All gates remain closed, staging UAT separate. No live migrations or deployment.

## BE-20 exact generated declarations recovery — 2026-12-12
- Head `270d9c6f`: generation and repeatability passed, 85/85 staff and 97/97 audited operations, 19/19 contract tests passed with no skips. API workflow 48926817912 job 150479222142 failed only at mandatory tracked declaration diff; typecheck skipped by that failure. Artifact 16596052514 archive SHA256 `a4b0c1bf63ddeadf6822b693ea7676367d5e9cdfd46241e4adc3ede40ecea5a4`; exact schema 586546 bytes, SHA256 `5140deb3b2b4cfdb7ef1cbb2280dbcbd52bd334f1ffc34149dd58851ffb6d71b`, Git blob `fa2ab9fe17704dec15f56bc4c1c6ec9b0cd99c28`. Reconstructed four emitted diff hunks against tracked blob and independently matched downloaded artifact's Git blob; no manually invented declarations or drift exemption.
- DB validation 48926817934, PG17 backend 48926817929, PG18 validation job 150479222822, adapters 48926817855, security 48926818224, financial 48926817966, Investor 48926817913 and isolated Investor demo 48926812439 succeeded. PG18 70/70 restricted backend tests, explicit concurrent amendment approval (one revision, unchanged original plan and ledger). Real browser job 150479223017 in workflow 48926817998 still running at inspection; no pass claimed. Fresh exact-head validation required after declaration update. No scope reduction, live migration, deployment or gate activation. Financial incident resale/recovery policies remain unresolved.

## BE-20 approved-requirement audit and nonposting resale preparation — 2026-12-12
- Exact accepted baseline d696de50da778d0ae92b39f47e85af866044986d: nine fresh PR workflows passed. API 48928092026 (97/97, 19/19, tracked drift passed), Admin 48928092092 (87/87 unit, 4/4 synthetic), database 48928091945, backend 48928091971 (70/70), PG18/browser 48928092040 (70/70, 17/17 job 150483402173), Investor 48928092190 (job 150483400015), security 48928092043, financial 48928092057, adapters 48928092024. No live acceptance implied.
- Sources: business-req/BUSINESS_REQUIREMENTS.md §5.4 items 9–10, §6.3; trade-finance/FUNCTIONAL.md TF-07/09/11, TRADE_CASHFLOW.md, LEDGER_INTEGRATION.md, SHIPMENT_SALES_RECEIPTS.md; financial-rules/FINANCIAL_BUSINESS_RULES.md (candidate), settlement/FINANCIAL_RULES_DRAFT.md (not approved for production). Business baseline: operations proposal, independent staff approval; replacement buyer and destination-country restriction check; sale amount and document; shareholder resale owner approval and market-price check; owner decides shareholder listing classification; only actual verified receipts count as cash; zero or verified insurance/salvage writeoff and pro-rata loss; original history retained. No new settlement formula approved.
- Implemented nonposting POST /api/v1/staff/shipment-incidents/:id/resale-preflight with version/operations scope, replacement buyer input (known party or external name), current country screening using existing destination/all restrictions, clean shipment-scoped sale invoice and exact cents (existing sales amount bounds), known shareholder flag and owner/market review prerequisites. No approval, sale, receipt or cash created, no stored classification, result always financialExecutionAuthorized=false. Identity verification still required; recheck all prerequisites at future execution. Isolated SQL fixture tests deny unauthorized maker, same buyer, stale version, wrong evidence and restricted destination; known shareholder requirements and unchanged financial state. 98-operation contract inventory candidate (86 staff + 3 common + 9 shared); retrieve exact generator artifact after fresh CI. Positive zero-writeoff unchanged.
- Policy approvals still required: (1) replacement sale treatment when prior invoice/receipts/refunds/allocations exist, buyer identity proof, acceptable market-price evidence and owner decision versioning; (2) whether shareholder classification changes apply only prospectively or to existing treasury economics and how pinned terms/consent are handled; (3) insurance/salvage claim proof, payer and bank verification, partial/excess/combined recovery and closure rules, original receipt reconciliation; (4) late receipts before settlement vs after settlement, allocation/refund, correction journal, beneficiaries and paid-distribution adjustments. Existing BE-17 independently verified USD receipt/identity registry rules are applicable foundations, not permission to post new recovery types. No financial execution added. Staging UAT pending; PR stays draft until full scope accepted or explicit separation approved.

## BE-20 authorized scope separation — 2026-12-12

Explicit project-owner authorization received to separate the incomplete financial incident requirements from PR #58, and merge the completed gated engineering only after full fresh CI acceptance. This is not approval of financial policy, production deployment, migration application, or gate activation.

- Candidate engineering scope: immutable shipment amendment overlays, incident reporting and independent decisions, restricted zero-recovery write-off, operational takeover, revised forecasts, and nonposting resale preflight. Previous head `72ba4aeb101a77fe19f685d42261d9b41e945633` passed API 48931888823 (98/98 operations, 19/19 tests, generation repeatability, mandatory exact drift and typecheck), backend 48931888880 (71/71, job 150495909326), PG18 job 150496000764 (71/71), database 48931888775 (including resale fixture and amendment race), Admin 48931888771, Investor 48931888778, security 48931888815, financial reference 48931888795 and adapters 48931888804. Real browser 150496001032 still in progress at checkpoint. Exact generated schema blob 0bdc96c9b201fe0a60452b44e8d5148c024be157 retained. Synchronize main `5b55a2b62023cd7e763bce2638fae60bd060c212` (including Investor integration); require fresh acceptance of combined head; no earlier pass substitutes for it.
- [ ] BE-20-R1 — Financial resale execution: approve replacement buyer identity evidence, treatment of previous invoices/receipts/refunds/allocations, market-price proof and versioned owner approval; implement gated independently authorized execution with rechecked compliance, evidence, immutable history and reconciliation.
- [ ] BE-20-R2 — Shareholder reclassification: approve prospective/retrospective treatment, pinned terms, consent and existing treasury economics before implementation; preserve owner approval and market-price review.
- [ ] BE-20-R3 — Insurance recovery: approve claim/payer/bank proof, verified receipt allocation, partial/excess/combined recovery and closure/reconciliation; implement only after policy approval.
- [ ] BE-20-R4 — Salvage recovery: approve verified proceeds evidence, payer/bank proof, allocation and closure including combined recovery and original receipt reconciliation; implement only after policy approval.
- [ ] BE-20-R5 — Late recovery disposition: approve pre-/post-settlement allocation, refund, correction journals, beneficiary and paid-distribution adjustments; implement only after policy approval.
- [ ] BE-20 release acceptance: staging UAT, live scanner/bank verification where applicable, operator-managed migration inventory/upgrade coordination and all existing financial release requirements remain outstanding. Financial execution remains disabled; preserve trade.shipment_amendments_enabled=false, finance.shipment_zero_writeoff_enabled=false and all existing gates. No scope item above is completed by separating it. No new financial rules or permissions.

This checkpoint supersedes only the earlier requirement to keep PR #58 draft until full financial scope completion: owner-approved separation permits merging the completed gated scope after full fresh engineering acceptance. BE-20 as an overall business requirement remains partial.

## CI browser batch acceptance — authorized 2026-12-12

- Individual PRs: real local-stack browser acceptance is DEFERRED, not passed. All applicable other checks (including PostgreSQL 18, mandatory API drift, backend, security, financial and synthetic browser checks, and Investor browser-origin locking) remain required. This supersedes the earlier per-PR full real browser acceptance requirement for PR #58; no other acceptance or financial safeguard is waived.
- Main: integration workflow observes every main push, including documentation-only merges, and counts distinct merged PRs into main whose merge commit is reachable from the candidate but not the last successfully tested main SHA. At 10 or more, run the unchanged complete browser suite. An actual successful browser job on main is required to advance the checkpoint; skipped, failed, cancelled, non-main and missing evidence do not count. If no checkpoint can be established, run the suite to establish one. API errors fail the decision job rather than silently defer. Manual workflow dispatch can run the suite sooner; only successful main runs advance the main checkpoint. Concurrent pushes may consolidate more than ten PRs into the next tested main revision.
- Release: before staging deployment the manual workflow requires a successful actual real browser job for the exact main SHA; deferred PR acceptance is not sufficient. No production deployment workflow is present in this repository; production release must remain blocked until exact release revision browser acceptance and staging UAT are verified, in addition to all existing release requirements. No live migrations, deployment or financial activation authorized by this change.
- PR #58: BE-20-R1–R5 remain incomplete, with policy approvals and financial gates unchanged. Real browser acceptance of integrated main remains outstanding until recorded by the batch or manual run. Merge only after applicable non-browser checks pass at the final synchronized head. No skip ci.

## PR #70 synchronized browser deferral and engineering evidence — 12 December 2026

PR #70 at 0f732c1ca27a8ed6e06db0a13b4489c55ea96580 passed all ten non-browser workflows (API 48933629659, database 48933629712 including migration 070 job 150501630147, restricted backend 48933629713, PG18 job 150501637798, Investor analysis/unit/widget/web job 150501650253, Admin job 150501630323, Android 150501708307, iOS 150501708646, security 48933629671, financial calculator 48933629677, adapters 48933629666). All three browser paths were skipped. Prior Chrome failure and unverified harness correction remain recorded for consolidated acceptance. Main advanced to 66019de9b8f9a484c2564142313990fe86a94c2b via #58: preserve its automated merged-PR counter, fail-closed browser policy, exact-revision staging gate, BE-20-R1–R5 and all existing release safeguards. The consolidated integration workflow now includes Admin Playwright and Investor Chrome as separate jobs under the same browser-policy decision; exact revision release evidence requires all three successful actual browser jobs. Standalone Admin and Investor workflows retain manual dispatch, and automatic browser execution is deferred. The main policy counts distinct merges since the last accepted checkpoint; #70 counts once merged, not while open. Fresh combined non-browser CI and exact generated schema drift required before merge. Staging UAT, bank onboarding, external payout, financial reconciliation and policy approvals remain outstanding. No other PR changes, live migrations, deployments or gate activation.

### PR #73 / INV-15 integrated read-only candidate (12 December 2026)
- [x] Read-only engineering acceptance at the synchronized code candidate (evidence below; any later head requires applicable verification).
- [ ] Real browser acceptance: explicitly deferred under current main's batch policy, not passed; retain mandatory consolidated and release checks and staging UAT.
- [ ] Separate policy-dependent INV-15 requirements remain outstanding; no settlement execution or external payout activation.

Engineering candidate `f2f0cf35ca8268e60ec3f1e740d6361e1515c06e` synchronized with `66019de9`: all ten PR workflows succeeded. PostgreSQL fresh validation 150504716871; late 072 upgrade with synthetic historical ledger reconciliation, 51-row pagination, two shareholders, mismatch/draft exclusion and unchanged financial state 150504717095; 073 upgrade 150504717124; restricted backend 150504716886 (74/74, no skips); PG18 restricted validation 150504797053; exact generated declaration drift 150504716964 (blob ec5a28800cb02c1841a716c8d4544160089f0a79); Investor 150504716984 (164 Flutter tests, two browser-origin contribution tests, web build, fail-closed routes and delayed equity session response); Android 150504717168 and iOS 150504717369 passed. Combined BE-20 contracts and migrations retained. Real browser policy job 150504796841 explicitly deferred PR browser testing; browser 150504888589 skipped, previous browser 150501459918 cancelled. Neither is a pass. Consolidated real-browser acceptance and exact-release browser acceptance remain required, as does staging UAT. No deployed settlement posting producer or payout activation; historical fixture is disposable CI only. Capital valuation, ownership percentages, treasury profit computation, distribution allocation and execution remain policy-dependent and incomplete. No financial gate change.

- Combined #70/#73 integration requires fresh acceptance after main `0b9548c2`; preserve migration 070, reviewed withdrawals, all three deferred browser paths and the existing financial gates.

## Backend Batch 1 iteration 11 — 2026-12-12 (candidate checkpoint)
- BE-21 37216df7: exact generated API drift passed 48935288045; preceding implementation backend build passed. PG18 and Admin build remain pending.
- BE-22 2d45cfa2: backend 48935012169, API 48935012163, security 48935012141 passed; PG18 job 150506118336 passed. Browser job 150506118547 failed readiness with curl exit 7; retain failure for consolidated browser acceptance, no pass inferred.
- BE-23 8248d32c: adapter, financial reference, Investor, API and security passed; database/backend and PG18 pending. Positive domain transactions and provider/consent policy remain outstanding.
- BE-24 9e1fb04b: repaired TypeScript route corruption from backend job 150506446960 and API job 150506446856. Fresh verification required.
- BE-30: positive operator import/replay, exact-byte retrieval, bounded cursor traversal and unauthorized denial SQL authored; actual SQL execution pending. No provider finality, settlement posting or certification.
- Migration collision audit against main 66019de9: BE-23 074/076 conflict with merged Admin IAM/broker migrations; BE-24 075/086 conflict with Admin review/inbox; BE-30 085 conflicts with Admin audit. BE-21/22/23/24/30 candidate prefixes mutually distinct. Reserve a coordinated replacement sequence only after checking all other candidates and applied history; never rename main/applied migrations. Combined integration blocked pending synchronization, migration coordination, exact regenerated API and fresh acceptance. No financial policy changes, deployments, live migrations or activation. Canonical tracker checkpoint on this candidate, not yet main.

## Backend Batch 1 iteration 12 — 2026-12-12
Main inspected 0b9548c2 (PR #70 merged). Read-only staging migration inventory through 039, and absent settlement diagnostic, outbox claim, treasury export jobs and reconciliation history objects. Reserve 110–131 for Batch 1 by shifting provisional 074–095 by 36, preserving dependency ordering, Admin reserved 074–086, other backend candidates 096–102, and existing main identities. All changed migration SQL is intended to remain identical. Other operator-managed applied histories still require verification before deployment. BE-21 new 114/119/125/128; BE-23 new 110/112/115/117/120/123/129; BE-24 new 111/113/116/118/122/124/126/127/131; BE-30 new 121/130. BE-22 has no migrations. Previous BE-21 and BE-24 exact API/Admin/PG18 passed; BE-22 eight non-browser jobs passed; browser jobs failed readiness exit 7, consolidated browser acceptance still required. BE-23/30 fresh SQL exposed malformed dollar delimiters in newly authored tests; repair without removing assertions. Actual positive tests and final combined acceptance pending. No new policy or financial execution, deployment or live migration.

## Backend Batch 1 iteration 13 — 2026-12-12
Integrated candidate based on main bf692100951a647015996fc94d6045f711918004 preserving existing route registrations and exact earlier generated contract blocks. Workstreams BE-21 793b9594cbabc6feb0cf54a2315d0af9c4fed2ac, BE-22 2d45cfa2246958f8f0a0d8e6bfdb47ab784b3adc, BE-23 a9eed8fae78fbc60e36d3472a4828b1ffd05b694, BE-24 b8d823f0bd51c604d636d1240234bd9fb9c1b00a, BE-30 3144ed45bfd1a052649a66dd4076c7408ba586d8. All 22 coordinated migration files retained, no changes to historical main migrations. Source-level combination adds 20 previously generated API paths (144 to 164); exact generator repeatability and mandatory diff must pass on the combined candidate. BE-21 PG18 job 150514052370 passed 68/68; BE-23 PG18 job 150513963638 passed withdrawal lifecycle and backend workflow 48937404591 passed; BE-30 SQL lifecycle job 150514440767 passed, backend job 150514441259 passed 79/79 zero skipped. BE-22 prior PG18 passed and BE-24 fresh database passed. Individual browser readiness failures retained, consolidated browser acceptance and staging UAT mandatory. Combined acceptance not yet proven. Financial policies and all gates remain unchanged; no live migrations/deployments.

## Backend Batch 1 iteration 14 — 2026-12-12
At 93725193d8754729e7990ae5c7b06d548f41d1de, all 9 PR workflows and isolated demo push passed. Investor job 150517901931: 172 tests passed, analyze clean. Demo job 150517648669: 9 tests and 28 isolated requests passed. PG17/18 138/138 each, 116/116 API operations and mandatory drift, 19/19 contracts, existing 070/072/073 upgrade tests passed. Main bf692100951a647015996fc94d6045f711918004, zero behind. Browser jobs deferred (not passed). Existing upgrade tests did not establish a full 110–131 upgrade from the exact already-applied main inventory. Add dedicated disposable PG17/18 test of historical SQL identity, 22 additive migrations, exact existing row/ledger preservation, closed gates and scoped regressions. Fresh acceptance required for this change. Proposed scope separation: accept nonposting diagnostic/preview foundations BE-21/22, scoped in-app worker engineering BE-23, bounded reporting/export API BE-24 and noncertifying reconciliation foundation BE-30 only. Keep actual settlement persistence/approval/posting, participant projection, compliance hold, zero escrow, source attestation, remaining domain event acceptance/provider consent, restricted worker/report processor real-login lifecycle, amendment-aware reporting and performance/retention, full financial reconciliation and staging UAT open. Business requirements 6.3/11 and draft financial specification conflict on proposed shareholder odd cent (buyer vs UUID); no policy choice made. No merge without owner scope approval; no deployment, live migration or financial activation.

## Backend Batch 1 — owner-approved scope separation (2026-12-12, PR #86)
Owner explicitly approved these ten outstanding requirements as separate deliverables in iteration 15. This is approval to integrate gated engineering only, subject to applicable exact-head acceptance; it is NOT approval of any unresolved financial rule or production activation. All parent business tasks remain partial. Existing BE-20-R1–R5 remain open and unchanged.

- [ ] BE-21-R1 — Trusted settlement proposal, immutable inputs and independent financial approval.
- [ ] BE-21-R2 — Amendment-aware settlement preparation and anonymized participant breakdown.
- [ ] BE-22-R1 — Atomic distribution posting, listing completion, stage 6, audit and outbox; exact replay and rollback.
- [ ] BE-22-R2 — Compliance hold accounting, zero-escrow completion and correction handling.
- [ ] BE-23-R1 — Remaining domain notification integration, rollback and concurrency acceptance.
- [ ] BE-23-R2 — External providers, consent, restricted worker lifecycle and supervision.
- [ ] BE-24-R1 — Amendment-aware reporting and restricted export processor acceptance (including real restricted login/HTTP lifecycle).
- [ ] BE-24-R2 — Reporting retention, scheduling and performance acceptance.
- [ ] BE-30-R1 — Comprehensive source, settlement and journal reconciliation.
- [ ] BE-30-R2 — External payment reconciliation and financial release validation.

Engineering evidence: 93725193 all nine PR workflows plus isolated demo passed. At 8da69f05, dedicated exact-current-main PG17 job 150521932899 and PG18 job 150521932891 passed: 80 unchanged historical migrations, all 22 candidate migrations 110–131, existing row and ledger preservation, exact cents, closed gates and seven scoped regression fixtures. Database workflow 48939866366 also passed all existing upgrade jobs; API 48939866239 passed; backend 48939866203 and PG18 integration 48939866212 passed. Latest-head checks required after this tracker reconciliation. Preserve all original source branches and migration identities, BE-20-R1–R5, draft-only settlement guard, unresolved fee/rounding/exceptional loss/shareholder/compliance/zero-escrow/correction/provider policies, full consolidated and exact-release browser acceptance, operator inventory verification, staging UAT and financial release gates. No live migration, deployment or financial activation.

## Backend Batch-2 implementation checkpoint (12 December 2026)
Source-only candidate status; five original branches retained. This records cross-branch work, not merged main or engineering acceptance. No test execution, pipeline invocation, deployment, live migration or financial activation.
| Workstream | Verified candidate head | Authored scope | Remaining |
|---|---|---|---|
| BE-22 | bc6b26f899a85840affa49a522734f29a8f1d28d | Exact posting preview, draft revalidation, BE-21 examined aggregate evidence binding | Durable freeze, full journal/amendment source, approved policy and posting command |
| BE-25 | 5c799bd5008abde72840ce67dfb30f2a2d7d9630 | Immutable diagnostics, verified-envelope composition, read-only payment lifecycle reconciliation | Real provider and webhook attestation, exact journal reconciliation, approved state transitions |
| BE-28 | 028e089d64410aa8dc9b1ed2a09791f58e705299 | HTTP/readiness, pool/transaction counters and worker telemetry adapter | Wire BE-23, backlog/age/dead-letter metrics, exporter and alerts |
| Common services | 6fd56637f43e6576a8bd381066e8fd569c49031d | Legal consent and receipt validation, operator publication candidate, idempotent wrappers and customer-scoped participant comment POST | Staff and read comment APIs, legal administration HTTP and policy, audit/notification integration |
| BE-27 | 15b125941fcb6ea67a22915ce2a9b0453667acb4 | Strict dependency inventory and CycloneDX 1.5 lockfile projection | Schema validation, actual installed/OS inventory, verified pins, audit and provenance |
- [ ] P0 Reconcile BE-21 078/083/092 and BE-23 worker contracts; preserve migration history, transaction and runtime privilege safeguards.
- [ ] P0 Coordinate 096–101 and all other provisional migrations with actual applied inventory; 100 and 101 have no collision in inspected active backend/Admin/Broker branches, not a formal reservation or live verification.
- [ ] P0 Confirm financial and legal policies, provider, required consent and publication authority. Keep all financial gates closed; legal administration operator-only.
- [ ] P0 Consolidated candidate source reconciliation, compilation, tests, PostgreSQL 17/18 fresh/upgrade, restricted-role acceptance and generated API contracts; testing separate.
- [ ] P0 Reconcile branch checkpoints into canonical main tracker only during approved integration; no merge performed.

## Backend Batch 2 synchronized remediation (12 December 2026)
Base main bf692100. Preserve main's investor, admin, withdrawal and browser policy changes. BE-25 corrected receipt type narrowing; BE-26 corrected restricted restore probe syntax; BE-27 adds actual lockfile graph regression; BE-28 adds per-family worker telemetry. Common services retains exact pre-sync generated declarations bf77444 and reconciles new legal/comment paths with main; fresh exact generation required. Candidate-only status; no production policy or gate change. Migration reservations 096, 097, 098–102 distinct from inspected Batch 1 110–131. Combined upgrade, provider finality, legal publication policy and consolidated browser/staging UAT remain outstanding.

## Backend Batch 2 — integrated candidate after PR #86
Base fda26c2b1eafcd13b22e168b5642a9df522dc7db (identical tree to all-nine-green ed9a1c4f). Preserve every original branch and merged SQL identity. Integrate e240fa90, b8d84315, f343c77e, e88b4035, 42a71a27. Provisional Batch 2 096–102 replaced only on the unapplied combined candidate by 132–138, exact SQL blob preservation recorded in BE-BATCH2-MIGRATION-RESERVATIONS.md; actual operator history remains unverified. Combined 168 API paths, comment limit now string-bound for strict HTTP validation, exact generation mandatory. Worker permission check and dispatch share each leased session, discard on error, retain retry; process-local family metrics wired to disposable entry. Added restricted consent/comment HTTP replay, isolation, pagination and denial coverage; real PG17/18 historical upgrade and backup/restore jobs and mandatory advisory/pin evidence workflow. All new CI pending; isolated demos are not backend acceptance. No provider, settlement or legal policy approval inferred. BE-20-R1–R5 and all ten BE Batch 1 residual requirements remain open. No live migration, deployment or financial activation.


### Batch 2 dependency evidence follow-up (PR #88)
- At 5fb5f831941ae5ab27020513e8f9c4893f02fda0, 9/10 PR workflows passed, with only dependency evidence run 48941980203 (job 150528873124) failing. SBOM and lockfile graph passed; live audit reports 3 moderate and 1 high finding; mutable action/container references failed the pin check.
- Authored exact upstream verified action commit pins for 60 references, sanitized per-package advisory/fix evidence and read-only official image manifest inspection. See docs/production/BE-27-DEPENDENCY-ACCEPTANCE-FINDINGS.md. Container digest selection and package remediation remain open pending authoritative evidence. Fresh CI required; no gate weakened or activation.

### Confirmed dependency evidence at fe2efd15
Job 150531026092 reports @fastify/static high (GHSA-8pvw-jcv7-9cmj, GHSA-83w8-p2f5-377r), @fastify/swagger-ui moderate (transitive), glob moderate (GHSA-qxr8-q827-836c, GHSA-c6wh-w8c3-cv3g), minimatch moderate (GHSA-g3hv-75wg-m249, GHSA-c859-jr93-m5j4). Registry recommends swagger-ui 6.1.5 (major upgrade); upstream release package confirms Fastify 5 development compatibility and static ^10.1.0. Generate exact targeted package/lock proposal in hosted isolated workspace, no force or scripts; verify final audit and exact generated hashes before committing dependencies. Official registry OCI index digests from same job: node node:24-bookworm-slim@sha256:115c0283a4266dd3efe6c0cd3841738842d8fd66fb8b4fd2eebbaee2ff7d27b8, nginx nginx:stable-alpine@sha256:f0727776f9401cbf050049551a438f4a5343b007220b14c9432af54a0bb9a849. Pin all three Dockerfiles and extend preflight to cover Admin Dockerfile. Zero unpinned action references verified. Backend job 150531026034 failed before tests (Microsoft apt source 403); do not classify as code failure or weaken tests. Production dependency reproducibility 48942643709 passed all three jobs before new image pins. No deployment or live migration. Fresh acceptance remains required.

### Exact generated dependency remediation
Hosted job 150532144624 generated package.json blob a0f4955314ae88da08d459565d93e61cd0bd9ec9 and package-lock.json blob 0dccfad9fb0257ffa42b0ba2923e9e7a588e08d5; isolated audit found zero vulnerabilities, strict immutable reference step passed. Applied exact generated diffs after full Git blob identity verification: swagger-ui 6.1.5, static 10.1.12, glob 14.0.9, minimatch 11.0.12. Remove one-off generation step, retain mandatory real registry audit, immutable reference gate and SBOM tests. Add Swagger UI enabled/disabled route regression for major upgrade. Fresh exact-head acceptance required. No deployment, financial activation, migrations or original branch modifications.

## Backend Batch 2 — owner-approved engineering scope and residual deliverables (12 December 2026)
Owner explicitly approves integration of gated engineering foundations in PR #88 and the following ten residual requirements as separate outstanding deliverables. This is not approval of financial or legal policy or production activation. At exact head eb0e6280be578ca363124d39a1395ec46247ab09 all 14 applicable PR workflows passed, including backend 187/187 (48943180722), PG18 187/187 (48943180749), Investor 172/172 (48943180756), API 19/19 and exact drift (48943180721), database 10/10 jobs (48943180736), dependency audit zero findings and all immutable references (48943180723), reproducibility 3/3 (48943180727), Android 150532856450 and iOS 150532856799 (48943180744). Both PG17/18 restore jobs verified 102 historical migrations to 109, security metadata and restricted probes. Browser jobs were deferred, not passed. This checkpoint supersedes older source-only and pending-CI statements; it does not close the parent business tasks. Final tracker-only revision requires applicable exact-head checks before merge.

- [ ] BE-25-R1 — Real payment provider selection/configuration, provider-bound signed webhook attestation, durable event ingestion and replay/recovery acceptance.
- [ ] BE-25-R2 — Approved wallet credit, external payout, fees, reversals/chargebacks, recovery and exact journal reconciliation; no invented policy or activation.
- [ ] BE-26-R1 — Cross-cluster backup/restore, role recovery and approved operator procedures with domain/security acceptance.
- [ ] BE-26-R2 — Operator-verified deployed migration history/inventory before any separately authorized live migration.
- [ ] BE-27-R1 — Installed artifact/OS package security inventory, reproducibility and provenance; action modernization and supply-chain certification remain separate.
- [ ] BE-28-R1 — Queue backlog, age and dead-letter metrics and acceptance.
- [ ] BE-28-R2 — Production exporter, alert delivery, restricted worker supervision and operational acceptance; no launch authorization.
- [ ] BE-CS-R1 — Legal administration HTTP endpoints and lifecycle acceptance under approved publication authority and content policy.
- [ ] BE-CS-R2 — Staff comments, audit and notification integration with scoped authorization and concurrency acceptance.
- [ ] BE-CS-R3 — Approved mandatory consent enforcement, revocation and applicable financial consent rules.

Preserve all ten existing BE-21/22/23/24/30 R1/R2 residuals, BE-20-R1–R5, all 102 historical migration identities and exact candidate 132–138, original branches, closed financial gates, provider/legal policy blockers, consolidated and exact-release browser acceptance and staging UAT. No live migration, deployment or financial activation approved. Scoped checkpoints: BE-25-PROVIDER-DEADLINE.md, BE-26-RESTORE-ACCEPTANCE.md, BE-27-DEPENDENCY-ACCEPTANCE-FINDINGS.md, BE-28-WORKER-HEALTH.md, BATCH-2-LEGAL-LIFECYCLE.md and BATCH-2-COMMENT-PROJECTION.md.


## Backend Batch 3 candidate checkpoint (2026-12-12)

- [ ] Continue all seven BE-23-R1, BE-24-R1/R2, BE-27-R1, BE-28-R1/R2 and BE-CS-R2 residuals. Initial functional slices authored and consolidated; exact generation and fresh acceptance pending. No residual closed. See [source reconciliation and workstream evidence](docs/production/BACKEND-BATCH3-RECONCILIATION-20261212.md).
- Preserve 25 residual requirements, candidate migrations 139–142 and all historical identities. No financial or legal policy approval inferred. No live migration, deployment, provider or worker activation. Staging UAT and consolidated/exact-release browser acceptance remain mandatory.


### Backend Batch 3 iteration 2 candidate (2026-12-12)

- All five workstreams advanced: amendment notice rollback, exact restricted worker capabilities and fixed-label queue metrics, real restricted export HTTP/processor regression, reproducible extracted npm artifact evidence, staff comment reassignment race and pagination. Fresh CI pending. No residual closed.
- Preserve accepted historical Batch 2 delta against main 17871646 instead of moving HEAD; independent Batch 3 PG17/18 upgrade fixture checks all 109 historical migrations and four candidate migrations.
- Migration reservation conflict: Investor PR #89 head ff21f5792e9f76b4f8d41bc8093e5af160a7386b adds 139_investor_core_read_models.sql, while backend candidate has 139_outbox_queue_health.sql. No renumbering or merge until candidate reservation and operator-verified applied histories are coordinated. Neither PR is evidence of applied history.
- Exact generated declaration output not yet obtained; preserve drift gate. No live operations or financial policy changes. See [iteration 2 evidence](docs/production/BACKEND-BATCH3-ITERATION2-20261212.md).

### Backend Batch 3 iteration 3 first CI remediation (2026-12-12)

- PR #90 initial head 17f1d86379f6b711473445697ef7aef7c48a8acb: six of ten workflows passed. Database validation, PG18 integration and PG17 backend integration fail on the same fixture terminator at tests/065_shipment_amendments_smoke.sql:524 (END $; rather than END $$;). Restore delimiter without removing assertions. Batch 3 PG17/18 upgrade jobs 150556229912 and 150556230136 passed; historical upgrade/restore jobs passed. Browser policy passed and three browser jobs deferred.
- Admin contract job 150556229520 generated declarations successfully but mandatory drift failed. Recovered artifact 16606129103 from run 48950481826, archive SHA-256 0d5a737bb2c173e5eceefe701daf942c157f64f048b4c47ecbdd4f7aefd633b6; exact schema blob 6a106abb186c3e58fef69b947ed1b3ca1f289c01 (657834 bytes). Applied actual generator diff and verified exact artifact blob, no manually authored schema. Fresh CI required.
- Dependency evidence and reproducibility workflows passed (48950481832, 48950481778). OS vulnerability assessment, provenance, broader notifications, performance, production observability and staff comment restricted runtime acceptance remain open. All 25 residuals retained. Migration 139 collision remains unresolved; no deployed applied-history evidence available, no renumbering or changes to PR #89. No live operations or activation.

- Follow-up CI at 8baeb2f24045276e420cb8d3cbe4f3b5f9432705: mandatory API drift and Admin build passed; database validation passed. Both PG17 job 150557802191 and PG18 job 150557802495 completed 200/201 tests, zero skips, with the same staff comment fixture error `invalid initial request` in `common_guard_request_insert`. Correct fixture to create an unassigned initial request and use the existing authorized assignment command and actual version, including held-transaction reassignment. No production authorization change. Fresh CI required. Installed artifact 16606253705 verified: production/staging each 96 npm packages, five executable links, 88/122 OS packages respectively. OS vulnerability scan/provenance still outstanding.

### Backend Batch 3 iteration 4 (2026-12-12)

- PR #90 head fb1774ced8e16e631b1765c4a017a8836143db33: 10/11 workflows passed. PG17 job 150558644217 and PG18 job 150558643902 each passed 201/201 with zero skips, including assigned staff comments, real restricted report processor HTTP and worker capability isolation. API drift, Admin/Investor, dependency evidence/reproducibility, financial reference, staging security and adapters passed. Database 48951212383 passed 11/12 jobs: fresh PostgreSQL 17 and both exact Batch 3 upgrade jobs passed. Sole failed job 150558645137 stopped during local PostgreSQL provisioning because packages.microsoft.com returned HTTP 403; no database assertion failed in that job. Previous head 8baeb2f2 passed all twelve database jobs.
- Targeted hosted-runner PostgreSQL provisioning correction temporarily isolates only the dedicated unrelated Microsoft prod source on GitHub-hosted Ubuntu, then restores it. Keep signed Ubuntu/PGDG sources, fail-closed provisioning, disposable cluster checks and all assertions. No manual reruns.
- Add fixed-copy in-app-only templates for applied amendment, delay report/resolve and application comment; retain unchanged external provider allowlist. Extend real shipment notice fixture with owned inbox projection, foreign-read denial and own read marker. Remaining domain producer coverage and release acceptance open.
- Add explicit-policy queue alert evaluation (exact decimal thresholds, stale/future sample rejection, bounded labels), no production transport or thresholds. Extend operations report fixture for maximum permitted 366-day window timing and oversized-window denial; this is synthetic timing only, not workload/SLO certification. BE-24 retention remains policy-dependent.
- Add Debian Security Tracker evidence collection for actual production/staging runtime images: source package versions cross-checked against binary inventory, verified Debian bookworm release and image identity, exact snapshot hash and dpkg version ordering, open/undetermined/older-than-fix/unknown coverage retained. No assumption of zero vulnerabilities or signed provenance; collect actual evidence and review findings before release. Current iteration does not activate any scanner service.
- Migration 139 collision remains with Investor PR #89 head ff21f5792e9f76b4f8d41bc8093e5af160a7386b; no operator-verified deployed applied history obtained. Preserve both candidate files and all original branches. All 25 residual requirements remain open until authorized scope and complete acceptance; no release, provider, production worker, financial activation or live database operations.


### Backend Batch 3 iteration 5 checkpoint (2026-12-12)

- Prior candidate 6fb1c5e6e4e42654040135dba0aea56a21f6eb2f passed all 11 workflows; PG17/18 each 203/203, DB 12/12 jobs. Actual Debian assessment identifies 13 fixed-version gaps across five source packages in each image. Targeted upgrades with fail-closed installed-version floors authored; fresh image build and assessment required. Add wrong-lease notice isolation, repeated populated report timing and bounded disposable worker supervision. See [iteration 5 evidence](docs/production/BACKEND-BATCH3-ITERATION5-20261212.md). All 25 residuals, all 113 migration files, browser/staging/financial gates and 139 collision blocker preserved.


### Backend Batch 3 iteration 6 checkpoint (2026-12-12)

- Previous head 96a2b02910633395f2e1b89a411694e3ae680b88 all 11 workflows passed, DB 12/12, PG17/18 each 204/204. Rebuilt artifact 16607746362 verifies all thirteen prior fixable advisory records eliminated from both images, no new findings, no remaining known fixed-version gaps in same snapshot. Remaining open/undetermined and missing coverage retained; no release certification. Extend urgency evidence, notification retry/lease recovery, real worker shutdown and service health, concurrent restricted reporting and staff foreign/revoked access regressions. Fresh CI required. All 113 migration files and 25 residual requirements preserved; 139 collision still blocked. See [iteration 6 evidence](docs/production/BACKEND-BATCH3-ITERATION6-20261212.md).


### Backend Batch 3 iteration 7 checkpoint (2026-12-12)

- Prior head 651c84775c60b49cecf571a15efeaec05bf2df94 passed all 11 workflows, database 12/12, PG17/18 each 205/205. Fresh artifact 16607778541 verifies zero remaining fixed-version gaps and no new source/advisory findings versus iteration 5. Audit all seven residuals against CS-04/10/11/13, onboarding, trade and reporting specs; distinguish verified engineering from remaining domain catalogue, retention/workload, provenance and production supervision dependencies. Implement customer inbox projection and explicit opt-in disposable queue alert transitions with focused tests. Fresh CI pending. All 113 migration files and 25 residual IDs preserved; migration 139 collision still blocked. See [iteration 7 scope evidence](docs/production/BACKEND-BATCH3-ITERATION7-20261212.md).


### Backend Batch 3 iteration 8 — engineering acceptance checkpoint (2026-12-12)

- Exact engineering revision b34c8bfde6a82e709ae6a2a3c72160fdfc31a189 passed 11/11 workflows, DB 12/12, PG17/18 each 209/209, API contracts 19/19 with drift, dependency evidence 20/20 and reproducibility 3/3. Fresh verified artifact 16608870349 confirms all 13 known fixed-version gaps resolved in both images; remaining open/undetermined/unknown-coverage security records retained. No code failures or additional approved functionality gap identified. See [engineering acceptance and owner-decision manifest](docs/production/BACKEND-BATCH3-ENGINEERING-ACCEPTANCE-20261212.md). All seven Batch 3 residuals and all 25 backend residual IDs remain open; owner scope approval and migration 139 coordination remain merge blockers. Preserve 113 migration files, exact API, original branches, consolidated browser acceptance, staging UAT and financial gates. Documentation-only reconciliation; no launch, policy assumption or additional manual runs.

## Investor Batch 1 — core foundation (iteration 1, 12 December 2026)
Base `17871646beae8041da10d0013600eb769c9e4dbb` includes Backend Batch 2 #88. Reuse A-01–A-11 selectively; no old branch wholesale merge. Candidate implements INV-P10 (preserve paged inbox after read receipt, authoritative unread count), INV-P13 (withdrawal read-generation fencing, public refresh/paging exclusion during command; existing durable replay and independent gate unchanged), partial INV-P08 (shared instantiated wallet and participation refresh), partial INV-P11 (bounded correlation reference in financial and inbox errors). Regressions authored; not accepted until fresh CI passes. Outstanding INV-P01–P07, P09, P12, remaining P08/P11 integrated journeys and design consistency; no claim of batch completion. Preserve prior financial policy dependencies, mandatory consolidated/exact-release browser acceptance, staging UAT, migration identities and original branches. No live migration, deployment or financial activation.


### Batch 1 iteration 2 — backend read contracts
Candidate forward migration 143 coordinated after Backend #90 reservations 139–142; original unapplied Investor migration 139 renamed with unchanged SQL blob after owner authorization and verified staging history. Fresh migration acceptance remains required. New scoped version-aware progress and posted-return functions and owned keyset top-up history, no provider or posting. Portfolio summary and per-view deterministic content fingerprints; old offset requests remain compatible but only clients sending the fingerprint have cross-page change detection. Detail aggregate and references are read under one read-only repeatable snapshot. Wallet history projects exact net signed amount per own journal transaction before direction filtering/pagination (same transaction ID contract; not an entry-by-entry audit). Existing ledger canonicalizes same-account lines; true future multiple wallet-entry shape needs additional acceptance. Restricted HTTP/PG regressions authored; generated API declaration and client adoption remain required. No engineering completion claimed without CI. Prior migrations and gates unchanged.



## PR #87 engineering checkpoint — 2026-12-12
At synchronized head `158801e80461a0410c89853291b4952d7f139433`, API workflow 48946245849 (job 150542643893) passed generator repeatability, mandatory checked-in drift, contract tests and typecheck. Database 48946245791, backend 48946245832, PG18 48946245798, Admin build 48946245806, dependency evidence 48946245995, security 48946245866, adapters 48946245796 and calculator 48946245795 passed. Investor 48946245813 was still running at this checkpoint. New code requires fresh acceptance. No browser or UAT pass claimed.
- ADM-082/083/085/086: read-only effective plan, assignment presence, authoritative server Step/listing lateness, revised schedule, paginated amendment and incident history via merged migration 065 and existing GET /api/v1/shipments/:id/amendments. Exact cents and shipment identity validation; no amendment, incident, resale, write-off or settlement mutation added. Unit regressions authored. Assignment/skip/plan-change commands, unplanned expense workflows, independent decisions and global overdue dashboard remain open. Existing BE-20-R1–R5 and all financial gates remain intact.
- ADM-058/059: revised terms and counterparty projection present; Broker acceptance/decline and verified counterparty evidence remain open. ADM-066: owner/market-price/identity/resale policy and approval journey remain open.
- ADM-072/073: read-only configuration catalogue and expense category editor present; version proposal/independent approval and workflow/Step publication remain open. Migration 080 exact identity retained; deployed operator receipts unavailable, no rename authorized.
- ADM-076/077/079/080: overdue queue, funding proposal, maker-checker action controls, per-request ledger detail and withdrawal decisions present; full role/replay journey acceptance, aggregate Treasury/Reserve reconciliation, cancellation/refund workflow remain open. ADM-081: actual independent settlement review remains policy-dependent; diagnostic evidence is not approval.
PR #87 remains draft; no owner approval of reduced scope inferred. All 25 existing Backend residual requirements and release gates retained. No deployment, live migration, financial activation or browser waiver.


## Admin Batch 2 command increment — 2026-12-12
At exact head `e2df52bdca8500f57160e5e2a3f2e28012b8f49e` nine completed workflows succeeded (Admin 48946597541, API 48946597529, database 48946597559, backend 48946597575, PG18 48946597509, dependency 48946597510, security 48946597537, adapters 48946597502, calculator 48946597514); Investor 48946597584 was running at verification. ADM-082/083: existing BE-20 duration, assignment and skip proposals exposed for pending Steps, exact plan/execution revisions, mandatory existing clean evidence reference, bounded reason, explicit confirmation and owner-scoped immutable session recovery with same idempotency key. ADM-085: existing versioned independent incident review/reject and delay-only resolution UI; server remains authoritative and financial resolution is unavailable. No new routes, migrations, execution gates or financial policy. Unit regressions authored; fresh acceptance required. Independent amendment approval (before/after review and finance), unplanned expenses, verified evidence workflow, financial incident resolution and global dashboard remain open. All 14 Admin Batch 2 parent tasks remain open; previous count of 13 was erroneous. Preserve all 25 Backend residual requirements, migration 080 identity pending deployed receipts, consolidated browser acceptance and staging UAT.


## Independent amendment review increment — 2026-12-12
PR #87 at f76e3614ca067a375e7a414fac636fe2762618d8 passed seven completed workflows including Admin build 48947005018, API 48947005075 and database 48947005028; backend 48947005030, PG18 48947005067 and Investor 48947005053 were still running at the checkpoint. ADM-082/083 now exposes immutable before/after Step snapshots including stages, evidence, assignments, verification and exact cost differences; versioned review/reject/cancel and distinct finance review via existing BE-20 commands. Approvals require server-reported open amendment gate and current base revision; finance cannot be the recorded reviewer. Requester identity is not projected by existing read endpoint; server enforces requester separation and reviewer assignment. Confirmation bound to snapshot, version, action, reason and session; receipt checked. No financial execution gate changes, new API declarations, migrations or policy. New tests require fresh CI. Remaining: full independent reviewer journey and browser acceptance, evidence selection, unplanned expense proposal/review, aggregate Treasury/Reserve reconciliation, cancellation/refunds, other outstanding tasks and policy decisions. All 14 Admin parent tasks and 25 Backend residuals remain open/preserved as applicable. Migration 080 applied-history evidence still unavailable; no rename. No deployment or live actions.


## Admin Batch 2 expense and Treasury reporting increment — 2026-12-12
All ten workflows at f26040ee4032e7a9570599cedc787a17a442f040 passed (Admin 48947270071, API 48947270119, database 48947270136, backend 48947270120, PG18 48947270067, Investor 48947270078, dependency 48947270064, security 48947270117, adapters 48947270093, calculator 48947270076). ADM-083: operations-authorized unplanned expense proposal using the existing shipment endpoint; exact cents, mandatory active category and clean evidence reference, explicit confirmation, owner-scoped immutable recovery and same idempotency key. Existing overrun workflow linked; no expense payment or premature approval control. ADM-079: actual Treasury/financial overview and paginated date-bounded funding history using merged report APIs, independently timestamped balances and gross funding flows, no certification or invented net exposure. Missing account kinds not treated as zero. Expense approval/evidence selection, certified reconciliation, net exposure and ADM-080 cancellation/refund journey remain outstanding. Fresh CI required for this increment. Migration 080 unchanged pending independently verified applied-history receipts; preserve all 14 Admin task IDs, 25 Backend residuals, original branches, consolidated browser and staging UAT, closed gates. No deployment, live migration, financial activation or approval of reduced scope.


## Admin Batch 2 cancellation diagnostics and operations overview — 2026-12-12
All ten applicable workflows passed at 45c111c8a7d42cb52f2447722d3563b009100180 (Admin 48947686051, API 48947685771, database 48947685783, backend 48947685781, PG18 48947685829, Investor 48947685795, dependency 48947685858, security 48947685762, adapters 48947685822, calculator 48947685805). Main advanced to b8f22a3876824b685361b5674544a25182fb9d79 with only Deal Broker Mac mini CI and its documentation; synchronized without overlap or API changes. ADM-080: Treasury-authorized listing funding reconciliation view with exact cents, unmatched contribution counts, nullable escrow and funding-only match. Existing migration 054 cancellation command checks independent owner, original source, restrictions and gates; current API has no cancellation request discovery/read, requester projection, or per-contribution refund receipt projection. No cancellation mutation offered until safe review/recovery evidence exists; no manual IDs or guessed versions. ADM-086: operations-authorized global live listing/stage/expense overview and bounded UTC activity report, explicit non-amendment-aware coverage and no invented overdue rules. Regression tests authored; fresh acceptance required. ADM-083 expense decision following executed overrun, certified/net Treasury reconciliation, cancellation commands and refund receipts, global overdue queue and other outstanding functional/policy gaps remain open. Preserve all 14 Admin tasks, 25 Backend residuals, migration 080 unchanged pending verified deployed inventory, original branches, exact generated API, consolidated browser acceptance, staging UAT, closed financial gates. No deployment, live migration, or financial activation.


## PR #87 independent expense approval checkpoint — 2026-12-12
At 32a8fff9a2a1dcccefffc16624d3917d13a83497 eight completed workflows passed; backend 48984556644 and Investor 48984556574 still running at first verification. ADM-083: existing versioned expense approve endpoint wired in overrun workspace only for finance, selected proposed unplanned expense, matching executed overrun with exact amount/budget excess, matched reconciliation and open overrun gate; positive Treasury shortfall requires contribution and journal IDs. Fresh capability, expense and overrun reads before command, immutable confirmation fingerprint, session epoch checks and owner-scoped unresolved attempt record; no automatic replay or replacement on ambiguous receipt. Backend remains authoritative for requester separation, evidence and capital/budget checks. No pay/reject control added; expense creator not projected. Fresh unit and integration acceptance required. ADM-080 cancellation request/read/refund receipt contract still missing; new migration identity coordination blocked by open PR #89 reservation 139_investor_core_read_models and PR #90 reservation 139_outbox_queue_health plus 140–142; no change to either PR, no new migration or 080 renumber. BE-26-R2 deployed inventory evidence still open. ADM-079 certified/net exposure and ADM-086 amendment-aware overdue report remain open; do not preempt PR #90's 141 reporting candidate. Preserve all 14 Admin task identities and 25 Backend residuals, exact declarations, browser acceptance, staging UAT and all financial gates. No deployment, live migration or financial activation.


## Admin Batch 2 synchronized completion checkpoint — 2026-12-12
Previous head cdb4cd20389be90ebfc223c144ba98d6a2e7efcd all 10 workflows passed (48984908521, 48984908562, 48984908548, 48984908563, 48984908512, 48984908515, 48984908669, 48984909158, 48984908603, 48984908576). Main 11e23f1381c54a9a546da53b1e151a7e6818548f includes accepted Backend Batch 3 migrations 139–142; Investor #89 reserves 143. Synchronized exact main blobs, preserving all backend residuals and canonical tracker histories. Batch 3 upgrade anchored to accepted main four-migration delta, with checksum and row assertions preserved; Batch 2 uses merged anchor. Main-generated schema is provisional pending actual combined API regeneration; no manual union. ADM-086 now consumes merged amendment-aware operations activity, including incident/amendment actions and current effective Step status basis; global overdue queue remains open. ADM-085 operations incident and write-off/resale proposals via existing idempotent endpoint with clean evidence reference, explicit confirmation and owner-scoped immutable recovery; no financial resolution added. Remaining safe functionality: cancellation discovery/refund receipts, exact net Treasury exposure, evidence selection, full amendment kinds, Broker decision, counterparty verification, template publication; policy-bound settlement/financial rule/resale/write-off execution and mandatory browser/staging UAT remain. No migration renumber or new migration; 080 deployed history unverified. All 14 Admin tasks remain tracked, all 25 Backend residuals preserved. No deployment, live migration, financial activation or merge.


## Admin Batch 2 cancellation, exposure and overdue completion checkpoint — 2026-12-12
Head 1ab7bee813b2fad6013d573aaf02d2a8895b5d43 passed all ten workflows (48988235128, 48988235086, 48988235091, 48988235116, 48988235110, 48988235071, 48988235212, 48988235087, 48988235075, 48988235914). Full retained branch audit: 139/139 complete non-truncated trees; Investor #89 143_investor_core_read_models.sql at e60ade6dee1f21947652a942f2cbde14b0352764 sole 143+ reservation. Staging read-only evidence 2026-12-12 14:56:02.563681 UTC, PG17.12, 51 receipts latest 20261210053245, no 080/144/145 or catalogue receipt, catalogue function absent; only managed SHEHNAT staging DB previously owner-confirmed. Candidate-only 080 -> 144 preserves exact blob beeba82e20e2481d201c99f414be055389270ef1, original branches untouched. Reserve 145 for new read models; Investor 143 must integrate before Admin 144–145; no live migration authorized. ADM-080: treasury-restricted cancellation discovery/read, maker-checker actions from server, source account and posted exact reversal evidence, current request version, immutable unresolved command protection; added new-contribution freeze during active cancellation, preserving existing preflight and gates. ADM-079: recorded Treasury outstanding principal net of refunds and validated posted settlement principal, exact signed Treasury/Reserve balances and unmatched count, not certified reconciliation. ADM-086: bounded global overdue queue from existing effective schedule/Step lateness. ADM-083 correction: migration 064 overrun_decide execute already atomically approves expense, as existing 064 test proves; redundant second approval command removed, actual immutable overrun evidence displayed. New SQL/API/UI tests authored; actual generated declaration must be recovered from hosted generator and fresh acceptance required. Remaining: actual buyer/supplier verification, Broker acceptance/decline and template publication, full amendment types/evidence selection, policy-dependent financial rule/settlement/resale/write-off decisions, task-level browser/staging acceptance. All 14 tasks and 25 Backend residuals retained. No deployment, live migration, financial activation, merge or other PR modification.


### Admin Batch 2 full amendment and resale-preflight checkpoint — 2026-12-12
Prior head 0cd786076291707682e24236186c33ebe4febfe2: fresh Admin, API, Backend, PG18, security, calculator, adapters, dependency and all 12 database jobs passed; Investor release workflow 48989723345 still running at first observation, analysis and tests passed. Exact generated API blob 4a39579265167f29ae598add9b9ebcaa740f0077; escrow lookup corrected through ledger accounts. ADM-082/085: all nine existing amendment proposal kinds exposed with typed bounded values, structured new-Step data, immutable recovery and confirmation fingerprint, existing independent approvals and gates. ADM-066: existing nonposting resale preflight exposed with replacement buyer, country, exact cents and clean invoice reference, strict receipt validation, identity/owner/market review requirements retained. No resale execution or unsupported financial decisions. Remaining: evidence upload/selection, actual counterparty verification, Broker-side terms acceptance/decline, template publication and policy decisions; browser acceptance/staging UAT. Investor 143 must merge before Admin 144–145. No deployment, live migration, financial activation or other PR modification. Fresh CI required.

## PR #87 synchronization after Investor #89
Investor #89 merged at 71efd6e99492855f26648d8bc7c1a7a22af00911; migration 143 retained before 144–145. Both tracker histories preserved. Combined schema candidate retains disjoint route changes; actual generator drift verification required. No live actions or gate changes.


### Investor retained-branch reconciliation — PR #94 (2026-12-12)
Baseline main 8f017a01dc8df2a7ffcd88e89aee20490c635e8a. Audited 117 branch-path entries across integration/investor-a01-a11, feat/investor-bloc-foundation, ci/inv09-be20-compatibility and ci/investor-ws01-be20: 26 identical, 81 modified, 10 absent. Source patch additions screened against the baseline/candidate; not a claim of full semantic equivalence. Source branches preserved. Compatibility test/race/browser source retained in accepted #58 or newer main; migration 065 original lines retained plus nonposting resale prerequisites. Current AuthBloc restore/sign-out tests and identity/session generation supersede old SessionBloc; debug-only credential gate retained. Existing version-pinned/snapshot holding, owned keyset top-up, notification retention, withdrawal command exclusion and support-reference implementations are not replaced with obsolete candidates. Candidate-only GitLab CI not imported. PR #94 restores missing shared read/load/notice, ledger metadata, content layout, status contrast, accessible auth/KYC/profile/notification/payment/history feedback; strengthens withdrawal generation regression and widget checks. At prior head d71af0d9f8b74920c9e0a0c76bcfd177458083b8, workflow 48998470142/job 150709216850 passed analysis, 181 Flutter tests and web release build; browser acceptance explicitly deferred. Fresh exact-head CI, native builds, remaining semantic edge-case checks, consolidated real browser acceptance, staging UAT and all financial policy dependencies remain required. No deployment, live migration, gate activation or merge.


## Group 02 — staging readiness checkpoint
BE-26-R2 remains open: 39 numbered receipts exactly match main through 039; 000 staging bootstrap differs and 11 seed/operator receipts need reconciliation. 76 subsequent migrations are not matched. Legacy fund_listing EXECUTE remains inherited in staging; migration 066 already contains the revocation, with full disposable upgrade acceptance added to the candidate. Both funding flags observed false; no live changes. SEC-004 runtime TLS and SEC-010 real scanner evidence remain pending. See production/admin/COMPLETION_PLAN.md and production/staging/STAGING_ROLLOUT.md. No closure or financial activation.


## Group 02 — concurrent main synchronization
Main advanced to `fb53f3b7e55062322ac883d33949c2e02fb0bfa6` during Group 02; two new append-only migration files (146 and 147) increase inventory to 118, of which 78 lack matches against the previously observed staging receipts. The 39 exact numbered receipts and 000 discrepancy remain unchanged in the original snapshot; re-query immediately before any authorized migration. Preserve all concurrent backend and proxy changes, including `TRUST_PROXY_HOPS=2` and host X-Forwarded-For overwrite. The historical 039 upgrade test accepts later appended migrations, not altered historical files. Corrected generated shell quoting and added syntax check before running the upgrade suite. CI for the synchronized candidate is required; no live changes or task closure.


## Backend Batch 4 — cycle 1 development checkpoint (2026-12-14)
Dedicated draft workstream from 174b49daf43d644f2f591adf1506d5f930677170. Initial reconciliation and operator-only settlement source/allocation/journal structural diagnostics (BE-21-R2/BE-30-R1); no trusted proposal, posting, certification or application dependency closure. All 25 residuals remain open. See [scoped register and dependency plan](docs/production/BACKEND-BATCH4-FINANCIAL-COMPLETION.md). Tests authored; fresh acceptance pending. No new migration, API change, privileged grant, financial activation, deployment or live migration.

### Backend Batch 4 — cycle 10 (2026-12-14)
- Prior 9390976b28f65a819d7226a805a3ca4fc48874d1: PG17/18 262/262 each, DB 16/16, exact API generation passed; actual migration 156 enforcement and restricted denial passed. Investor Web final gate intentionally deferred; native pending at inspection. No rerun.
- Provisional migration 157 adds nonfinancial immutable correction candidate, proposed recoverable/additional-credit persistence, original posted journal validation, independent evidence examination and restricted denial; tests authored, CI pending. Actual posted settlement is still blocked by 007; no receivable or journal recognized. BE-20-R5 and BE-22-R2 and all 25 residuals remain open. PR #133 migration 152–156 conflict must be reconciled before integration; #122 no migration changes. See scoped Batch 4 register. No deployment, merge or gate activation.

### Backend Batch 4 — cycle 11 (2026-12-14)
- Prior 4b378dec: PG17/18 263/263, DB 16/16 and API passed; native final acceptance intentionally deferred. 157 applied in disposable databases only.
- Provisional 158 adds gated operational recoverable recognition, typed independent financial approval and immutable audit/receipt, with exact original source and listing-linked document validation. No GL posting, collection, offset or discharge. Gate false, positive posted fixture blocked by 007; fresh regression CI pending. #133 migration conflicts retained for coordination. All 25 residuals remain open, no merge, deployment or activation.

### Backend Batch 4 — cycle 12
- c6b1f2d PG17/18 264/264, DB 16/16 and API passed; Web gate intentionally deferred. Provisional 159 adds BE-20-R5 verified receipt source, exact original-weight arithmetic and immutable candidate, no recovery posting, offset or discharge. CI pending; 007 unchanged. #133 conflicts retained. All 25 residuals remain open.

### Backend Batch 4 — cycle 13
- b6a03380 PG17/18 265/265 each, DB 16/16 and API passed. Main #133 merged at 0cd687f1; preserve accepted manual bank 152–156. Reconcile all Batch 4 SQL blobs unchanged under 157–164; preserve old commits and all main changes. Fresh combined CI pending, no live inventory claim. All 25 residuals remain open; no activation or merge into main.

### Backend Batch 4 — cycle 14
- Integrated 01fa8c7f: PG17/18 270/270, DB 16/16, exact API passed; all 125 main migration identities and eight renumbered SQL blobs verified. Provisional 165 implements gated typed late recovery financial approval, classification attestation and atomic posting for isolated already verified receipt cash. Both gates off, no offsets or fee, 007 unchanged; no actual posted fixture, fresh CI pending. General settlement execution and recoverable discharge remain open; all 25 residuals retained.

### Backend Batch 4 — cycle 15
- 6e20301 PG17/18 271/271, DB 16/16 and API passed. Provisional 166 adds disabled dedicated first post-settlement recovery receipt command, independent confirmation, exact incoming ledger journal and shared bank identity with no change to historical collection. Candidate source integration and FK retained. Positive fixture, evidence upload, cumulative recovery, discharge and general posting remain open; fresh CI pending. All 25 residuals preserved, no live action.

### Backend Batch 4 — cycle 16
- e75455e PG17/18 272/272, DB 16/16 and API passed. Provisional 167 adds immutable typed independent financial decision, exact source validation and ordinary settlement distribution plan, explicit zero no-journal, gate false, no posting or settlement state change. Positive synthetic ordinary approval regression authored, fresh CI pending. Specialized cases and full writer locking remain open; all 25 residuals preserved.

### Backend Batch 4 — cycle 17 prerequisite correction
- a5f3600 PG17/18 272/273 each; one identical actual failure in positive approval source validator (42703), DB/API passed. Correct unmerged 167 local record alias collisions only; unchanged regression, fresh CI pending. Atomic posting 168 not introduced until positive approval verified. #124 reserves 170. All 25 residuals preserved.


## Investor–Backend application dependency traceability (14 December 2026)

- [ ] Reconcile and maintain the [Investor–Backend dependency and acceptance matrix](docs/production/INVESTOR-BACKEND-DEPENDENCIES.md) in Backend Batch 4 (PR #131): map all 30 Investor-facing deliverables to existing backend tasks, exact contracts, database dependencies, responsible PRs, acceptance evidence and blockers. Also track manual banking and cross-cutting release dependencies. These are traceability rows, not additional canonical residuals; preserve all 25 existing backend residuals, 18 Investor parents and 134 audit findings. No requirement closed, policy approved or financial gate changed by this documentation.

## Backend Batch 4 — cycle-to-task execution matrix (2026-12-14)
- [Backend cycle-to-task matrix](docs/production/BACKEND-BATCH4-CYCLE-TASK-MATRIX.md) reconciles all 25 canonical residual IDs, 19 confirmed financial policy items and all 32 BE parent dependencies. Retains cycles 17–28; expands 25A–25G into actual delivery workstreams plus audit. No residual closed or new task ID created. Cycle 17 remains blocked by migration 167 full approval regression: db27b0e PG17/18 272/273, SQLSTATE 42P01 missing ci_sale_race_fixture. Latest source baseline 8c824105 includes Investor dependency register; exact CI pending at inspection. Resolve actual fixture failure before posting, retain all safeguards, no live action. Mapping-only checkpoint; no implementation or acceptance claim.

## Cycle 17 — approval regression fixture isolation (2026-12-14)
Mapped BE-21-R1 prerequisite for BE-22-R1, supporting BE-30-R1. Exact HEAD 0c9a3fc77f7110486788a953530e992b6b9d4df5: PG17 49168133310/job 151252353162 and PG18 49168133092/job 151252352421 both 272/273, zero skipped; sole failure SQLSTATE 42P01 at test line 87, historical fixture relation ci_sale_race_fixture missing. Both runs reached that line after successful ordinary independent approval, same-actor denial, hash denial, replay/conflict, persisted immutable decision and zero-journal-plan assertions. Entire regression not green. DB 49168133094 16/16, API 49168133002 and six other engineering workflows passed; native gate 151252577361 deliberately deferred; Investor validation running at inspection. Correct test dependency by creating its own independently funded, fully collected historical-rule listing using existing fixture template under a separate table name and exact same collection workflow; assert distinct listing, actual original historical rule and equal distribution arithmetic before existing historical rejection/return assertions. Clean both fixture tables; no production SQL, gate, role, migration or existing assertion weakened. Fresh exact-HEAD CI required before implementing 168 atomic posting. All 25 residuals and 19 policy items open/tracked; no live activation, merge, deployment, manual rerun or bypass.

## Cycle 17 — atomic ordinary settlement execution (2026-12-14)
Mapped BE-21-R1, BE-22-R1 and BE-30-R1. Exact prior db4e5ea88b84173ab0ee1556ef32330ac0beddfa PG17 49168521389/151253606713 and PG18 49168521395/151253606684 both 273/273, zero skips/fails, complete positive independent approval and historical rule rejection/return regression passed. DB 49168521398 16/16, API 49168521456 and remaining ten engineering workflows successful; Web gate 151254451621 explicitly deferred with validation success, native pending at inspection. #124 reserves 149/150/170, 168 free among open PRs; #122 unchanged, full retained/live inventory pending. Provisional 168 adds separate false execution gate requiring existing approval/internal funding gates, exact immutable decision/candidate source revalidation in READ COMMITTED, conservative NOWAIT table write exclusion plus ordered account locks/key, persisted settlement/version/allocation/distribution, exact ledger_post or zero no-journal receipt, immutable posted identity, guarded ordinary listing completion and stage 6, atomic audit/outbox, exact replay and deferred commit integrity. Historical 007 file unchanged; new guard permits only exact typed receipt-backed draft-to-posted transition, zero posted timestamp with no journal only with exact zero receipt, other historical checks retained. Generic reversal of new settlement journal denied until correction adapter. No runtime grants. Real ordinary posting, rollback, replay, exact journal, stage 6, immutable history and gate/ACL regressions authored in existing disposable fixture; fresh CI pending. Zero actual end-to-end fixture, concurrency across all writers, scalable common lock protocol, correction/late recovery, specialized cases, client projections and outbox consumer acceptance remain open. Conservative globally serializing locks are a gated interim design, not scalable production acceptance. No new policy, no live actions/merge/activation; 25 residuals and 19 policies remain tracked. Cycle 17 pending fresh CI; Cycle 18 full locking remains necessary.

## Cycle 17 — atomic execution verification correction (2026-12-14)
Mapped BE-21-R1, BE-22-R1/R2, BE-30-R1. Exact prior 7e074698517d4e2ad9b05ee7bdb2db0bbedc5dc3: PG18 49169470879/151256673294 273/273 zero skips/fails, positive ordinary atomic execution, actual exact journal/allocations, rollback/replay, stage 6, audit/outbox and restricted denial passed in combined approval/execution regression. PG17 49169470881/151256673235 and DB 49169470950/151256673741 failed before backend tests, at restricted concurrent shareholder waiver COMMIT: check_v11_settlement_journal invoker deferred trigger denied SELECT on settlement_v11_execution_receipts (42501). DB other 15 jobs pass, API 49169470868 and six other engineering workflows pass; Investor Web/native unfinished at inspection. Correct unmerged 168 trigger using established 161 fixed-search-path SECURITY DEFINER pattern, no runtime grant, null reversal guard; journal binding and reversal rejection unchanged. Existing restricted waiver race remains mandatory. Add separate zero-distribution fully collected v1.1 fixture using real paid expense 230001 cents, original capital 100001 and verified cross-shipment receipts 130000, independently approved proceeds and goods overruns with no new capital; exact zero allocation payouts, no monetary journal, stage 6 and immutable execution/outbox, replay and runtime ACL assertions. Fixture authored, not yet executed; all gates confined to disposable CI and restored. No policy change or residual closure. Cycle 18 scalable lock protocol remains pending Cycle 17 fresh acceptance; preserve 007, main/other branches, 19 policies, 25 residual IDs. No deployment, merge, live migration or activation.

## Cycle 17 — migration syntax correction (2026-12-14)
Mapped BE-21-R1, BE-22-R1/R2 and BE-30-R1. Exact HEAD c9756c2e2fa033408960b992187ae441d4b05e36: PG17 49169860838/151257898694 and PG18 49169860878/151257898805 failed applying 168, syntax error near dollar at line 327; DB 49169860919 8/16 passed, affected apply/upgrade paths failed and restore jobs failed; API 49169860833/151257899088 and six other engineering workflows passed. Native gate 151258366658 intentionally deferred; Investor validation unfinished at inspection. Root cause: previous scripted replacement emitted one dollar instead of the opening double-dollar delimiter on line 323 of check_v11_settlement_journal. Correct the single character only, verify complete SQL bytes equal the original 7e074698 migration plus exactly the intended fixed-search-path SECURITY DEFINER and non-null reversal condition patch, verify balanced dollar tags; no change to predicates, runtime grants, gates or zero regression. No local PostgreSQL execution claim. Fresh CI required for restricted shareholder waiver, ordinary posting and positive zero completion, no regression weakening. Cycle 17 remains open; 18 scalable writer synchronization not started, all 19 policies and 25 residual identities preserved. No live migration, merge, deployment, activation, bypass or manual rerun.

## Cycle 18 — scoped financial writer synchronization, first slice (2026-12-14)
Cycle 17 engineering acceptance verified on exact b557f076434125607d30ec313e19275660f87f64: backend 49170234299/151259073877 and PG18 49170234205/151259074087 each 273/273, zero skipped/failures; restricted concurrent shareholder waiver passed both, full combined ordinary/zero approval and atomic execution regression passed. DB 49170234411 16/16, API 49170234241/151259073823 plus six engineering workflows pass. Investor validation 151259370955 passed, web gate 151260181045 explicitly deferred. Native Android 151259244040 failed twice downloading Kotlin artifacts due to Maven Central HTTP 429, not app compilation; iOS skipped, no speculative dependency changes/retry. #122 36c444a6 unchanged, #124 reserves 149/150/170, 169 unreserved among open PRs; retained/deployed inventory still pending. Mapped BE-22-R1, BE-21-R1, BE-30-R1, BE-13/15–19/29 supporting. 169 introduces transaction-scoped shared writer and exclusive settlement advisory barriers over listing-resolved source DML, exact old/new identities, escrow entries, shared bank claims, fail-fast 55P03 to avoid inverse blocking, truncate boundary and compatible SHARE locks for genuinely shared mutable metadata. Trigger-only fixed-path definer, no runtime grants. Existing domain/key/sorted account locks remain. Separately disabled scoped mode selects the new path; existing verified global fallback is still the default. No financial gate enabled. Authored actual two-session listing write/lock and escrow-journal contention, unrelated listing progress, exact ordinary and zero execution via scoped mode, absence of global exclusive domain table locks and ACL tests; prior rollback continues exercising fallback. Fresh CI pending. Global document/rule/authority/approval/account-identity mutations still protected by shared metadata locks; existing ledger account contention remains. Full command/race inventory (including approval request ordering, funding, cancellation, receipt, expense, proceeds, amendment, recovery, wallet and manual banking), stale/retry and throughput acceptance remain before fallback removal. 25 residuals remain open; 19 policies preserved, no merge, deployment, live migration or activation.

## Cycle 18 — opaque bank claim compatibility correction (2026-12-14)
Mapped BE-22-R1, BE-21-R1, BE-30-R1, BE-25-R2 and supporting BE-13/15–19/29. Exact HEAD 2cd446fe437895cf178bff07e5721b905465ae62: backend 49171050661/151261700110 and PG18 49171050602/151261699819 both failed before Node regressions, in existing 157_manual_bank_acceptance_smoke.sql at line 174, SQLSTATE P0002 from v11_resolve_writer_listing line 29, INSERT synthetic shipment_receipt claim with uuidv7() source and non-escrow journal. Database 49171050663/151261700851 same failure; 15/16 jobs pass. API 49171050605/151261699616 plus six other engineering workflows pass. Investor validation 151261751790 success, Web 151262469007 deferred, native iOS running at inspection. #122 36c444a6 unchanged; #124 retains 149/150/170; no new migration reservation. Historical polymorphic external_incoming_payment_claims intentionally lacks source FK; original manual-bank duplicate claim fixture must remain unchanged. Correct unmerged 169 so an unresolved shipment claim takes the existing exclusive global maintenance advisory barrier, conflicting with every scoped settlement (shared maintenance barrier); actual shipment/recovery claims remain listing-scoped and existing uniqueness, immutability and receipt proof checks unchanged. No new direct grants or financial policy. Authored two-session opaque claim contention in both directions and rollback, and catalog assertions for all 47 row guards plus 47 truncate guards; existing manual-bank smoke unchanged. Fresh CI required, not locally executed. Scoped mode remains false, verified global fallback retained; full cross-command acceptance still pending. All 19 confirmed policies and 25 residual IDs preserved; no merge, deployment, live migration, activation, CI bypass or unnecessary reruns.

## Cycle 18 — real command contention acceptance (2026-12-14)
Verified baseline f3d3cf5744d3ea682200bf9f790887b5e4799f5d: backend 49171615003/151263499656 and PG18 49171614951/151263499750 each 273/273, zero skipped/fails, combined ordinary/zero settlement and 47+47 catalog guards, opaque bank claim and unrelated-listing/escrow contention passed; DB 49171614993 16/16, API 49171615055/151263499755 and six other engineering workflows passed. Native gate 151263829694 intentionally deferred, Investor validation workflow 49171615062 completed failure (policy gate to be distinguished from validation). Add independent disposable test settlement-v11-writer-commands.test.mjs for actual receipt confirmation, expense proposal, amendment proposal, investor funding, cancellation proposal and listing review approval commands, bidirectional barrier contention, exact successful retry after release, no partial ledger/domain/audit/outbox writes on rejection or rollback, and concurrent scoped locks on different listings. Forward contention isolates the actual exclusive listing advisory key because configuration gates are changed only in the writer's disposable transaction; reverse uses full scoped lock helper. No production migration changes, existing global fallback retained and scoped mode disabled. Remaining: fresh test verification, complete execution/decision races (expense payment, amendment decision, cancellation execution, Treasury funding, recovery/overrun/proceeds and stale-source/throughput), assess all shared metadata and post-settlement writer paths before fallback removal. BE-21-R1, BE-22-R1/R2, BE-30-R1 and supporting BE-13/15–19/29 remain open. No new policy, migration reservation, merge, activation, deployment or live migration. All 19 policies and 25 residual identities retained.

## Cycle 18 — decision/execution and stale-source contention (2026-12-14)
Exact HEAD 4dc492e05805fbe4f1c89076d164c3a87338b9ef verified PG17 49172604165/151266667422 and PG18 49172604174/151266667411 each 274/274, zero skipped/fails; six real command races (funding, receipt confirmation, expense/amendment/cancellation proposals, independent listing approval) passed in both directions, no partial writes, retry and rollback. DB 49172604194 16/16, API 49172604158 and all ten engineering workflows pass; Investor Web/native unfinished at inspection. Extend disposable regressions for actual expense payment, amendment decision, cancellation execution, Treasury overrun and overdue execution, proceeds approval, and shared metadata contention; existing historical overdue clock simulation confined to existing synthetic fixture, no production guard change. Add scoped stale approved source regression: actual listing version change, exact prior candidate/plan rejection, rollback and no posting. Retain original 47 source barriers, immutable claim and journal guards, global fallback default, disabled scoped/financial gates. No migration changes. Test authoring only at new HEAD, fresh CI required. Remaining: exact fresh results, recovery/correction paths, all source dependency and lock-order audit, simultaneous full executions and measured workload/scalability; no fallback removal until equivalent protection. All four registers updated; BE-21-R1, BE-22-R1/R2, BE-30-R1 and supporting BE-13/15–19/29 open, all 25 residual identities and 19 confirmed policies preserved. No merge, deployment, live migration, activation or CI bypass.


## Cycle 18 — Treasury fixture isolation correction (2026-12-14)
Exact HEAD 5ec02626af9014f40ca0964293172072ad138a82: PG17 49173032258/151268028637 and PG18 49173032333/151268029169 each 273/274, sole failure writer-command regression at line 119, SQLSTATE 23505 on financial_rule_versions_code_revision_key (synthetic_funding_test,1). Historical Treasury race fixture already inserts that fixed code; namespace only the new test's in-memory fixture copy using uuidv7, retaining original fixture and every command/assertion. DB 49173032089 and API 49173032077 plus six other engineering workflows passed; Investor validation job 151268180836 passed, exact Web gate 151268870086 explicitly deferred, native 49173032220 running at inspection. Fresh CI required; no local execution or claim of complete writer, recovery/correction, stale-source or scalability acceptance. Global fallback retained, scoped and financial gates disabled; all 25 residual identities and 19 policies retained. No merge, deployment, live migration, activation or CI bypass.


## Cycle 18 — bounded Treasury identity and posted correction contention (2026-12-14)
Exact HEAD 2daace33e14eb20e9f6aa67eab1131adfde21ee9: PG17 49173506322/151269572386 and PG18 49173506239/151269571993 both 273/274, zero skips, sole writer-command fixture failure SQLSTATE 22001 at line 119: 51-character generated rule code exceeds varchar(50). Shorten namespace to ci_wtr_ plus 32 UUID hex characters (39 total); preserve uniqueness and all historical fixture assertions. Eight engineering workflows passed including database, API and adapter; native 49173506248/151269986776 explicitly deferred, Android/iOS skipped, Investor Web pending at inspection. Add actual posted v1.1 correction source capture, two-session same-listing lock timeout, exact retry/replay, conflicting identity, independent review/stale hash and rollback/no journal/audit/outbox/recognition regression in the existing ordinary fixture. Test authoring only; fresh CI required. This covers existing listing-row serialization, not proof of equivalent scoped correction/recovery synchronization or concurrent correction review/recognition. Remaining: recovery and correction concurrency matrix, measured scalability, complete stale-source acceptance and exact CI. Global fallback retained, scoped and financial gates disabled; 25 residual identities and 19 policies preserved. No migration changes, merge, deployment, live migration, activation or CI bypass.


## Cycle 18 — correction examination and recoverable recognition contention (2026-12-14)
Exact HEAD 0043416bfb720956ec38d53c4b60ba23a2f42d78: PG17 49173834959/151270640512 and PG18 49173834859/151270640472 each 274/274, zero failures/skips; complete writer command fixture, ordinary/zero scoped settlement, changed listing source rejection and actual correction capture contention/replay passed. All ten engineering workflows pass. Investor validation job 151270950182 passed, Web gate 151271726606 failed (final acceptance not established); native Android 151270694925 running, iOS skipped at inspection. Extend real posted fixture with clean listing-bound evidence, durable nonfinancial correction candidate, two-session concurrent review rejection and exact committed review replay, recognition contention against listing row lock, independent approval, evidence mismatch denial, exact recognition/replay and conflicting reason denial, read-only recoverable projection, rollback and unchanged journal/audit/outbox/recognition counts. Recognition gate remains false outside the disposable transaction. Fresh CI required; test authoring only. Recovery positive path remains blocked on specialized approved-shortfall settlement fixture: ordinary 167 explicitly rejects unresolved collection and approved shortfalls; do not relax it or fabricate posted source. Full recovery receipt/candidate/approval/execution concurrency, broader stale sources and measured scalability still open. Global fallback retained, all 19 policies and 25 residual IDs preserved, no migration changes, merge, deployment, live migration, activation or CI bypass.


## Cycle 18 — bounded overlapping scope workload and stale cash source (2026-12-14)
Exact HEAD 56f51665151836da626f4fbf69d5bf9d935f4131: PG17 49174314998/151272168837 274/274 zero skips/failures, actual correction review and recoverable recognition contention/replay passed; database 49174314935 16/16 and seven other engineering workflows passed. PG18 49174314964/151272169349, Investor 49174314949 and native 49174314983 still running at inspection. Add six simultaneous real listing-scoped lock acquisitions over three rounds (18 acquisitions), verify absence of domain-global exclusive locks, same-key exclusion during overlap, release and unchanged domain/journal/audit/outbox counts, elapsed-time observation without arbitrary performance SLA. This measures lock acquisition only, not concurrent full financial posting or production throughput. Add actual extra one-cent escrow journal after independent approval, stale source rejection before settlement receipt, rollback restoring counts and cash. Fresh CI required; test authoring only. Specialized shortfall settlement remains prerequisite for positive late recovery; ordinary gate and source guards remain unchanged. Full concurrent execution/scalability, late recovery and broader stale-source acceptance remain open; global fallback retained. All 19 policies and 25 residual identities preserved; no migration changes, merge, deployment, live migration, activation or CI bypass.


## Cycle 18 — overlapping full monetary and zero settlement execution (2026-12-14)
Exact HEAD 55126d1452c1b979f7f4952111fc58872ce718b3: PG17 49174567766/151272971045 and PG18 49174567748/151272970647 each 274/274 zero skips/failures. Stale one-cent escrow source rejection and restoration passed; six overlapping scope acquisitions over three rounds passed, measured 36 ms PG17 and 41 ms PG18 for the complete 18-acquisition workload (not a production benchmark). All ten engineering workflows passed. Native gate 151273267399 explicitly deferred, Android/iOS skipped; Investor validation 151273244002 passed, Web gate 151274210675 failed pending final acceptance. Add actual independently approved monetary and zero-distribution fixtures; hold the first completed execution transaction open while a competing same-key execution is rejected and an unrelated zero execution completes. Verify both remain invisible before commit, deferred constraints, exact escrow closure, one journal/two settlements, outbox and replay. Gates are committed only within the loopback disposable CI database under serial node test execution, with restoration in finally and exact before/after assertions. This is test authoring only; fresh CI required. Distinct monetary settlements sharing destination accounts, measured throughput at scale, broader stale-source cases and specialized shortfall/late recovery remain open. Global fallback retained; 19 policies and 25 residual identities preserved. No production migration changes, merge, deployment, live migration, activation or CI bypass.


## Cycle 18 — shared monetary destination contention (2026-12-14)
Exact c16e4735a838801c7382b70768d7c81ad87e23cf: PG17 49175047591/151274490918 and PG18 49175047629/151274491102 274/274 each, zero skips/failures. Full monetary/zero overlap 78ms/98ms, scope workload 35ms/51ms; DB 49175047683 16/16 and ten engineering workflows pass. Investor validation and Android job 151274549224 pass; Web/native final acceptance gates fail deferred; iOS skipped. Extend actual three-listing fixture with independently approved second monetary settlement sharing actual credit destination(s), same-account NOWAIT denial across different listings, no partial receipt or visible credits, unrelated zero execution while busy, exact retry/replay after commit, two journals/three settlements and aggregate balance conservation. This covers ordinary common destination accounts only; no claim of shareholder Reserve or Treasury-specific monetary fixtures. Fresh CI required. Global fallback and gates retained, 19 policies and 25 residual identities preserved. Next specialized shortfall source acceptance, no ordinary gate relaxation, no merge/deployment/live migration/activation/CI bypass.


## Cycle 18 — specialized approved-shortfall source foundation (2026-12-14)
Shared-account commit 28483d346cca8461f049fc49c44e4e7b7a34b29b CI still pending at inspection. Extend unmerged 167 with operator-only repeatable-read evidence function v11_approved_shortfall_source: genuine live approved v1.1 listing, original confirmed sale, independently approved exact shortfall, clean scoped shortfall evidence, bounded exact verified bank receipt/journal sources, matched existing listing reconciliation, hashed nonfinancial evidence. No persisted specialized financial decision, posting authorization, receivable recognition, gate change or ordinary approval relaxation. Add actual 65000 invoice/40000 collected/25000 independently approved shortfall fixture and restricted runtime, wrong listing, ordinary financial approval denial, reopened source denial and no settlement/journal change tests. Test authoring only; fresh CI required. Specialized posting requires separate immutable decision and plan, revalidation under complete writer locks, policy authority for approved-shortfall treatment (19 of 22 items currently recorded; do not infer missing rules), and atomic posting plus late recovery acceptance. No additional migration number allocated; existing unmerged 167 extended. 25 residuals and 19 policies preserved; global fallback remains and all gates disabled outside disposable tests. No merge/deployment/live migration/activation/CI bypass.


## Cycle 18 — Treasury and revenue shared destination acceptance extension (2026-12-14)
Exact HEAD 3284e0a7ba9bbb998239c996ea98995c3bcff6f2: PG17 49176334957/151278700223 and PG18 49176334855/151278697607 each 274/274, zero skips/failures; ordinary shared-destination contention, exact retry, approved shortfall evidence source and ordinary shortfall approval denial passed. Full overlapping execution workload 160ms/148ms and scoped acquisition workload 36ms/38ms. All ten engineering workflows passed. Investor validation and Web result success (151280054545); Web final policy deferred. Native gate 151278945033 deferred, Android/iOS skipped. No actual failure requiring fix. Extend the two monetary fixture copies using the existing disposable overdue Treasury workflow and exact 5000-cent Treasury funding command, with independent checker, restored setting values and actual contribution assertions; require common credit destinations specifically revenue and Treasury, and exact capital/payout and previously verified contention/retry/conservation. Original ordinary and zero fixtures unchanged. Test authoring only, fresh CI needed. Reserve-specific positive contention remains blocked by separate shareholder settlement authority; ordinary plan explicitly excludes Reserve. Specialized shortfall posting remains pending complete policy authority and immutable decision/plan design; no new policy inferred. No global fallback removal. All 19 policy items and 25 residual IDs preserved; no migration changes, merge, deployment, live migration, activation or CI bypass.


## Cycle 18 — migration namespace reconciliation (2026-12-14)
Exact HEAD d7cf3badbcb770fbd1f2d958e2bb79c929a14b7b: seven workflows pass; PG17 49177864963/151283468671 and PG18 49177865017/151283469616 fail before regression execution with Duplicate migration prefix: 157. Database 49177864936 all 16 jobs fail (duplicate prefix and restore ValueError). Latest main inspected 10363c478b0dd785a2b9127741aeb5f219bfac00, five incoming manual bank migrations 157–161 must be retained unchanged. Rechecked seven other open PRs #135/#132/#126/#124/#122/#121/#118: only #124 has migrations, reserving 149/150/170. Move all thirteen #131 draft migration paths 157–169 to provisional 171–183 in dependency order, retaining exact SQL blob identities (no SQL, policy, trigger, gate, or test changes). Historical register references refer to their old provisional paths; use the following mapping for current filenames. No merged or live migration is renamed. Draft SQL exercised in disposable CI only; full retained branch and operator applied-history reconciliation still mandatory before release. Main unchanged; no merge or deployment. Investor validation passed (151283560057), Web gate deferred (151284345699); Android 151283709888 failed Maven Central HTTP 429, iOS skipped; native final gate failed. Do not change dependency versions or acceptance policies for external rate limit. Fresh combined CI required, Treasury contention remains unverified. All 19 policies and 25 residual IDs remain open as applicable; global fallback retained; no activation or live migration.

- `157_settlement_preparation_evidence.sql` → `171_settlement_preparation_evidence.sql` (blob `975389b6421d9b6f828238288145e8457120c587`)
- `158_financial_command_outcome_discovery.sql` → `172_financial_command_outcome_discovery.sql` (blob `4bf8a7003a34716914fcb40dce25afd0d0b610a1`)
- `159_settlement_expense_liability_evidence.sql` → `173_settlement_expense_liability_evidence.sql` (blob `a3d110521caa453f97d7283ec32b1b124986c675`)
- `160_settlement_v11_allocation_candidates.sql` → `174_settlement_v11_allocation_candidates.sql` (blob `3a310973eac9b180ae34097f1a48b287e7cba55e`)
- `161_listing_expense_retention_guard.sql` → `175_listing_expense_retention_guard.sql` (blob `01aca86fab81a5cf5fd512afe7a19115294c038b`)
- `162_settlement_v11_correction_evidence.sql` → `176_settlement_v11_correction_evidence.sql` (blob `b4eaa6703f0bad37899cfff59260adecfd270e53`)
- `163_settlement_v11_recoverable_recognition.sql` → `177_settlement_v11_recoverable_recognition.sql` (blob `36a210d9606bc301218c96cb2801a650547b9ad7`)
- `164_settlement_v11_late_recovery.sql` → `178_settlement_v11_late_recovery.sql` (blob `9c5351efba8e55feef03cf7d5f23182e2aa9376d`)
- `165_settlement_v11_late_recovery_execution.sql` → `179_settlement_v11_late_recovery_execution.sql` (blob `f7678b48ee655f94341487075e529870a4d1b825`)
- `166_settlement_v11_post_settlement_receipts.sql` → `180_settlement_v11_post_settlement_receipts.sql` (blob `805730577964e0e122014f3a524ee84d60247167`)
- `167_settlement_v11_general_financial_approval.sql` → `181_settlement_v11_general_financial_approval.sql` (blob `6a14afa9673391d78c12b312a203d44885001017`)
- `168_settlement_v11_atomic_execution.sql` → `182_settlement_v11_atomic_execution.sql` (blob `62ae996b13a336b9332f092197a8c8432b509e86`)
- `169_settlement_v11_scoped_writer_synchronization.sql` → `183_settlement_v11_scoped_writer_synchronization.sql` (blob `29800c756685e2e26206f74a5f60b03ed0fd0759`)
