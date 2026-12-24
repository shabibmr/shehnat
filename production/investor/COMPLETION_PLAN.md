# SHEHNAT Investor App completion and production readiness

This repository plan tracks [Issue #93](https://github.com/shabibmr/shehnat/issues/93). Use the [roadmap](TASKS.md) for parent task status, the [findings register](docs/FINDINGS_REGISTER.md) for individual findings and the [acceptance record](docs/RELEASE_ACCEPTANCE.md) for verification.

**Batch 01 candidate:** all 15 tasks have implementation or reconciliation evidence below. Exact-head CI and integration are tracked separately.

| Task | Candidate change |
|---|---|
| B01-01 | All 18 parents and 13 merged PR #89 improvements reconciled in [TASKS.md](TASKS.md). |
| B01-02 | Updated [README](README.md) for BLoC and Firebase. |
| B01-03 | Updated [API](docs/api.md), [navigation](docs/NAVIGATION.md), visible login metadata and [acceptance](docs/RELEASE_ACCEPTANCE.md). |
| B01-04 | [Register](docs/FINDINGS_REGISTER.md) records all 134 findings with original priorities and outstanding requirements. |
| B01-05 | Explicit development, testing, staging and production targets. |
| B01-06 | Localhost fallback available in development debug startup only. |
| B01-07 | Release checks the approved canonical HTTPS target before starting. |
| B01-08 | Platform Firebase options are checked before build; native release checks actual build defines. |
| B01-09 | Startup error handling with a controlled message and retry. |
| B01-10 | Staging origin comes from protected workflow input; reusable tooling has no staging URL. |
| B01-11 | Build wrapper provides web, Android AAB and iOS IPA entry points, plus disconnected smoke builds. |
| B01-12 | Offline preflight validates target registry, options, build number and native callback requirements. |
| B01-13 | [Migration manifest](docs/MIGRATION_MANIFEST.md) records merged identities, hashes and branch audit. |
| B01-14 | Release artifacts receive a version, source commit and file-level checksums. |
| B01-15 | [Runbook](docs/PRODUCTION_RUNBOOK.md) documents signing, provider and staging release gates. |

**Planning baseline:** 12 December 2026
**Repository:** [shabibmr/shehnat](https://github.com/shabibmr/shehnat)
**Baseline commit:** `e5d3268dcaf23040cedc6607bd7e1a91f25421b1`
**Application platforms:** Web, Android and iOS

## 1. Objective

Complete the SHEHNAT Investor App and its dependent backend services, resolving all 134 entries identified in the deployment readiness audit:

- 20 code and architecture findings (DEF-01–20)
- 94 functional gaps (GAP-001–094)
- 20 deployment requirements (DEP-01–20)

The objective is not merely to make the application compile or pass unit tests. It is to deliver a secure, commercially functional investment platform with a complete financial lifecycle, reliable deployment infrastructure and verified production readiness.

**Target investor lifecycle:** Registration and authentication → KYC and administrative approval → verified bank account and wallet funding → approved shipment discovery and atomic investment → shipment progress → reconciled settlement and profit distribution → verified withdrawal and external payout → statements and reporting.

## 2. Development strategy

The remaining development should be divided into 12 implementation batches, followed by three formal release acceptance phases.

Development must reuse the existing implementation wherever possible. The 13 Investor Batch 1 improvements already merged through PR #89 must not be unnecessarily rewritten.

| Batch | Workstream | Priority | Dependency |
|---|---|---|---|
| 01 | Codebase reconciliation and deployment configuration | P0 | None |
| 02 | Authentication and session security | P0 | 01 |
| 03 | Registration, KYC and legal agreements | P0 | 02 |
| 04 | Bank accounts and beneficiary verification | P0 | 03 |
| 05 | Wallet funding and payment integration | P0 | 03, 04 |
| 06 | Dashboard, discovery and investment participation | P0/P1 | 03, 05 |
| 07 | Portfolio, shipment progress and settlement | P0 | 06 |
| 08 | Withdrawals and external payouts | P0 | 04, 05 |
| 09 | Equity Investor, Treasury and Reserve | P0/P1 | 07 |
| 10 | Notifications, documents and financial statements | P1 | Parallel |
| 11 | Demo account completion | P1 | Parallel |
| 12 | UI/UX, localization, performance and accessibility | P1 | Parallel |
| 13 | Consolidated engineering acceptance | P0 | Applicable implementation batches |
| 14 | Staging deployment and UAT | P0 | 13 |
| 15 | Production deployment and mobile distribution | P0 | 14 |

These are proposed work packages, not new approved business rules. The existing financial safeguards, 25 backend residual requirements and original migration identities must be preserved throughout.

---

# Phase A — Application Development

## Batch 01 — Codebase reconciliation and deployment configuration

**Objective:** Establish a reliable, maintainable foundation before developing the remaining financial functionality.

**Proposed branch:** `feat/investor-release-foundation`

### Implementation tasks

- [x] **B01-01** — Reconcile the Investor roadmap with actual merged code and CI evidence. Evidence: [TASKS.md](TASKS.md) keeps the 18 parents and remaining device UAT; [README](README.md) matches that code. PR #96 workflows [49003632968](https://github.com/shabibmr/shehnat/actions/runs/49003632968) and [49003632975](https://github.com/shabibmr/shehnat/actions/runs/49003632975).
- [x] **B01-02** — Update the Investor README, removing obsolete Riverpod and authentication descriptions. Evidence: [README](README.md) describes BLoC and merged Google sign-in, and leaves physical-device UAT open.
- [x] **B01-03** — Update API documentation, navigation descriptions and release acceptance records. Evidence: [API](docs/api.md), [navigation](docs/NAVIGATION.md), and [acceptance](docs/RELEASE_ACCEPTANCE.md). The Batch 01 baseline names PR #96 head `729714683b506c8c16a9befe620468f7976023a8` and those two workflows. Staging UAT and production release stay open.
- [x] **B01-04** — Create a canonical completion register containing all 134 audit entries. Evidence: [FINDINGS_REGISTER.md](docs/FINDINGS_REGISTER.md) lists DEF-01–20, GAP-001–094 and DEP-01–20.
- [x] **B01-05** — Introduce explicit development, testing, staging and production configurations. Evidence: `InvestorEnvironment` in [config.dart](lib/config.dart) and the four rows in [PRODUCTION_RUNBOOK.md](docs/PRODUCTION_RUNBOOK.md).
- [x] **B01-06** — Restrict localhost API fallback to development builds. Evidence: [config.dart](lib/config.dart) and [config_test.dart](test/config_test.dart). Development debug may use `http://localhost:8080`.
- [x] **B01-07** — Require valid HTTPS API configuration for staging and production release builds. Evidence: `valid_https_origin` in [native_preflight.py](scripts/native_preflight.py) and `test_origin_restrictions`.
- [x] **B01-08** — Validate Firebase configuration before generating distributable artifacts. Evidence: [native_preflight.py](scripts/native_preflight.py) `validate` and `test_missing_or_extra_values`. Release preflight rejects a missing Firebase field and an OIDC audience that does not match the project id (`test_staging_workflow_rejects_missing_origin_and_oidc_mismatch`).
- [x] **B01-09** — Handle Firebase startup failures with a controlled recovery screen. Evidence: [startup.dart](lib/startup.dart), [main.dart](lib/main.dart), and [startup_test.dart](test/startup_test.dart). A startup failure shows retry and does not construct `FirebaseSessionRepository`.
- [x] **B01-10** — Remove hardcoded staging endpoints from reusable release tooling. Evidence: `staging_workflow_options` in [build_investor.py](scripts/build_investor.py) reads `INVESTOR_API_ORIGIN`. `production/investor/scripts` has no `staging.algoray.tech` host. `test_staging_workflow_rejects_missing_origin_and_oidc_mismatch` fails when that variable is unset.
- [x] **B01-11** — Implement environment-specific build scripts for web, Android and iOS. Evidence: [build_investor.py](scripts/build_investor.py) accepts `web`, `android`, and `ios`. `python3 scripts/build_investor.py testing web` wrote `build/investor-manifests/investor-testing-web-0.1.0+1-a9b768bd3acb.json`. iOS production preflight refuses a signed build off macOS (`test_deployment_preflight_rejections`).
- [x] **B01-12** — Add deployment configuration preflight validation. Evidence: `preflight` runs before `flutter pub get` and `flutter build`. `test_deployment_preflight_rejections` and `test_preflight_only_exits_before_flutter_build` cover a missing `android/key.properties`, a production build without an explicit build number, a target outside the approved registry, and `--preflight-only`.
- [x] **B01-13** — Prepare a migration manifest covering merged and reserved migration identities. Evidence: [MIGRATION_MANIFEST.md](docs/MIGRATION_MANIFEST.md) lists all 151 SQL files on main `a9b768bd3acb35f2553dc9e1a5be38d0cefd53eb`, including both historical 052 files, with SHA-256. The operator-applied staging inventory stays unchecked, so DEP-03 stays partial.
- [x] **B01-14** — Establish artifact versioning, commit identification and release manifests. Evidence: `write_manifest` in [build_investor.py](scripts/build_investor.py) and `test_manifest_binds_files_and_source_revision`. The testing web manifest records git SHA, version, build number, Flutter version, Dart version, and a SHA-256 for each output file.
- [x] **B01-15** — Reconcile native signing and deployment documentation. Evidence: [PRODUCTION_RUNBOOK.md](docs/PRODUCTION_RUNBOOK.md) separates unsigned iOS CI smoke from a signed release, which needs an authorized macOS host and untracked `android/key.properties`. No keystore or secret xcconfig is committed.

### Proposed environment architecture

Shared Flutter codebase with isolated environments: Development (local API and test accounts); Testing (disposable database and synthetic fixtures); Staging (restricted API and configured Firebase); Production (approved live API and verified identity). Isolate credentials, databases, configuration and financial activation controls.

### Acceptance criteria

Release builds must reject missing or insecure configuration. Development authentication must never appear in distributed artifacts. No release artifact may accidentally connect to localhost or an unintended environment. All canonical task records must agree with actual implementation and verified evidence.

**Audit coverage:** DEF-01–05, DEF-16–20, DEP-02–03.

---

## Batch 02 — Authentication and session security

**Objective:** Complete the approved authentication scope and provide reliable, secure investor access across all three platforms.

**Proposed branch:** `feat/investor-authentication-completion`

### Authentication functionality

- [x] **B02-01** — Review existing Firebase authentication and backend token verification. Evidence: [AUTHENTICATION_BATCH02.md](docs/AUTHENTICATION_BATCH02.md). `FirebaseSessionRepository` and `production/backend/src/auth.ts` still verify signature, issuer, audience, token age, and an active customer account. Staging sign-in is not this check.
- [ ] **B02-02** — Complete Google authentication configuration for web.
- [ ] **B02-03** — Complete Android authentication configuration and signing fingerprint validation.
- [ ] **B02-04** — Complete iOS authentication configuration, bundle identity and callback handling.
- [ ] **B02-05** — Implement email/password authentication if approved for launch.
- [ ] **B02-06** — Implement verified mobile-number authentication if approved.
- [ ] **B02-07** — Implement OTP verification, expiry, resend and abuse protection where required.
- [ ] **B02-08** — Implement secure account recovery and password reset where applicable.
- [ ] **B02-09** — Implement identity linking to prevent duplicate investor accounts across providers.
- [ ] **B02-10** — Implement transaction PIN controls if approved by the financial security policy.
- [ ] **B02-11** — Implement native biometric reauthentication if approved.

### Session hardening

- [x] **B02-12** — Verify token refresh during active financial requests. Evidence: [token_refresh_test.dart](test/token_refresh_test.dart). A fresh token is reused. A ten-minute token is refreshed. An identity change during refresh discards the credential. Live simultaneous traffic past the server age limit remains open.
- [x] **B02-13** — Complete browser cross-tab logout and account switching. Evidence: [google_auth_bloc_test.dart](test/google_auth_bloc_test.dart) covers logout fencing, A-B-A identity changes, and an external identity switch. Two-browser UAT remains open.
- [ ] **B02-14** — Verify concurrent sessions across different devices. Engineering clients are generation-scoped. Physical-device sessions stay in Batches 14 and 15.
- [x] **B02-15** — Strengthen suspended and revoked account handling. Evidence: [session_lifecycle_test.dart](test/session_lifecycle_test.dart) and [api_session_repository_test.dart](test/api_session_repository_test.dart). An inactive account cannot restore. A definitive rejection retires the current client and cannot fence a replacement account.
- [x] **B02-16** — Verify secure token and sensitive-cache clearance. Evidence: logout clears the stored credential without a network request, and the logout recovery marker blocks restore until provider cleanup finishes. Device-storage inspection remains open.
- [x] **B02-17** — Verify application restart and expired-session recovery. Evidence: an expired restored credential is cleared, and a failed logout blocks restore until cleanup succeeds. A physical restart remains open.
- [x] **B02-18** — Complete rate-limit, invalid-token and authentication-abuse testing. Evidence: [auth-session.test.mjs](../backend/tests/auth-session.test.mjs) rejects an invalid token, a token older than 15 minutes, and a JWKS outage. [proxy-rate-limit.test.mjs](../backend/tests/proxy-rate-limit.test.mjs) enforces 100 requests per minute per client. Registration is limited to 10 per minute. Configured-provider abuse UAT remains open.
- [x] **B02-19** — Verify that pending or restricted accounts cannot bypass financial access restrictions. Evidence: `registration required cannot access financial routes` in [google_auth_bloc_test.dart](test/google_auth_bloc_test.dart). The server still applies customer eligibility. Staging deep-link acceptance remains open.
- [x] **B02-20** — Revalidate ambiguous financial requests after identity changes without losing replay protection. Evidence: a late money receipt after scope close is uncertain, not an HTTP rejection. A registration queued before restore cannot register against the replacement identity (`auth_bloc_test.dart`). Account-scoped idempotent replay is unchanged. Browser replay acceptance remains open.

### Acceptance criteria

- All approved authentication methods work against the configured staging identity provider.
- Revoked, suspended and unauthorized sessions cannot access protected data.
- Account switching never exposes the previous investor's information.
- Duplicate identity registration is prevented.
- Android and iOS authentication passes on physical devices.
- PIN or biometric authentication never replaces backend authorization.

**Audit coverage:** DEF-13, GAP-001–008, DEP-08, DEP-15.

**Decision required:** Confirm whether Google authentication alone is sufficient for the initial release or whether email/password, phone OTP, PIN and biometrics are mandatory.

---

## Batch 03 — Registration, KYC and legal agreements

**Objective:** Complete the investor onboarding and compliance lifecycle.

**Proposed branch:** `feat/investor-kyc-completion`

### Target KYC workflow

Registration → personal and residential information → identity documents → financial information and suitability → legal terms and investor agreement → review and submission → administrative verification. Approved: activate if eligible. Returned: correct and resubmit. Rejected: restrict access. Continue ongoing KYC monitoring and renewal.

### KYC and registration tasks

- [ ] **B03-01** — Implement configurable country-specific KYC requirements.
- [ ] **B03-02** — Support approved identity document types by jurisdiction.
- [ ] **B03-03** — Add identity document issue date, expiry date and issuing country.
- [ ] **B03-04** — Support multiple required evidence documents, including document front/back where applicable.
- [ ] **B03-05** — Complete configurable address verification requirements.
- [ ] **B03-06** — Add employment status, employer and business information.
- [ ] **B03-07** — Add income range and investment experience fields where approved.
- [ ] **B03-08** — Implement investor suitability information collection under approved policy.
- [x] **B03-09** — Consolidated review stays frozen until explicit confirmation. Late upload, recovery, and re-review cannot replace reviewed or confirmed evidence (`kyc_bloc_test.dart`). The same revision keeps unsaved edits; a changed revision reloads the owned profile (`kyc_widget_test.dart`). Browser UAT remains open.
- [x] **B03-10** — Server history prefers the single unresolved identity application and fails closed on duplicates (`kyc_repository_test.dart`). A stale post-submit read cannot reopen the acknowledged draft; a later returned revision can (`kyc_bloc_test.dart`). Unsaved form text is not stored on the device. Live recovery UAT remains open.
- [ ] **B03-11** — Complete KYC expiry and renewal processing.
- [ ] **B03-12** — Implement expiry reminders and server-authorized restrictions.
- [ ] **B03-13** — Integrate bank-account onboarding from Batch 04 into registration.
- [ ] **B03-14** — Support additional document requests and administrative review comments.
- [ ] **B03-15** — Complete KYC status history and approved correction procedures.

### Legal agreements

- [ ] **B03-16** — Implement approved legal document publication and version management.
- [ ] **B03-17** — Add separate investor agreement acceptance.
- [ ] **B03-18** — Implement the approved digital signature or acceptance evidence mechanism.
- [ ] **B03-19** — Persist agreement identity, revision, timestamp and investor identity.
- [ ] **B03-20** — Provide access to previously accepted legal documents.
- [ ] **B03-21** — Handle changed legal terms and required reacceptance.
- [ ] **B03-22** — Verify document scanning, encryption, access authorization and secure storage.
- [ ] **B03-23** — Complete administrative maker-checker KYC acceptance.

### Acceptance criteria

KYC requirements must be determined by approved backend policy, not hardcoded independently by the Investor UI. Applications must not be approved using unverified or inaccessible evidence. Every legal acceptance must be attributable to the correct investor and document revision. Expired KYC must trigger the approved restrictions.

**Audit coverage:** GAP-009–018, DEP-07, DEP-17.

---

## Batch 04 — Bank accounts and beneficiary verification

**Objective:** Implement the complete bank-account management lifecycle required for verified deposits and withdrawals.

**Proposed branch:** `feat/investor-bank-accounts`

### Functional tasks

- [x] **B04-01** — Profile and KYC status open Bank Accounts only when wallet commands are allowed (`bank_accounts_widget_test.dart`). Browser UAT remains open.
- [x] **B04-02** — The add form uploads bank proof, then submits the owned account. An incomplete form sends nothing (`bank_accounts_widget_test.dart`). Browser UAT remains open.
- [x] **B04-03** — Country, bank, holder, and optional branch are captured and trimmed (`bank_accounts_widget_test.dart`). Browser UAT remains open.
- [x] **B04-04** — IBAN, account number, and SWIFT/BIC are checked before upload. Customer responses keep the last four (`bank-accounts.test.mjs`). Browser UAT remains open.
- [x] **B04-05** — Maintained national IBAN formats are rejected before proof upload (`bank_accounts_widget_test.dart`). Unlisted countries stay on the generic structure and mod-97 checks. No new country-eligibility policy. Browser UAT remains open.
- [ ] **B04-06** — Implement account-holder ownership verification using an approved mechanism. POL-06 remains open. Staff review of uploaded proof is not an ownership provider.
- [x] **B04-07** — Owned `bank_proof` is uploaded before the account command, and the server requires a clean owned proof. Configured scanner, encryption, and storage acceptance remain open.
- [x] **B04-08** — A verified account that is not already preferred can be set as the default. Pending and already-preferred accounts send nothing, and no withdrawal is submitted (`bank_accounts_widget_test.dart`). Browser UAT remains open.
- [x] **B04-09** — Removal is versioned. A verified active account cannot be edited in place. Resubmission clears verification and requires fresh proof (`bank-accounts.test.mjs`). Browser UAT remains open.
- [x] **B04-10** — Staff with `bank.verify` can verify, return, or reject a pending account. The customer cannot decide (`bank-accounts.test.mjs`). No second-person bank-approval rule is added. Admin browser UAT remains open.
- [x] **B04-11** — Owned accounts show the latest verification events in version order, and the history archive includes inactive accounts (`bank_verification_history_test.dart`, `bank_history_archive_test.dart`). Browser UAT remains open.
- [x] **B04-12** — Returned and rejected accounts stay distinct. A rejected account asks for a new submission with fresh proof (`bank_accounts_widget_test.dart`). Browser UAT remains open.
- [x] **B04-13** — Eligible bank discovery is keyset-paginated. Engineering verified in PR #109. Staging UAT remains open.
- [x] **B04-14** — Approved investors open bank setup from KYC status, wallet funding, and withdrawals. Withdrawal selection uses verified accounts (`bank_accounts_widget_test.dart`, `withdrawal_bank_navigation_test.dart`). Capturing a bank before identity approval remains GAP-015. Browser UAT remains open.

### Security requirements

Bank details must be encrypted as required, masked in application responses and accessible only to authorized parties. Ownership and verification must be checked again by the server when a withdrawal is requested. Editing verified financial details must not silently preserve verification for changed beneficiary information.

The bank-account state transitions should support the following model, subject to approved policy:

Draft → Pending verification → Verified / Returned / Rejected. Returned accounts may be corrected and resubmitted; verified accounts may be deactivated under approved policy.

**Audit coverage:** DEF-11, GAP-015, GAP-052–056.

---

## Batch 05 — Wallet funding and payment integration

**Objective:** Enable verified external deposits and secure wallet credit.

**Proposed branch:** `feat/investor-payment-integration`

This is one of the highest-priority commercial development batches. The existing top-up history implementation should be retained and extended rather than replaced.

### Payment architecture

Investor App (deposit request) → SHEHNAT Backend (payment intent and idempotency) → approved payment provider/bank → payment verification (authenticity, amount, currency, reconciliation) → authorized atomic ledger command → confirmed posted investor wallet credit.

### Implementation tasks

- [ ] **B05-01** — Select and approve the payment provider or bank transfer operating model.
- [ ] **B05-02** — Define payment provider interfaces and adapters.
- [ ] **B05-03** — Implement payment request creation with exact integer-cent amounts.
- [ ] **B05-04** — Implement provider checkout or verified bank payment instructions.
- [ ] **B05-05** — Implement pending payment status and refresh.
- [ ] **B05-06** — Implement authenticated payment webhooks where supported.
- [ ] **B05-07** — Validate webhook authenticity and reject tampered or replayed events.
- [ ] **B05-08** — Implement authoritative provider status retrieval.
- [ ] **B05-09** — Implement bank payment evidence submission if supported by approved policy.
- [ ] **B05-10** — Implement independently verified payment confirmation.
- [ ] **B05-11** — Implement atomic wallet credit using the existing ledger architecture.
- [ ] **B05-12** — Enforce unique external payment references and idempotency.
- [ ] **B05-13** — Handle duplicate, delayed and out-of-order provider events.
- [ ] **B05-14** — Implement failed, expired and cancelled payment handling.
- [ ] **B05-15** — Implement partial, excess and mismatched payment handling under approved rules.
- [ ] **B05-16** — Implement approved refund and chargeback handling.
- [ ] **B05-17** — Implement payment reconciliation reports for Finance.
- [ ] **B05-18** — Integrate payment history and ledger receipts with the Investor App.
- [ ] **B05-19** — Implement provider timeout and uncertain-result recovery.
- [ ] **B05-20** — Add disabled-by-default payment release controls.

### Mandatory financial safeguards

A client-side payment success response, uploaded receipt or unverified webhook must never independently increase the wallet balance.

Acceptance requires verified external payment identity, matching amount and currency, authorized ledger execution, exact-cent reconciliation and duplicate-credit prevention.

Provider fees, settlement timing, refunds, chargebacks and payment finality must be approved before enabling real deposits.

**Audit coverage:** GAP-040–048, DEP-09.

**14 December 2026 — manual-bank overlay:** ADR 0025 and merged #133/#137 establish the approved interim staff-recorded USD route. Draft #138 reconciles all B05-01–20 in [Batch 05 matrix](docs/WALLET_FUNDING_BATCH05.md). Preserve gateway requirements and MB-02/03/46; no parent checkbox or release gate closed.

---

## Batch 06 — Dashboard, discovery and investment participation

**Objective:** Complete investor-facing discovery, investment information and the reviewed participation journey.

**Proposed branch:** `feat/investor-opportunities-completion`

### Dashboard and analytics

- [x] **B06-01** — Complete authoritative investment performance summary APIs. Client reads `GET /api/v1/me/returns/summary` (migration 219) as the account-wide realized snapshot. Investor-specific forecasts stay open under B06-03. The loaded-month chart under B06-07 is not an account-wide period comparison. Release acceptance is separate.
- [x] **B06-02** — Display invested, refunded and net invested capital. Engineering complete at `f93f1a3b` (273/273 tests); release acceptance tracked separately.
- [ ] **B06-03** — Display expected returns separately from realized returns. Each opportunity shows expected sale minus expected cost (the funding target) and labels it as not an investor entitlement. An approved investor-specific forecast remains unpublished.
- [ ] **B06-04** — Add active and completed investment summaries.
- [ ] **B06-05** — Add expected settlement dates and upcoming settlements. Loaded holdings show the existing operational completion (`revisedExpectedAt`) and label it as operational, not a settlement or payment date. An authorized settlement schedule remains unpublished.
- [ ] **B06-06** — Implement account-wide recent activity.
- [ ] **B06-07** — Add period filters and investment performance charts. The dashboard charts realized posted profit/loss by UTC month from loaded posted allocations only. There is no forecast line and no period filter. Account-wide period metrics remain open.
- [ ] **B06-08** — Implement dashboard refresh after confirmed financial events.

### Opportunity management

- [ ] **B06-09** — Complete shipment commodity and quantity information. Supported category/unavailable-disclosure engineering verified at `12a19de8` (338/338); full SHP-04 approved revision-bound description/quantity/unit projection remains blocked.
- [ ] **B06-10** — Complete shipment route and logistics details. Supported country labels/unavailable logistics disclosure verified at `619db688` (339/339); full SHP-07 approved revision-bound logistics projection remains blocked.
- [x] **B06-11** — Display approved funding allocation and availability. Engineering complete at `2cdbaa07` (276/276 and Web build); actual paid source breakdown remains a separate backend dependency. Release acceptance separate.
- [ ] **B06-12** — Display approved risk, compliance and financial terms. Supported warning/reference/disclosure-availability presentation verified at `243c0733` (340/340); full approved investment-specific disclosure and POL-03/14 remain blocked.
- [ ] **B06-13** — Expose only authorized counterparty information. Reconciled at `639740fd`; existing anonymous disclosure preserved, full SHP-05/GAP-029 remains policy blocked.
- [ ] **B06-14** — Implement secure access to approved shipment documents. Reconciled at `bc97b3b0`; authorized discovery/download remains blocked by IBD-26/POL-03, GAP-027 and SHP-10/INV-05.
- [x] **B06-15** — Display approved milestones and expected timelines (supported operational scope verified at d20cb481, 309/309 tests; additional authorized projection and IBD-11 settlement dependency retained).
- [x] **B06-16** — Verify filters, search, pagination and discovery consistency (supported contract engineering verified at 02ee40d4: 300/300 tests, strict analysis, Web build). **Retained blocked requirement:** backend stable snapshot/cursor with concurrent-change detection; full cross-page consistency and release acceptance remain outstanding.

### Investment participation

- [ ] **B06-17** — Reconcile participation screens with the approved investment-specific legal disclosures. Reconciled at `ba6ef6af`; approved publication/applicability and revision-bound acceptance remain blocked (POL-03, GAP-025, IBD-28).
- [ ] **B06-18** — Bind applicable disclosure and agreement revisions to the server-side contribution review receipt.
- [ ] **B06-19** — Display approved charges, risk information and expected returns before confirmation.
- [x] **B06-20** — Verify stale-term and changed-allocation handling. Engineering complete at `f93f1a3b`; stale revision and refreshed capacity regressions passed; release acceptance separate.
- [x] **B06-21** — Revalidate verified balance, minimum contribution, remaining capacity and restrictions. Engineering complete at `44302e36`: 288/288 Flutter tests, 12/12 targeted regressions, strict analysis and selected iOS build passed. Final integrated release acceptance separate.
- [x] **B06-22** — Preserve durable same-key submission recovery (supported engineering scope verified at e7be4378: 302/302 tests, strict analysis and Web build). **Retained blocked requirement:** IBD-22 owner-scoped authoritative contribution outcome lookup, including loss of local storage; final release acceptance outstanding.
- [ ] **B06-23** — Complete consolidated Chrome financial command-lock testing. **Blocked:** regression authored and static/ordinary engineering verified at 98e349f2 (307/307, Web build); focused Chrome execution and consolidated real-browser acceptance outstanding.
- [x] **B06-24** — Verify simultaneous participation requests and exact ledger reconciliation (engineering verified at bc316c3; PG18 and backend 246/246 each; browser and staging acceptance remain separate).
- [x] **B06-25** — Complete investment confirmation and receipt presentation. Engineering complete at `6ce96a90`: 291/291 Flutter tests, 3/3 receipt regressions, strict analysis and selected Android debug/synthetic-signed release builds passed. B06-18/IBD-28 legal binding remains separate; final integrated release acceptance outstanding.

Existing atomic funding commands, review receipts, replay protections and server-side controls must be preserved. This batch extends their functionality without weakening the safeguards already implemented.

**Audit coverage:** DEF-14, GAP-019–031.

---

## Batch 07 — Portfolio, shipment progress and settlement

**Objective:** Deliver the complete post-investment lifecycle from contribution through capital return and profit/loss settlement.

**Proposed branch:** `feat/investor-settlement-completion`

### Portfolio improvements

- [ ] **B07-01** — Reuse existing version-aware portfolio and holding read APIs.
- [ ] **B07-02** — Evaluate and improve full-account portfolio query performance.
- [ ] **B07-03** — Verify projection fingerprint consistency under concurrent changes.
- [ ] **B07-04** — Improve pagination recovery when financial records change.
- [ ] **B07-05** — Verify historical listing versions and immutable holding identity.
- [ ] **B07-06** — Complete active, completed, cancelled and settled investment views.

A04-01 candidate [#140](https://github.com/shabibmr/shehnat/pull/140): reuse B07-01/05 version-aware reads; extend B07-03/04 count, amount and status reconciliation with fail-closed pagination, B07-06 loaded listing-status filters and deep links, and account-wide versus loaded-only summary. B07-02 representative workload and restricted concurrency remain outstanding; settled views depend on authoritative posted evidence. No checkbox closed before acceptance. See [scoped Batch 07 register](docs/PORTFOLIO_BATCH07.md).
- [ ] **B07-07** — Complete shipment timelines and milestone presentation.
- [ ] **B07-08** — Display approved schedule changes and delays.
- [ ] **B07-09** — Implement investment-specific document access.

### Settlement engine

The existing backend settlement diagnostics, draft-source functionality, reconciliation checks and posting-preview implementation should form the engineering foundation.

1. Operational completion and verified financial source records.
2. Settlement draft: authoritative capital, revenue, cost and allocation calculation.
3. Reconcile escrow, receipts, expenses and obligations.
4. Independent approval bound to exact settlement revision.
5. Authorized execution: atomic journal and allocation posting.
6. Investor statement: posted capital, profit/loss and payment references.

- [ ] **B07-10** — Reconcile settlement requirements with approved financial specifications.
- [ ] **B07-11** — Implement or complete the authoritative settlement posting command.
- [ ] **B07-12** — Bind settlement execution to approved immutable source records.
- [ ] **B07-13** — Enforce independent financial approval.
- [ ] **B07-14** — Implement exact-cent capital return allocation.
- [ ] **B07-15** — Implement approved profit and loss allocation.
- [ ] **B07-16** — Implement approved charges and management fee treatment.
- [ ] **B07-17** — Implement loss-bearing and compliance-hold treatment under approved policy.
- [ ] **B07-18** — Enforce balanced, atomic journal posting.
- [ ] **B07-19** — Prevent duplicate or concurrent settlement execution.
- [ ] **B07-20** — Implement immutable settlement execution receipts.
- [ ] **B07-21** — Implement investor profit/loss statement breakdown.
- [ ] **B07-22** — Implement settlement history and capital-return statements.
- [ ] **B07-23** — Integrate wallet and portfolio refresh after posting.
- [ ] **B07-24** — Implement approved resale and replacement-sale disposition.
- [ ] **B07-25** — Implement approved insurance recovery.
- [ ] **B07-26** — Implement approved salvage recovery.
- [ ] **B07-27** — Implement approved late-recovery and post-settlement corrections.
- [ ] **B07-28** — Verify full settlement and ledger reconciliation using restricted PostgreSQL integration.

### Required acceptance scenarios

Test profitable investments, losses, zero-profit settlements, partial refunds, cancellations, failed approvals, duplicate execution attempts, concurrent approvals and approved recovery cases. Financial assertions must cover actual persisted journal entries and beneficiary balances, not just returned API values.

No settlement posting may be activated until the financial rules and operational acceptance are approved.

**Audit coverage:** DEF-08–10, GAP-032–039, DEP-09.

---

## Batch 08 — Withdrawals and external payouts

**Objective:** Complete the withdrawal lifecycle from investor request to verified external payment.

**Proposed branch:** `feat/investor-payout-completion`

The existing withdrawal request, review, internal hold and verified bank-selection implementation should remain the foundation.

### Proposed lifecycle

Investor request → server validation and internal hold → independent financial approval → authorized payout submission → external provider verification → ledger completion and reconciliation. Rejected/cancelled: release or retain hold per authorized policy. Failed/uncertain: reconcile provider outcome before retry or hold release.

### Implementation tasks

- [ ] **B08-01** — Approve the payout provider or bank operating model.
- [ ] **B08-02** — Implement external payout adapter interfaces.
- [ ] **B08-03** — Bind payout instructions to the verified bank-account revision.
- [ ] **B08-04** — Complete independently authorized payout execution.
- [ ] **B08-05** — Implement durable payout idempotency and external references.
- [ ] **B08-06** — Implement authenticated provider status updates.
- [ ] **B08-07** — Handle payout timeout and unknown results without duplicate payment.
- [ ] **B08-08** — Implement verified payout completion.
- [ ] **B08-09** — Implement failed and rejected payout recovery.
- [ ] **B08-10** — Implement approved cancellation and hold release.
- [ ] **B08-11** — Implement payout fee handling under approved policy.
- [ ] **B08-12** — Implement external payment reconciliation.
- [ ] **B08-13** — Complete investor withdrawal status presentation.
- [ ] **B08-14** — Provide verified external payout receipts.
- [ ] **B08-15** — Complete financial approval audit history.
- [ ] **B08-16** — Verify independent payout release controls.

**Audit coverage:** GAP-057–059, DEP-09.

---

## Batch 09 — Equity Investor, Treasury and Reserve Fund

**Objective:** Complete the additional Equity Investor capabilities under approved financial and governance rules.

**Proposed branch:** `feat/investor-equity-treasury`

### Equity functionality

- [ ] **B09-01** — Reconcile Equity Investor eligibility with shareholder classification rules.
- [ ] **B09-02** — Implement approved Equity Investor activation and agreement workflow.
- [ ] **B09-03** — Implement complete equity dashboard.
- [ ] **B09-04** — Implement authoritative equity capital balances.
- [ ] **B09-05** — Implement approved capital valuation and ownership calculation.
- [ ] **B09-06** — Implement additional equity capital contribution.
- [ ] **B09-07** — Implement approved equity withdrawal or capital adjustment workflow.
- [ ] **B09-08** — Implement equity agreements and certificates.
- [ ] **B09-09** — Implement equity capital and profit account statements.

### Treasury and profit distribution

- [ ] **B09-10** — Implement Treasury financial overview.
- [ ] **B09-11** — Implement Treasury-funded investment listing and details.
- [ ] **B09-12** — Implement authoritative Treasury capital exposure and balance reporting.
- [ ] **B09-13** — Implement approved Treasury profit calculation.
- [ ] **B09-14** — Implement approved distributable profit determination.
- [ ] **B09-15** — Implement individual equity profit allocation rules.
- [ ] **B09-16** — Implement versioned profit-distribution proposals.
- [ ] **B09-17** — Implement independently approved distribution execution.
- [ ] **B09-18** — Implement exact-cent rounding and remainder treatment under approved rules.
- [ ] **B09-19** — Implement Reserve Fund allocation and reconciliation.
- [ ] **B09-20** — Implement distribution history and receipts.
- [ ] **B09-21** — Verify investor-specific access restrictions.
- [ ] **B09-22** — Reconcile Treasury, Reserve, equity and wallet accounts.

The existing server-authorized equity access and own posted distribution views should be retained. The app must never calculate or fabricate a shareholder's financial entitlement from incomplete data.

**Audit coverage:** GAP-068–079.

**Critical dependency:** Approved equity valuation, allocation, contribution, withdrawal, profit-sharing and Reserve Fund policies.

---

## Batch 10 — Notifications, documents and financial statements

**Objective:** Complete investor communications, financial reporting and access to supporting documents.

**Proposed branch:** `feat/investor-communications-statements`

### Notification management

- [ ] **B10-01** — Establish the approved notification event catalogue.
- [ ] **B10-02** — Implement approved event-specific notification templates.
- [ ] **B10-03** — Complete event producer coverage across supported workflows.
- [ ] **B10-04** — Display authorized notification content instead of generic notices.
- [ ] **B10-05** — Implement Firebase Cloud Messaging integration.
- [ ] **B10-06** — Implement device token registration and removal.
- [ ] **B10-07** — Implement approved email notification provider integration.
- [ ] **B10-08** — Implement notification channel preferences.
- [ ] **B10-09** — Implement secure, allowlisted notification deep links.
- [ ] **B10-10** — Complete delivery retries, idempotency and failure recovery.
- [ ] **B10-11** — Improve read-state synchronization across devices and paginated inbox pages.
- [ ] **B10-12** — Configure restricted notification worker deployment and supervision.
- [ ] **B10-13** — Implement notification delivery monitoring.
- [ ] **B10-14** — Prevent disclosure of sensitive information through notification previews.

### Proposed notification catalogue

| Module | Events |
|---|---|
| Authentication | Security-related account changes, session revocation |
| KYC | Submitted, returned, approved, rejected, expiring |
| Bank accounts | Submitted, verified, returned, rejected |
| Payments | Requested, pending, confirmed, failed, refunded |
| Investments | Confirmed participation, approved changes, cancellation |
| Shipments | Milestone completion, delays, revised schedules |
| Settlement | Posted settlement, capital return, profit/loss |
| Withdrawals | Requested, approved, processed, failed |
| Equity | Approved equity activation, posted distribution |
| Compliance | Restrictions, required actions, document renewal |

Event recipients, permitted information, delivery channels and mandatory notification rules must be approved.

### Documents and statements

- [ ] **B10-15** — Implement date-range wallet statements.
- [ ] **B10-16** — Implement transaction details with authoritative journal references.
- [ ] **B10-17** — Implement transaction receipt generation.
- [ ] **B10-18** — Implement PDF statement generation.
- [ ] **B10-19** — Implement CSV statement export.
- [ ] **B10-20** — Implement downloadable investment agreements.
- [ ] **B10-21** — Implement settlement statements and receipts.
- [ ] **B10-22** — Implement approved equity and Treasury statements.
- [ ] **B10-23** — Implement secure document download authorization.
- [ ] **B10-24** — Verify document versioning and historical document access.
- [ ] **B10-25** — Verify exports against authoritative backend totals.

### Proposed statement content

Illustrative synthetic USD statement: opening $1,000; deposit +$2,000; contribution −$1,500; settlement +$750; withdrawal −$700; closing $1,550. Actual statements must include dates, opening and closing balances, applicable holds, journal references and verifiable statement identity.

**Audit coverage:** DEF-12, GAP-027, GAP-036–037, GAP-049–051, GAP-060–067, GAP-077–078.

---

## Batch 11 — Demo Investor experience

**Removed by owner decision (2026-12-15):** the Investor Demo app is no longer needed and was deleted from the repo in PR #163, together with its CI workflow. B11-01–14 and G07 Demo no longer apply. The plan below is kept for the record. **Current decision (amended POL-16):** Demo mode lives inside the Investor app, starts after sign-in and resets only by its button; only the separate demo package stays removed.

**Objective:** Deliver a complete demonstration experience without creating any pathway between simulated and real financial activity.

**Proposed branch:** `feat/investor-demo-completion`

- [x] **B11-01** — Reconcile the unified-app product requirement with the isolated demo implementation. The demo is inside the Investor app; the separate package is removed.
- [x] **B11-02** — Provide an approved demo entry point from the Investor experience. Authenticated first-use Home invitation and Profile switch; candidate implementation, exact-HEAD acceptance pending.
- [x] **B11-03** — Implement the approved demo issuance and access policy. No account is issued; POL-16.
- [ ] **B11-04** — Complete simulated registration and KYC journeys. Excluded by owner decision 2026-12-16: the demo investor is already verified.
- [x] **B11-05** — Complete simulated bank accounts and deposits. lib/demo.
- [x] **B11-06** — Complete simulated investment participation. lib/demo.
- [x] **B11-07** — Complete simulated shipment progress and settlement. lib/demo.
- [x] **B11-08** — Complete simulated withdrawals. lib/demo.
- [x] **B11-09** — Complete simulated equity and Treasury functionality. lib/demo; equity is read-only, as in v1.
- [x] **B11-10** — Complete simulated notifications and statements. lib/demo.
- [x] **B11-11** — Implement approved demo expiry and reset behavior. Reset by button; no expiry.
- [ ] **B11-12** — Implement native demo distribution if required.
- [ ] **B11-13** — Verify production-screen feature parity.
- [ ] **B11-14** — Verify hosted-origin network and storage isolation.

Authenticated Investor → Regular/Equity (real identity, production API, authorized backend and ledger) or Demo Mode (isolated runtime, synthetic records and virtual balance). Strict financial isolation.

### Acceptance criteria

Demo identities, balances and records must not be accepted by production financial APIs. Simulated transactions must never produce actual payment requests, withdrawals, shipment contributions or journal entries.

**Audit coverage:** GAP-080–085.

---

## Batch 12 — UI/UX, localization, accessibility and performance

**Objective:** Complete the presentation layer and ensure a consistent user experience across mobile, tablet and desktop.

**Proposed branch:** `feat/investor-experience-completion`

### Screen inventory reconciliation

Every one of the 71 logical screens from the original requirements should be mapped to an actual route, page, dialog, tab or implemented workflow.

| Module | Logical screens to reconcile |
|---|---:|
| Authentication | 6 |
| Registration and KYC | 12 |
| Dashboard | 7 |
| Opportunities and shipments | 15 |
| Portfolio and investments | 8 |
| Wallet and financial transactions | 11 |
| Equity and Treasury | 12 |
| **Total** | **71** |

A logical screen does not necessarily require an independent Flutter route. Existing shared pages and dialogs should be reused.

### UI and architecture tasks

- [ ] **B12-01** — Audit all screens against the current navigation specification.
- [ ] **B12-02** — Identify missing functionality within existing routes.
- [ ] **B12-03** — Establish consistent page layouts and responsive navigation.
- [ ] **B12-04** — Complete desktop navigation and content sizing.
- [ ] **B12-05** — Complete tablet layouts.
- [ ] **B12-06** — Validate compact mobile layouts and safe areas.
- [ ] **B12-07** — Standardize loading, empty, error and retry states.
- [ ] **B12-08** — Standardize financial transaction review and confirmation dialogs.
- [ ] **B12-09** — Standardize support reference display.
- [ ] **B12-10** — Consolidate reusable components into the existing `shehnat_ui` package.
- [ ] **B12-11** — Reconcile feature architecture with existing BLoC and Cubit patterns.
- [ ] **B12-12** — Verify lifecycle disposal of controllers, subscriptions and feature scopes.

### Accessibility and localization

- [ ] **B12-13** — Complete screen-reader semantics.
- [ ] **B12-14** — Complete keyboard navigation and focus order.
- [ ] **B12-15** — Validate text scaling and accessibility contrast.
- [ ] **B12-16** — Validate touch-target sizes and accessible financial forms.
- [ ] **B12-17** — Extract remaining hardcoded user-facing strings.
- [ ] **B12-18** — Establish locale-aware date, time and number presentation.
- [ ] **B12-19** — Implement approved translated content, including Arabic if required.
- [ ] **B12-20** — Complete RTL layout and translated legal/financial content review.
- [ ] **B12-21** — Implement visual regression and screenshot acceptance tests.

### Performance and stability

- [ ] **B12-22** — Establish approved performance targets.
- [ ] **B12-23** — Measure cold and warm application startup.
- [ ] **B12-24** — Measure API latency under representative investor workloads.
- [ ] **B12-25** — Optimize account-wide portfolio summaries and fingerprints if necessary.
- [ ] **B12-26** — Validate wallet net-journal behavior against supported ledger data shapes.
- [ ] **B12-27** — Verify pagination during concurrent data changes.
- [ ] **B12-28** — Review caching and memory consumption.
- [ ] **B12-29** — Verify slow-network, offline and interrupted-request handling.
- [ ] **B12-30** — Verify repeated navigation and long-running session stability.
- [ ] **B12-31** — Review web artifact size and application loading performance.
- [ ] **B12-32** — Complete physical-device and browser compatibility testing.

**Audit coverage:** DEF-08–10, DEF-15, GAP-086–094.

---

# Phase B — Release Acceptance

## Batch 13 — Consolidated engineering verification

**Objective:** Verify the complete integrated codebase before staging deployment.

**Proposed branch, if corrections are required:** `integration/investor-release`

This is an acceptance phase rather than another feature implementation phase.

| Area | Required verification |
|---|---|
| Flutter | Static analysis, unit tests, widget tests and integration tests |
| Web | Release compilation, routing, reload, deep links and real browser journeys |
| Android | Release build, signing enforcement and native configuration |
| iOS | Release build, provisioning and authentication callback configuration |
| Backend | Unit, API, integration and restricted-runtime tests |
| Database | PostgreSQL 17/18, fresh migration, historical upgrade and restore |
| API contracts | Exact generated declarations, reproducibility and mandatory drift verification |
| Financial integrity | Ledger balances, exact-cent allocation, replay and concurrency |
| Security | Authorization, isolation, token validation, document access and dependency review |
| Browser command locking | Concurrent financial submissions, stale tabs and uncertain-result recovery |
| Cross-module integration | Investor, Admin, Deal Broker and Backend workflows |
| Performance | Approved workloads, latency targets and resource usage |
| Operational readiness | Worker supervision, alerting, retries and failure recovery |

### Browser acceptance policy

Preserve the authorized browser batching strategy:

- Individual PRs may merge after applicable non-browser engineering acceptance under the existing policy.
- Run the complete consolidated browser suite after every ten merged PRs, or manually earlier when required.
- Deferred, skipped or cancelled browser jobs are not successful acceptance.
- Before staging deployment, run and pass mandatory browser acceptance against the exact main revision.
- Preserve the previously identified Chrome financial command-locking failures as regression scenarios.

Refresh the deferred merge count from actual jobs before making integration decisions. See [browser acceptance evidence](docs/RELEASE_ACCEPTANCE.md#browser-acceptance) for the last verified count.

### Acceptance outcome

Every mandatory test must pass. Any failures must be investigated at the actual root cause rather than addressed by deleting assertions, broadening privileges or disabling security controls.

**Audit coverage:** DEF-07, DEF-14, DEP-01, DEP-04, DEP-09, DEP-16.

---

## Batch 14 — Staging deployment and User Acceptance Testing

**Objective:** Verify the actual integrated application against a controlled staging environment.

**Target environment:** Existing SHEHNAT staging infrastructure.

A restricted staging release can be undertaken earlier for completed vertical slices, provided the exact-revision deployment gate is satisfied and incomplete or unauthorized capabilities remain disabled.

### Environment preparation

- [ ] **B14-01** — Verify exact main revision and applicable acceptance evidence.
- [ ] **B14-02** — Obtain the actual staging database applied-migration inventory.
- [ ] **B14-03** — Compare migration identities, dependencies and checksums.
- [ ] **B14-04** — Prepare the authorized migration upgrade procedure.
- [ ] **B14-05** — Verify database backups and tested restore procedures.
- [ ] **B14-06** — Verify restricted API and worker identities.
- [ ] **B14-07** — Verify Firebase staging configuration.
- [ ] **B14-08** — Verify encryption keys, document storage and scanning configuration.
- [ ] **B14-09** — Verify approved payment and payout sandbox configuration.
- [ ] **B14-10** — Verify staging HTTPS, reverse proxy and API routing.
- [ ] **B14-11** — Deploy the exact accepted revision following explicit authorization.
- [ ] **B14-12** — Record deployed revision, artifact identities and migration evidence.
- [ ] **B14-13** — Run post-deployment security and health verification.

### End-to-end UAT scenarios

- [ ] **UAT-01 — New investor registration:** Correct identity and no duplicate account
- [ ] **UAT-02 — KYC submission:** Valid information, documents and consent
- [ ] **UAT-03 — KYC return and correction:** Existing application safely resubmitted
- [ ] **UAT-04 — KYC approval and rejection:** Server-enforced access transition
- [ ] **UAT-05 — Bank account verification:** Correct beneficiary and restricted data access
- [ ] **UAT-06 — Successful sandbox deposit:** Exactly one verified ledger credit
- [ ] **UAT-07 — Failed or duplicate deposit:** No unauthorized credit
- [ ] **UAT-08 — Investment discovery:** Only approved investor-visible information
- [ ] **UAT-09 — Successful test participation:** Correct reviewed terms and journal
- [ ] **UAT-10 — Concurrent investments:** No oversubscription or duplicate debit
- [ ] **UAT-11 — Shipment milestone updates:** Correct investor-visible progress
- [ ] **UAT-12 — Approved test settlement:** Exact capital and profit/loss reconciliation
- [ ] **UAT-13 — Loss and cancellation:** Approved disposition and reconciled journals
- [ ] **UAT-14 — Withdrawal request:** Correct verified beneficiary and internal hold
- [ ] **UAT-15 — Sandbox payout:** Verified external status and correct journal
- [ ] **UAT-16 — Failed payout:** No duplicate payment or unauthorized hold release
- [ ] **UAT-17 — Equity eligibility:** Authorized access only
- [ ] **UAT-18 — Equity distribution:** Exact approved allocation, when applicable
- [ ] **UAT-19 — Notifications:** Correct recipient, event and delivery
- [ ] **UAT-20 — Financial statements:** Match authoritative records
- [ ] **UAT-21 — Session revocation:** No stale unauthorized data or commands
- [ ] **UAT-22 — Cross-account isolation:** No access to another investor's information
- [ ] **UAT-23 — Demo isolation:** No production financial effects
- [ ] **UAT-24 — Native device acceptance:** Authentication, navigation and recovery
- [ ] **UAT-25 — Backup and recovery:** Verified restore and post-restore integrity

Financial scenarios must use approved disposable fixtures or authorized sandbox operations. Live funds must not be used as a substitute for testing.

**Audit coverage:** DEP-03–09, DEP-11, DEP-15, DEP-19.

---

## Batch 15 — Production deployment and mobile distribution

**Objective:** Deliver a repeatable, secure and explicitly authorized release process.

**Proposed branch:** `feat/investor-production-release`

### Production infrastructure

Web / Android / iOS → HTTPS reverse proxy → restricted backend API → PostgreSQL ledger/domain data and restricted outbox/background workers → approved identity, scanning, payment, payout and notification services. Cross-cutting controls: secrets, audit, monitoring, backup, recovery and release authorization.

This is a proposed logical production architecture, not a requirement to introduce new cloud providers or replace the existing deployment stack.

### Production deployment tasks

- [ ] **B15-01** — Define and approve production hosting and environment configuration.
- [ ] **B15-02** — Implement protected production deployment workflow.
- [ ] **B15-03** — Establish explicit deployment authorization controls.
- [ ] **B15-04** — Implement verified artifact identity and provenance.
- [ ] **B15-05** — Establish secure production secrets management.
- [ ] **B15-06** — Complete database backup and point-in-time recovery strategy where supported.
- [ ] **B15-07** — Verify migration upgrade and compatible rollback procedures.
- [ ] **B15-08** — Implement production health checks and monitoring.
- [ ] **B15-09** — Implement queue, worker and financial reconciliation alerts.
- [ ] **B15-10** — Complete vulnerability review and dependency evidence acceptance.
- [ ] **B15-11** — Establish incident response and support procedures.
- [ ] **B15-12** — Complete operational runbooks.
- [ ] **B15-13** — Verify production legal and privacy document publication.
- [ ] **B15-14** — Obtain authorized production release approval.

### Android release

- [ ] **B15-15** — Finalize Android package identity.
- [ ] **B15-16** — Configure protected release signing keys.
- [ ] **B15-17** — Configure production Firebase identity and signing fingerprints.
- [ ] **B15-18** — Generate and verify the release Android App Bundle.
- [ ] **B15-19** — Complete approved device and Android version compatibility matrix.
- [ ] **B15-20** — Complete Google Play listing, privacy and applicable financial declarations.
- [ ] **B15-21** — Complete internal and closed testing as required.
- [ ] **B15-22** — Submit the approved application for store review.

### iOS release

- [ ] **B15-23** — Finalize iOS bundle identity.
- [ ] **B15-24** — Configure distribution certificates and provisioning profiles.
- [ ] **B15-25** — Configure production Firebase options and authentication callbacks.
- [ ] **B15-26** — Generate and verify the signed distribution artifact.
- [ ] **B15-27** — Complete device and iOS version compatibility matrix.
- [ ] **B15-28** — Complete App Store privacy and applicable financial declarations.
- [ ] **B15-29** — Complete TestFlight acceptance.
- [ ] **B15-30** — Submit the approved application for App Store review.

Store policies and jurisdiction-specific legal requirements should be verified against current authoritative sources during execution.

**Audit coverage:** DEF-05–06, DEP-10–20.

---

# Phase C — Management and Execution

## 16. Business decisions required before financial implementation

The following decisions must be resolved separately from coding. Engineering work that does not depend on these decisions should continue in parallel.

- [ ] **POL-01 — Authentication methods:** Google-only launch or additional email, phone, OTP, PIN and biometric methods.
- [ ] **POL-02 — KYC policy:** Country eligibility, mandatory documents, expiry, renewal and suitability checks.
- [ ] **POL-03 — Legal agreements:** Approved terms, investor agreements, risk disclosures and digital acceptance.
- [ ] **POL-04 — Deposit provider:** Payment gateway, bank transfer or an approved combination.
- [ ] **POL-05 — Deposit financial policy:** Fees, limits, finality, refunds, chargebacks and unmatched payments.
- [ ] **POL-06 — Bank verification:** Beneficiary verification method, supporting evidence and independent approval.
- [ ] **POL-07 — Withdrawal policy:** Limits, fees, approval authority, cancellation and processing rules.
- [ ] **POL-08 — Payout provider:** Approved external payout mechanism and reconciliation procedure.
- [ ] **POL-09 — Settlement rules:** Final approved capital, profit, loss, charges and distribution accounting.
- [ ] **POL-10 — Loss and recovery:** Resale, insurance, salvage, write-off and late recovery treatment.
- [ ] **POL-11 — Equity valuation:** Capital valuation, contribution changes and ownership calculation.
- [ ] **POL-12 — Treasury profit distribution:** Allocation among Equity Investors, calculation periods and rounding.
- [ ] **POL-13 — Reserve Fund:** Allocation, permitted use, release and accounting policy.
- [ ] **POL-14 — Financial and Sharia approval:** Applicable approvals and release conditions for financial execution.
- [ ] **POL-15 — Notifications:** Mandatory events, recipients, approved content and channels.
- [x] **POL-16 — Demo policy:** Authenticated Demo Mode; first-use Home invitation and Profile switch; pretend money; reset by button only; phone and web ([decision record](../../docs/production/OWNER_DECISIONS_20261216.md)).
- [ ] **POL-17 — Launch markets and languages:** Supported countries, languages and required compliance checks.
- [ ] **POL-18 — Production release scope:** Mandatory features and explicitly approved exclusions.

Previously approved decisions should be recovered from existing project specifications and recorded approval evidence. Do not reopen them unnecessarily or invent replacement policies.

## 17. Implementation dependencies and parallel workstreams

The development should be organized into five coordinated workstreams.

- A — Investor core: 01 Foundation, 02 Authentication, 03 KYC, 04 Bank accounts.
- B — Financial transactions: 05 Deposits, 06 Participation, 07 Settlement, 08 Payouts.
- C — Equity and Treasury: 09 Equity, Treasury and Reserve.
- D — User experience: 10 Communications, 11 Demo, 12 UI/UX.
- E — Release engineering: 13 Verification, 14 Staging UAT, 15 Production.

Check actual dependencies before implementation or merge.

Workstreams A, D and release infrastructure preparation can begin immediately. Financial adapter foundations and read-only reporting can also proceed where the existing requirements are sufficient. Policy-dependent execution must remain blocked until approval.

## 18. GitHub branch management strategy

Create new focused feature branches from the latest verified main. Do not merge old retained branches wholesale or overwrite already accepted functionality.

| Branch | Purpose |
|---|---|
| `main` | Accepted integration baseline |
| `feat/investor-release-foundation` | Configuration and tracker reconciliation |
| `feat/investor-authentication-completion` | Authentication |
| `feat/investor-kyc-completion` | Registration and KYC |
| `feat/investor-bank-accounts` | Bank management |
| `feat/investor-payment-integration` | Wallet funding |
| `feat/investor-opportunities-completion` | Dashboard and participation |
| `feat/investor-settlement-completion` | Settlement and portfolio |
| `feat/investor-payout-completion` | External withdrawals |
| `feat/investor-equity-treasury` | Equity functionality |
| `feat/investor-communications-statements` | Notifications and statements |
| `feat/investor-demo-completion` | Demo experience |
| `feat/investor-experience-completion` | UI and UX |
| `feat/investor-production-release` | Release infrastructure |
| `integration/investor-release` | Integrated acceptance corrections, if needed |

These are proposed names. Existing branches containing reusable functionality should be inspected before creating duplicates.

### Mandatory development rules

1. Inspect existing implementation and retained branches before writing new code.
2. Reuse verified code and regression tests.
3. Synchronize each integration candidate with the latest main.
4. Coordinate database migration reservations across all concurrent workstreams.
5. Never renumber a migration verified as applied.
6. Regenerate exact API declarations when contracts change.
7. Preserve existing restricted-runtime capabilities and actor authorization.
8. Preserve the 25 outstanding backend residual requirements.
9. Do not use `[skip ci]`.
10. Avoid unnecessary commits, duplicate CI reruns and unrelated changes.
11. Merge only after applicable engineering acceptance.
12. Do not deploy, apply live migrations or enable financial gates without the corresponding authorization.

## 19. Canonical task management

The [roadmap](TASKS.md), [findings register](docs/FINDINGS_REGISTER.md) and [release acceptance](docs/RELEASE_ACCEPTANCE.md) separate engineering, integration and staging verification. The [runbook](docs/PRODUCTION_RUNBOOK.md) owns release configuration. The 71 logical-screen matrix and detailed acceptance execution remain scheduled in Batches 12–15. The existing product specifications and this plan retain those requirements.

### Task record structure

Each audit entry should contain the following information:

| Field | Description |
|---|---|
| ID | Original DEF, GAP or DEP identifier |
| Requirement | Exact problem or missing functionality |
| Priority | P0, P1 or P2 |
| Batch | Responsible implementation workstream |
| Dependencies | Required features, backend contracts and policies |
| Implementation | Actual code or configuration changes |
| Test evidence | Exact test results and applicable workflow IDs |
| Integration | Branch, PR and merge commit |
| Staging UAT | Scenario and observed result |
| Release status | Accepted, blocked or formally excluded |
| Remaining issues | Explicit unresolved requirements |

### Status lifecycle

Pending → Analyzed → In development → Implemented → Engineering verified → Merged → Staging accepted → Release accepted.

A separate **Blocked** state should identify unresolved policy, external provider, security or environment dependencies. A **Superseded** or **Formally excluded** status must retain the original requirement and supporting decision.

A task must never be marked release-complete simply because its PR was merged.

---

## 20. Coverage of all 134 audit findings

The following traceability matrix ensures that no original audit entry is silently dropped during implementation.

### Code, architecture and documentation findings

| Original findings | Primary resolution |
|---|---|
| DEF-01–04 | Batch 01 — Environment and configuration |
| DEF-05–06 | Batch 15 — Production deployment and native release |
| DEF-07 | Batch 13 — Exact-revision browser acceptance |
| DEF-08–10 | Batches 07, 12 — Financial read correctness and performance |
| DEF-11 | Batch 04 — Bank pagination |
| DEF-12 | Batch 10 — Notification synchronization |
| DEF-13 | Batch 02 — Session security |
| DEF-14 | Batches 06, 13 — Financial browser locking |
| DEF-15 | Batch 12 — Localization |
| DEF-16–20 | Batch 01 — Documentation reconciliation |

### Functional findings

| Original findings | Primary resolution |
|---|---|
| GAP-001–008 | Batch 02 — Authentication |
| GAP-009–018 | Batches 03, 04 — KYC and legal agreements |
| GAP-019–024 | Batch 06 — Dashboard |
| GAP-025–031 | Batch 06 — Opportunities and investment participation |
| GAP-032–039 | Batch 07 — Settlement and portfolio |
| GAP-040–048 | Batch 05 — Payment integration |
| GAP-049–051 | Batch 10 — Wallet statements |
| GAP-052–056 | Batch 04 — Bank verification |
| GAP-057–059 | Batch 08 — Payouts |
| GAP-060–067 | Batch 10 — Notifications |
| GAP-068–079 | Batch 09 — Equity and Treasury |
| GAP-080–085 | Batch 11 — Demo |
| GAP-086–094 | Batch 12 — UI/UX and accessibility |

### Deployment findings

| Original findings | Primary resolution |
|---|---|
| DEP-01 | Batch 13 — Consolidated browser acceptance |
| DEP-02 | Batch 01 — Release configuration |
| DEP-03–05 | Batch 14 — Database and environment verification |
| DEP-06–08 | Batch 14 — Deployment and staging UAT |
| DEP-09 | Batches 05–09, 13–14 — Financial reconciliation |
| DEP-10–12 | Batch 15 — Production infrastructure |
| DEP-13–15 | Batch 15 — Native release and devices |
| DEP-16 | Batches 13, 15 — Security and dependencies |
| DEP-17 | Batches 03, 15 — Legal publication |
| DEP-18 | Batch 15 — Application store release |
| DEP-19 | Batch 14 — Stakeholder acceptance |
| DEP-20 | Batch 15 — Financial activation or formal exclusion |

**Planning coverage:** 20/20 code and architecture findings, 94/94 functional requirements, 20/20 deployment requirements; 134/134 mapped. Planning coverage only, not implementation completion.

---

## 21. Proposed release milestones

These milestones set the order of verification. Every one of them is required.

- [ ] **M1 — Restricted staging candidate:** Authentication, registration, KYC, discovery and existing read-only financial functionality. Gate: Exact-revision browser acceptance; financial execution remains disabled.
- [ ] **M2 — Onboarding complete:** KYC lifecycle, approved legal agreements and verified bank-account management. Gate: Compliance and identity acceptance.
- [ ] **M3 — Financial sandbox complete:** Deposits, investment participation, settlement and payouts using approved test mechanisms. Gate: Full end-to-end financial reconciliation.
- [ ] **M4 — Full product candidate:** Equity, Treasury, notifications, statements, demo and required UI/UX functionality. Gate: Approved scope and policy completeness.
- [ ] **M5 — Production release candidate:** Signed mobile applications, production web artifact and verified infrastructure. Gate: Security review, staging UAT, restore acceptance and release approval.
- [ ] **M6 — Authorized commercial launch:** Only explicitly approved real-money capabilities. Gate: Independent financial activation authorization and operational readiness.

## 22. Final production readiness checklist

### Application
- [ ] All mandatory feature requirements implemented
- [ ] All 71 logical screens reconciled
- [ ] Authentication and KYC accepted
- [ ] Responsive layout and accessibility accepted
- [ ] Approved localization scope completed

### Financial integrity
- [ ] Deposit and payout mechanisms approved
- [ ] Settlement rules and execution accepted
- [ ] Exact ledger reconciliation passed
- [ ] Equity and Reserve rules accepted or formally excluded
- [ ] Independent financial activation approval recorded

### Engineering
- [ ] Applicable CI passed against integrated revision
- [ ] Consolidated real browser suites passed
- [ ] Database migration history verified
- [ ] Exact generated API contracts verified
- [ ] Security and dependency review accepted

### Deployment
- [ ] Staging UAT signed off
- [ ] Backup and restore verified
- [ ] Production monitoring operational
- [ ] Signed Android and iOS artifacts accepted
- [ ] Production deployment explicitly authorized

---

## 23. Iteration dependencies

Keep [PR #94](https://github.com/shabibmr/shehnat/pull/94) separate from Batch 01. Its candidate covers shared design components and ledger presentation for INV-17 and related core reads. Recheck merge and exact-head CI status when synchronizing. The [root tracker](../../TASKS.md) retains all 25 backend residuals.

Batch 02 can continue existing Firebase/session verification once the foundation is accepted. POL-01 still governs launch authentication methods. Batch 03 can verify existing KYC and legal contracts while jurisdiction-specific rules and approved agreements are recovered. Provider-dependent work in Batches 04–05 requires the corresponding POL-04–06 decisions. Existing safeguards, staging acceptance and deployment authorization continue to apply.

## 24. Overall completion target

| Deliverable | Target |
|---|---:|
| Original audit entries addressed or formally dispositioned | 134/134 |
| Investor parent tasks reconciled | 18/18 |
| Logical screen requirements reconciled | 71/71 |
| Business decision groups reviewed | 18/18 |
| Proposed core UAT scenarios accepted | 25/25 |
| Supported application platforms accepted | 3/3 |
| Mandatory engineering checks passed | 100% |
| Unresolved critical release blockers | 0 |
| Unauthorized financial capabilities enabled | 0 |

**The key objective is to complete the actual business functionality, not simply increase the number of screens, commits, merged PRs or passing tests.**

The highest development priority should be the complete commercial journey: verified onboarding, bank accounts, deposits, investments, settlements and withdrawals.

Planning source: preceding Investor App deployment readiness audit and comprehensive completion plan dated 12 December 2026. Branch names, priorities and proposed workflows are subject to verification against existing requirements. This tracking issue does not authorize deployment, live migrations or financial activation.

### Reconciliation at 90b5357a

The 15 batches retain all Issue #93 numbered requirements. B06-05 lacks an authorized expected settlement schedule. B06-06 has the merged #127 wallet preview only. B07-03–06 now cover stale continuation rejection and filtering by listing lifecycle (see PORTFOLIO_BATCH07.md). PRs #116 and #119 supply operational schedule and collection data only. Browser checkpoint #119 run 49044719160 was followed by #120, #123 and #127. Preserve 25 backend residuals and all release gates.

### Issue #93 engineering checkpoint · PRs #128 and #129

#128 merged at 5dbe0e576e2b4209a04f6b5b988e04e7eeb452eb. B07-03–06 gained listing filters and stale-page detection. Active, completed and cancelled describe listings. Posted allocations remain separate. No expected settlement date or terminal settlement flag is authorized.

#129 candidate covers B06-06 for wallet journals, request creation and inbox deliveries. B10-15 covers inclusive UTC posting dates across cursor pages. B10-16 uses the server journal ID, posted time, exact net direction and ledger code. Opening and closing balances, entry-level detail, receipts and authorized exports remain outstanding. No changes to execution rules or staging acceptance.

### Batch 10 · period balance increment

B10-15 extends the #129 date range with an actor-scoped ledger summary and change detection. Tests cover multi-entry journals, empty periods, posted holds, filtered continuation and exact reconciliation. Statement exports, receipt issuance, policy approvals, consolidated browser acceptance and staging UAT remain outstanding. No new migration or posting command.


### Batch 09 — PR #141 scoped engineering closure
B09-09/20 partial: own posted distributions support UTC date filters, distribution/ledger reference search, optional loaded-date sorting, exact matching subtotal and typed English presentation. B09-01/03/10/21 partial on existing server-authorized read scope. B09-02/04–08/11–19/22 remain outstanding; no checklist item closed. IBD-14–21 retained pending authoritative contracts and approved policy reconciliation. EQ-01/04/07/09/12 partial; EQ-02/03/08/11 blocked; EQ-05/06/10 outstanding. No complete period statement, capital, Treasury exposure, Reserve allocation or execution claim. #135 overlaps TASKS.md, equity_pages.dart and investor_strings.dart: preserve both tracker histories, loaded-all subtotal and reference-order disclosure, integrate filter panel instead of duplicate row rendering; retain both sets of typed strings. #135 remains untouched. No financial activation or release acceptance.

### Investor continuation cycle 1 (PR #135)

Manual banking #133 and Admin #134 are merged. B04/B05 matrices carry current scoped overlays; B08-07/13 candidate adds explicit refused-replay reconciliation guidance without discarding saved intent. #129/#130 financial reads retained. Actual prior native failures were dependency retrieval/setup (Maven 429 and CocoaPods trunk source); selected prior draft Web build passed 253 tests, final gates deferred. Fresh CI required. See TASKS.md and findings register for targeted 134-ID reconciliation. Full screen/requirement and backend contract audit remains open. No money gates or migration changes.

### Continuation cycle 2 (PR #135)

Prior 7291a08d validation 254/254 including refused-replay regression. Android Maven HTTP 429 recurred; no native acceptance. Bank form/Cubit safety, receipt and page checks plus manual funding notice candidate; fresh CI pending. See TASKS.md and B04/B05 overlays; all 134 findings and 25 backend residuals retained.

### Continuation cycle 3 (PR #135)

Corrected actual previous analysis lint. Batch bank preflight format validation, rejected-account guidance and withdrawal status/hold explanations using merged 152/154; tests authored. One checkpoint push, no manual CI trigger. All 134 findings and release dependencies retained; fresh acceptance pending.

### Continuation cycle 4 (PR #135)

Prior 23834e08 analysis and 261/261 tests passed; native acceptance unfinished at inspection. Candidate preserves notification read receipts independently from count refresh and invalidates contradictory overlapping immutable wallet journals. Three regression tests authored; fresh acceptance pending. DEF-12 and DEF-10 remain partial; all 134 IDs and backend residuals retained.

### Continuation cycle 5 (PR #135)

Extend retained cycle 4 candidate with strict exact discovery category/country projection and inconsistent-page invalidation (two regressions), reconcile B06/B07 trackers against #119/#128/#129. Preserve independent settlement blockers, all 134 findings and 25 backend residuals. One consolidated branch push only after outstanding verification ends; fresh acceptance required.

**Completed checkpoint evidence — 23834e08:** Native workflow 49171300618 Android job 151262541417 passed actual debug APK and release APK compilation (56.4 MB). Final native gate 151264726630 and Web gate 151263224626 explicitly DEFERRED; iOS skipped. This resolves the earlier Maven retrieval failure for that revision only. Investor analysis and 261/261 tests passed. Cycles 4–5 are grouped for one branch advance after all prior runs completed; five new tests authored, no acceptance claimed on the new HEAD. No manual CI dispatch/rerun.

### Continuation cycle 6 (PR #135)

Prepared portfolio read consistency changes and two regressions without advancing draft branch while prior CI is active. Holding projection and immutable legacy allocation overlap validation use merged contracts. All findings and backend dependencies remain tracked. Fresh engineering acceptance pending.

### Continuation cycle 7 (PR #135)

Extend retained portfolio candidate with wallet and inbox presentation copy extraction and UTC date validation widget regression. English-only release, existing financial semantics and all remaining acceptance requirements unchanged. Fresh CI pending.

### Continuation cycle 8 (PR #135)

Demo B11-05/07/10 partial: fixed bank and milestone review plus exact local-only practice statement; two regression cases authored, no new external capability. Prior b02c29b4 iOS actual unsigned compilation succeeded; Android pending at inspection. Retained portfolio/localization candidate and all acceptance requirements. POL-16 and real hosted-origin isolation open.

**Completed checkpoint evidence — b02c29b4:** Investor job 151265050448 passed strict analysis, 266/266 tests and actual Web compilation. Native workflow 49172086676: Android job 151265034187 built debug and synthetic-signed release APK (56.4 MB); iOS job 151265034146 ran pod install and built unsigned Runner.app (24.8 MB). Both actual native jobs passed. Final Web gate 151265953489 and native gate 151267730532 explicitly DEFERRED under draft policy; not final acceptance. Cycles 6–8 accumulated before one branch advance. Five new regression cases (three Investor, two Demo) authored, fresh exact-head validation and Demo isolation acceptance required. No manual CI dispatch/rerun, no skipped checks counted as passes.

### Continuation cycle 9 (PR #135)

Verified 269/269 Investor tests and Web build; Demo 9/11 (two existing widget traversal failures), Android Maven 429; candidate corrects actual Demo test navigation and maps every one of the 71 logical requirements in [screen reconciliation](docs/LOGICAL_SCREEN_RECONCILIATION.md). No acceptance inferred. All policies, findings, staging and browser gates retained.

### Cycle 10 — native evidence and banking recovery

Exact 46a9ce42 iOS 151268095828 completed successfully, actual unsigned Runner.app 24.8 MB; Android 151268095785 Maven HTTP 429, final native gate 151270647258 failed. Prior analysis/269 tests/Web passed, Demo 9/11; cycle 9 widget viewport corrections retained. Candidate adds pre-upload name validation and a session-local uncertain-submission fence until successful owned-list refresh. No authoritative command outcome inferred, no persistent bank details. One additional test and expanded prior receipt regression. Read-only backend #131 0043416b: preceding 2daace33 PG17/18 273/274, sole known fixture rule-code length failure; bounded name correction and posted correction contention test authored, fresh CI pending. No merged settlement read API. All 134 findings (9/59/20/46), 71 preliminary mapping rows (49/8/14), 18 parent tasks, 15 batches, 25 residuals and 35 dependencies retained. No unrelated changes, deployment, live migration, financial activation or manual CI dispatch.

### Continuation cycle 11 (PR #135)

REG-04/10/11 candidate isolates asynchronous KYC file selection from review and confirmation, preserves validated submission reference/version. One new regression authored; no change to POL-02/03 or approved identity fields. Full 71-screen and 134-finding execution acceptance remains open. Fresh exact-head verification required.

### Continuation cycle 12 (PR #135)

Extend retained KYC candidate with exact loaded-only equity distribution subtotal, count and explicit UUID rather than date pagination. One additional regression authored. No financial policy or full account statement change. All remaining screen, finding and dependency acceptance requirements retained.

### Cycle 13 — consolidated checkpoint

Prior exact 0d2c25ce: strict analysis and 270/270 tests (151272392871), both Demo 11/11 plus Web and static-only browser isolation (151272304861/151272296172); Android 151272407800 passed actual debug and synthetic-signed release APK (56.4 MB), missing-key rejection verified, iOS skipped, final gates 151273191943/151274535985 explicitly deferred. No final acceptance. Retain KYC and equity candidates. WAL-07/10: inspected wallet.ts ORDER BY journal UUID DESC; expose applied direction/kind separately from draft input, all-date scope and reference-not-time ordering; add live-region summary and accessible direction label, correct pagination wording, update existing widget assertions and add one regression. No financial calculations or API changes. #131 c16e4735 read-only: preceding 55126d145 PG17/18 274/274 and ten engineering workflows passed; 18 overlapping scope acquisitions verified, not production throughput; concurrent monetary/zero execution regression authored, fresh CI pending. No merged settlement read API. All 134 findings (9/59/20/46), 71 mapping rows, 18 parents, 15 batches, 25 residuals and 35 dependencies retained. Cycles 11–13 batched for one branch advance only after prior CI completed; three regressions authored, fresh CI required. No deployment, live migrations, activation, manual CI dispatch/rerun or bypass.

### Cycle 14 — actual analyzer fixes and dashboard navigation candidate

Exact 157ab715: Investor 49175191737/job151275003254 failed strict analysis solely on two KYC picker multiline-if brace lints (lines 72/84), tests not executed. Corrected both without changing guards. Demo 49175191756/job151274951826 passed 11 tests, analysis, Web and isolated browser (28 requests). Native 49175191824/job151275036329 built actual debug and synthetic signed release APK (56.4 MB), iOS skipped, draft final gates not passed. B06-04/DASH-04/05: add dashboard links to active/completed holding filters, allowlisted route query, invalid query defaults All; local loaded-only filtering and settlement distinctions preserved. One integration widget regression authored. #131 observed unchanged c16e4735 read-only; no new merged contract. All 134 findings, 71 screens, 18 parents, 15 batches, 25 residuals and 35 dependencies retained. Candidate not yet tested; accumulate before next consolidated push. No deployment, live migration, financial activation, manual CI dispatch or bypass.


### Accelerated A01 — KYC recovery checkpoint

B03-04/09/10/15/21, REG-04/10/11, GAP-018: retain selected evidence after refresh only when its version is unique and its document type still matches; use the fresh server-listed metadata. Unconfirmed uploads require authoritative refresh before retry and clear consent; consent changes require an editable application. Failed refresh preserves an already validated submission acknowledgement without implying approval. Three regression cases authored in test/kyc_bloc_test.dart; fresh exact-head CI required. No policy, backend contract, migration, financial gate or release acceptance change. POL-01/02/03, live provider/scanner, Admin review and staging acceptance remain open. All existing IDs and classifications retained.


### Accelerated A01 — authentication intent isolation

B02-12/13/15/17/19, B03-10, DEF-13/GAP-008, AUTH-03/REG-01: bind queued registration to the exact eligible UI state and identity generation observed on submission; reject stale intent after restore or session change before any registration command. Always clear queued intent on handler exit, including logout/revocation early returns. Coalesce concurrent Google sign-in requests and reject interactive dispatch while logout is pending. Two regression cases authored in test/auth_bloc_test.dart. Prior d4505347 Demo run 49177348540 passed; strict analysis failure already corrected; iOS selected compilation ongoing at inspection. Fresh exact-head acceptance required. No new provider, policy, contract, migration or financial behavior; existing findings classifications and staging gates retained.


A01 revision-bound correction form (B03-09/10/15; REG-02/10/12; GAP-018): same application revision preserves unsaved in-memory edits across refresh; changed application identity/version/status clears obsolete form values and resets dropdown state from the owned server profile. Widget regression authored for same-version and changed-version refresh. No persistent local KYC data, policy or contract change. Exact-head acceptance pending.


A01 authoritative KYC recovery (B03-09/10/15, REG-10/11/12, GAP-018): preserve server newest-first terminal history from migration 043, prefer the single unresolved identity application under migration 041, fail closed on contradictory unresolved/duplicate IDs, and reject reads behind a confirmed submission receipt. A genuinely newer returned revision can resume corrections with fresh consent. Three regressions authored; exact-head execution pending. No new business policy, endpoint, migration or financial activation.


### A01 consolidated integration checkpoint

Exact d4505347: native run 49177348361 iOS job 151281879692 completed successful unsigned compilation; Android skipped; gate 151284350450 explicitly DEFERRED. Investor strict analysis failed (49177348416/job 151281872862; holding_filter.dart super-parameter correction retained); tests skipped. Demo 49177348540 and Deal Broker 49177348393 succeeded. Main 10363c478 advances three commits and 21 paths in manual banking/backend/Admin; no overlap with 59 Investor/Demo paths. Integrate exact main blobs and preserve both parents. ADR 0025 requires own-name transfer proof confirmation, independent approval, and no negative wallet on reversals. No financial activation, migration execution, deployment, or final acceptance. Nine new regressions across retained A01 commits require fresh exact-head CI.


### A01 exact-head engineering evidence — ac39face

Investor run 49178298481/job 151284907099: strict analysis passed, 282/283 tests passed, all nine new A01 auth/KYC regressions individually passed (two auth, seven KYC). The sole failure is participation_test.dart:201 expecting the obsolete wallet pagination notice 'Unable to load older records'; runtime deliberately uses 'Unable to load more records' because reference ordering is not chronological. Correct assertion and additionally check retained posted row, exact cursor on failure/retry and cleared error. No production behavior or financial safeguards changed. Demo 49178298486/job 151284857864 passed; Deal Broker 49178298517 succeeded with non-applicable app builds; Android/iOS on 49178298530 pending at inspection. Full suite/Web and exact-head native verification remain open. Findings classifications unchanged; no skipped checks treated as passes.

A03 iteration 02: B06-03/16/20–22 scoped candidate and prior 257-test Web evidence recorded in [A03 matrix](docs/ACCELERATED_A03.md). Original checklist and policy, browser, staging and backend dependencies remain unchanged.


A03 iteration 03: B06-01–04/11/20–22/25 candidate and prior 260-test evidence in [A03 matrix](docs/ACCELERATED_A03.md). Existing checklist, residuals and release gates unchanged.


A03 iteration 04 candidate: B06-06/08/09/10/12/16 implementation recorded in [A03 matrix](docs/ACCELERATED_A03.md). Broader activity producers and authorized commodity/logistics disclosures remain outstanding.


A03 iteration 05 candidate: B06-22/24/25 durable storage proof before dispatch; preserve existing dependency and release acceptance classifications. See [A03 matrix](docs/ACCELERATED_A03.md).


Sequential completion checkpoint, iteration 09. Exact f93f1a3b36de58eebd11e5a4eb7ca939f6a1c69b: Investor 49185226391/job 151307304375 passed 273/273, strict analysis, lockfile, all 20 A03 tests. Corrected inbox URI and destination screen verified; iOS 49185226398/job 151307262852 built Runner.app 24.8MB; native/Web final policy gates 151309885417/151308040195 explicitly deferred. Deal Broker gate 151307346133 passed inapplicable. B06-06 supported four-source activity feed and navigation engineering complete, broader event producers IBD-29 remain blocked; no scope reduction. B06-02 engineering complete: exact gross/refund/net capital and partial-page labeling, account-wide server summary and contradictory snapshot rejection tested. B06-20 engineering complete: changed approved terms, changed funding capacity and original saved revision regression passed; existing pinned server review enforcement retained. Browser/staging/final integrated release checks remain separate. B06-11 only active task: new candidate consumes existing authorized /listings/:id/funding read, exact required deposit/waiver/Treasury stand-in, independent current projection not actual payments or pinned review, validates identity, exact amounts and minimum <= target. Three B06-11 regressions authored, pending CI. Actual per-source paid allocation breakdown is not exposed by current investor contract (staff reconciliation is restricted); retain that dependency if required. Prior unrelated prepared ab6de87fa6cb76c0e54f73602c5b1dfb72ee4836 preserved as commit object, not integrated out of order; selectively reconcile at B06-25/B06-05/B06-15. No new policy, migration, financial command or approval. Other PRs untouched. Next B06-21 after B06-11 disposition.


Sequential iteration 11. Exact 2cdbaa073fa89e120526f4d22a4f598afd6e1e67 Investor 49186661874/job 151311894337: 276/276 tests, all three B06-11 regressions, strict analysis, lockfile and Web compile passed. B06-11 engineering complete for approved allocation and availability display; actual paid per-source breakdown remains a separate restricted backend dependency. B06-02/20 remain engineering complete. B06-21 only active: fresh authenticated account, party, wallet, listing and durable intent under command lock before creating a new intent; identity, permission, KYC, USD nonnegative exact cents, gate, reviewed terms, live status, minimum and capacity checked. Server transaction retains authority over wallet/party/country restrictions and concurrency (014/066). Withdrawal restriction is not treated as investment restriction; separate holds are not subtracted twice. Same-key recovery preserved. Twelve focused tests authored, unverified. Final exact-head engineering and release acceptance separate. Prior ab6de87fa6cb76c0e54f73602c5b1dfb72ee4836 preserved. No financial policy, gate, API or migration change.


### A03 B06-21 engineering closure

Sequential B06-21 closure: exact implementation HEAD 44302e360639b9c6a029f0ff44d1005f7eb10d35. Investor workflow 49188097374/job 151316565682 passed strict analysis (zero issues), enforced lockfile and 288/288 Flutter tests, including all twelve B06-21 regressions. Native workflow 49188097358/job 151316611453 built unsigned iOS Runner.app 24.8MB at 01:02:20Z; Android skipped by rotation, not an exact-head pass. Draft final gates 151317420456/151319364965 explicitly DEFERRED; Deal Broker gate 151316856762 passed inapplicable. B06-21 engineering complete in original scope: fresh exact balance/minimum/capacity/access/gate and version checks under command lock; server remains authoritative for restrictions and atomic funds, same-key recovery preserved. B06-02/11/20/21 complete (4/25); B06-06 supported scope verified, broader IBD-29 blocked. B06-25 next, not started. All other task dispositions, 134 findings, 18 parents, 71 screens, 25 residuals, final integrated engineering, browser acceptance and staging UAT retained. No financial activation, deployment, merge or live migration. This closure is documentation only; source evidence remains pinned to 44302e36.


### B06-25 sequential implementation

Sequential B06-25 implementation checkpoint. Prior docs-only HEAD 7f44bd5bb7d70117572d811b6aa9846b4aa2c75b Investor 49189440081/job 151320980178 passed strict analysis, 288/288 and actual Web compile. B06-02/11/20/21 remain engineering complete. Only B06-25 active: selectively reused preserved ab6de87f receipt presentation and its focused regression, not its dashboard/operational timeline changes. Receipt displays exact contribution/ledger refs, listing ID and submitted original revision/rule; explicitly distinguishes locally submitted references from separate server legal receipt (B06-18/IBD-28 retained). Recovered request retains its original reviewed version rather than live terms; legacy missing revision clearly shown and portfolio overview opened instead of guessing a holding. Three focused widget tests authored, awaiting CI. Existing immutable server receipt parsing, uncertain outcome, same-key recovery, session fencing and financial gates unchanged. Final integrated/browser/staging acceptance outstanding. No B06-16/22 or other task work.


### A03 B06-25 engineering closure

Sequential B06-25 engineering closure: exact implementation HEAD 6ce96a90dfaf95230c1c78ecbc01d19784f953c5. Investor workflow 49191298164/job 151327007739 passed strict analysis, enforced lockfile, 291/291 Flutter tests and all three receipt regressions. Native 49191298147/job 151327012838 built debug APK and disposable CI-only signed release APK (56.4 MB), including missing signing/config enforcement; iOS skipped by rotation. Draft final gates explicitly DEFERRED (151327780400/151329421660), Deal Broker gate 151327106200 passed inapplicable. B06-02/11/20/21/25 engineering complete (5/25). B06-16 next, not started. B06-18/IBD-28 server-issued legal binding retained; B06-06 broader producers IBD-29 blocked. Owner instruction 14 December: stop Android and iOS builds because of time. Narrow interpretation for PR #139 draft iterations only: continue strict analysis, tests, lockfile and actual Web compilation; native selection deferred until synchronized ready-for-review exact-head final acceptance. No skip CI, no skipped build counted as pass, no changes to other PRs or final/main/release gates. Shared policy modification itself subject to tests and eventual full final acceptance. All findings/residuals/browser/staging/financial safeguards preserved.


### B06-16 sequential implementation

B06-16 sequential checkpoint. Current main 10363c478b0dd785a2b9127741aeb5f219bfac00; A01 PR #135 ded42856c788446510f3ef177a84a0ea74780859 remains independent. Reconciled and selectively reused its exact category/origin/destination predicates and two first/continuation mismatch regressions, preserving A03 shared approved-page parser, amounts/identity/page-size checks and generation/session fences. Existing server search spans listing/category/origin/destination names, fixed live_at DESC,id DESC, bounded offset and limit, no synthetic rows; existing search/combined filters/refresh/stale-response/duplicate continuation coverage retained. Concurrent insertions/removals can still omit rows without a server snapshot or cursor contract: offset plus duplicate detection does not establish snapshot consistency. Retain exact backend dependency; do not invent snapshot or claim complete cross-page consistency. New tests awaiting CI, B06-16 only active. CI policy e31208e7 failed 11/12 tests because added ready-unsynchronized assertion reused an inapplicable Investor-only cumulative path for Deal Broker; corrected test fixture to use applicable cumulative/iteration paths, not gate semantics. Native jobs skipped on failed planner, not accepted as successful Web-only policy. Fresh policy and Web CI required. B06-02/11/20/21/25 complete; B06-22 not started. Preserve all findings, residuals, B06-18/IBD-28, financial gates, browser acceptance and staging UAT.


A03 synchronization: merged latest main e46a855b1f5a92c2bf78a7412cae1ef38c038568 (#140) without discarding either portfolio acceptance or A03 completed checkboxes. B06-16 remains active pending exact synchronized Web CI; backend stable snapshot dependency retained.


### A03 B06-16 engineering closure

B06-16 sequential engineering closure for supported discovery scope: exact synchronized implementation HEAD 02ee40d4f38b8e34392694988e7a58864ceda242, main e46a855b1f5a92c2bf78a7412cae1ef38c038568. Investor 49194931767/job 151338587914 passed strict analysis, 300/300 Flutter tests, first-page filter contradiction and continuation refresh regressions, canonical portfolio prefix/terminal snapshot regressions, actual Web build and artifact identity. Draft final Web gate explicitly DEFERRED; native policy passed and Android/iOS skipped per PR #139 draft policy, not accepted native builds. Deal Broker validation job 151338655579 passed; draft native gate deferred. B06-16 verified client/server existing contract scope complete; stable cross-page concurrent listing discovery remains BLOCKED on backend snapshot/cursor contract with change detection and authoritative ordering. Offset pagination cannot guarantee no omissions under concurrent mutations; this dependency remains explicitly open and must be resolved before full discovery acceptance. No new backend semantics, migration, financial approval or release approval. A01 independence, #140 portfolio reconciliation, all findings/residuals/browser/staging safeguards preserved. B06-22 next, not started. Engineering closure of supported scope only, not closure of remaining backend requirement or final integrated acceptance.


### B06-22 sequential candidate

Closure HEAD 2f61278b passed Investor 49195416913/job 151340216542 strict analysis, 300/300 tests and Web compile. B06-22 only active. Existing verified same-key persistence/read-back, uncertain outcome, original review, session fencing and server replay retained. Found definitive rejection cleanup previously discarded in-memory pending intent even when durable deletion was ineffective or a replacement was present. Cleanup now returns actual remaining durable record after read-back; draft review/amount follow retained record. Two fault regressions authored, pending CI. Current funding.ts provides gated contribution POST replay, no owner read-only outcome endpoint; #131 at 5e2bc573 staff-only sales/overrun outcome route and migration 172 do not satisfy IBD-22. Preserve owner-scoped authoritative outcome discovery dependency, including lost local storage; no invented endpoint or replay bypass. B06-16 snapshot dependency and all release safeguards remain. No subsequent task started.


### A03 B06-22 engineering closure

B06-22 sequential engineering closure (supported durable recovery scope): exact synchronized implementation HEAD e7be4378eb6524fc781499a964b1593dfb02de49, main e46a855b1f5a92c2bf78a7412cae1ef38c038568. Investor 49195960735/job 151341961890 passed strict analysis (zero issues), 302/302 Flutter tests, both definitive rejection ineffective-delete regressions (retained original and replacement intent), and actual Web compilation. Draft final Web gate 151342995018 explicitly DEFERRED. Native workflow 49195960726 policy passed, Android/iOS skipped, gate 151341928183 explicitly DEFERRED. Deal Broker 49195960712/job 151342043025 passed strict analysis, 161/161 and Web build, native gate 151343010404 explicitly DEFERRED. Supported persistence, read-back, same-key recovery, original review, uncertain outcome, session fences and cleanup reconciliation engineering verified. IBD-22 remains BLOCKED: owner-scoped authoritative contribution outcome discovery, including lost local storage, not exposed by current gated contribution POST replay or staff-only sales/overrun outcome contract. No new endpoint, gate bypass or claim of full outcome recovery. B06-16 stable snapshot dependency remains open. B06-02/11/16/20/21/22/25 supported engineering scopes complete (7/25); final integrated engineering, browser/staging and blocked requirements separately retained. B06-23 next, not started. A01 independence, PR #140, all findings/residuals and financial safeguards preserved; no merge/deployment/live migration/financial activation.


### A03 B06-23 engineering disposition — browser blocked

B06-23 supported engineering disposition: exact synchronized implementation HEAD 98e349f2014b002c655d4d244a900cdd2feada9f, main de7e4a5f5d3b4db04c23413bf33d9fd214f55728. Investor 49197426845/job 151346831277 passed strict analysis (zero issues), 307/307 ordinary Flutter tests and actual Web compilation. Web final gate 151347896358 explicitly DEFERRED. Native policy passed, Android/iOS skipped; gate 151346730063 explicitly DEFERRED. Deal Broker 49197426897/job 151346953382 passed strict analysis, 161/161 and actual Web build. New participation-level Chrome contention/replay regression authored and statically analyzed, but not executed: existing production-investor workflow runs Chrome only on workflow_dispatch or per_pr browser mode; current consolidated deferral applies. No dispatch capability in connected tools. B06-23 test-authoring/static engineering scope closed; actual focused Chrome regression and mandatory consolidated browser acceptance explicitly BLOCKED pending real execution. Keep canonical B06-23 checkbox open, do not count as fully engineering complete or claim browser pass. Seven supported engineering scopes remain complete; B06-23 disposed as blocked, B06-24 next, not started. Retain IBD-22, B06-16 snapshot dependency, DEF-14, DEP-01, all findings, residuals, original branches, equity/portfolio main changes, A01 independence, financial safeguards, final integrated acceptance and staging UAT. No production command changes, deployment, merge, live migration or gate activation.


### B06-24 engineering closure — 2026-12-14

B06-24 engineering closure: exact implementation HEAD bc316c3ab9c39d4fbd3de5376b52b60ba40c0554 on main de7e4a5f. PG18 run 49199216441/job 151352519116 and backend run 49199216520/job 151352519221 each passed 246/246, zero skips/failures, including restricted Shareholder waiver HTTP regression with new distinct-key wallet-limited race (20000 cents opening, two 15000 requests, one 200/one 409, 5000 closing, exact balanced wallet/escrow journal and immutable review), existing same-key replay, capacity race, rejection and reconciliation. Database 49199216475 passed all 16 jobs; Investor 49199216431/job 151352684616 passed strict analysis, Flutter tests and Web build. Eight workflows passed; three final policy gates explicitly deferred with exit 1 on draft; native and browser skipped, not accepted. B06-24 engineering complete; eight supported B06 scopes complete (02/11/16/20/21/22/24/25). GAP-031 remains blocked for live acceptance, legal/financial approval and browser; all dependencies, findings, residuals and staging UAT retained. No production command, migration, deployment, merge or financial activation.


### B06-15 engineering closure — 2026-12-14

B06-15 supported engineering closure: exact implementation HEAD d20cb4810a2e73a81ef691273c1edecaf5729e38; Investor 49202093508/job 151361859266 passed strict analysis, 309/309 tests, both operational plan regressions, both existing historical holding schedule regressions and actual Web compilation. PG18 49202093608/job 151361806981 and backend 49202093476/job 151361805739 passed 251/251 each, zero failures/skips; database 49202093424 passed 16/16 jobs. Eight workflows successful, three final draft gates explicitly deferred (151362978921, 151361856792, 151363052624). Current authorized operational projection separate from approved review; historical revision binding preserved; no invented dates/milestones. IBD-11 investor settlement schedule and any additional approved projection requirements retained; no finding closed, GAP-030 classification preserved. Nine supported scopes complete (02/11/15/16/20/21/22/24/25). Native, consolidated browser, staging UAT and final integrated acceptance outstanding. No financial activation, deployment, live migration or merge. No next task started.


### B06-09 supported-scope disposition — 2026-12-14

B06-09 supported-scope engineering disposition: synchronized implementation HEAD 12a19de8584c722763e3b0efc5191a538a7146aa, main 67b95b1614e17571d1515af1156a52a76ef47afa. Investor 49205267979/job 151372066625 passed strict analysis, enforced lockfile, 338/338 Flutter tests including both commodity regressions and merged A02 banking/funding/withdrawal regressions; actual Web build passed. Deal Broker 49205267919/job 151372186225 passed 161/161, analysis and actual Web build. PG18 49205267886/job 151371964918 and backend 49205268010/job 151371964795 each passed 251/251, zero failures/skips; database 49205267928 passed 16/16. Eight workflows succeeded; three final draft gates explicitly deferred (151373221554, 151373149299, 151372025021). Authorized category display and explicit unavailable commodity disclosure verified; no financial command on viewing. Full B06-09 remains PARTIAL/BLOCKED on approved revision-bound Investor shipment item description, exact quantity and unit projection. Preserve unchecked canonical B06-09 requirement, GAP-028 partial, SHP-04 dependency, all 134 findings and 25 backend residuals. Nine previously completed task scopes remain counted; B06-09 verified subset is not an additional full task closure. Native, consolidated browser, staging UAT and final integrated acceptance outstanding. No deployment, financial activation, live migration or PR merge. No next task started.


### B06-10 supported-scope disposition — 2026-12-14

B06-10 supported-scope engineering disposition: implementation HEAD 619db68896cde43d3a195de3eec436f66f5e836a, main 67b95b1614e17571d1515af1156a52a76ef47afa. Investor 49206590928/job 151376422241 passed strict analysis, 339/339 tests including approved countries vs unavailable logistics regression (restricted fixture fields excluded and no financial command), actual Web build. Deal Broker 49206590899/job 151376568930 passed 161/161, analysis and actual Web build. PG18 49206590925/job 151376291809 and backend 49206590904/job 151376290807 passed 251/251 each, zero failures/skips; database 49206590897 passed 16/16. Eight workflows succeeded; three final draft gates explicitly deferred (151377630477,151377440642,151376543419). Approved country labels and missing logistics disclosure verified; B06-15 current/historical progress retained. Full B06-10 remains PARTIAL/BLOCKED on authorized revision-bound route/freight/transport/container projection; canonical checkbox remains unchecked. Preserve B06-09 checkbox, GAP-028, SHP-04/SHP-07, all 134 findings and 25 backend residuals. Nine completed task scopes remain counted; verified subset not additional full task closure. Native, consolidated browser, staging UAT and final integrated acceptance outstanding. No next task started; no financial activation, deployment, migration or PR merge.


### B06-12 supported-scope disposition — 2026-12-14

B06-12 supported-scope engineering disposition: implementation HEAD 243c07335bb103b6d9ae4dd965c49d25ce5bde61, main 67b95b1614e17571d1515af1156a52a76ef47afa. Investor 49207756527/job 151380098288 passed strict analysis, 340/340 tests including risk/compliance regression distinguishing rule references from unavailable risk and approval evidence, actual Web build. Deal Broker 49207756537/job 151380197202 passed 161/161, strict analysis and actual Web build. PG18 49207756526/job 151380032516 and backend 49207756530/job 151380034509 passed 251/251 each, zero failures/skips; database 49207756559 passed 16/16. Eight workflows succeeded; three draft final acceptance gates explicitly deferred (151381465875,151381083113,151380083229). Verified general risk warning versus approved legal disclosure, listing proceeds versus investor payout, unavailable detailed fee/compliance evidence, rule reference versus Sharia approval, unsolicited unverified fixture fields excluded and no financial command. Full B06-12 remains PARTIAL/BLOCKED on approved investment-specific disclosures, fee/risk policy, financial/Sharia approval and revision-bound evidence; canonical checkbox remains unchecked. Preserve POL-03/14, GAP-025/026/028, B06-18/IBD-28, B06-19, B06-09/10 checkboxes, SHP-04/07, all 134 findings and 25 backend residuals. Nine completed task scopes remain counted; verified subset not additional full task closure. Native, consolidated browser, staging UAT and final integrated acceptance outstanding. No next task started; no financial activation, deployment, migration or PR merge.


### B06-13 formal blocker disposition — 2026-12-14

B06-13 formal blocked disposition — source reconciliation at 639740fdda6b290c4561e6a2da5017d31d2616ea. Investor listing detail in production/backend/src/investor-read.ts explicitly excludes counterpart identities, uploaded evidence and other investors; eligible live-listing access and existing contributor access do not grant identity disclosure. Investor API docs and models/records.dart preserve anonymous approved terms. Migration 050 is actor scoped and excludes counterparties. Backend #131 at 0f366caa454b7d45ca4ca294d8affa8028763d3b has no additional authorized counterparty projection; retained ab6de87fa6cb76c0e54f73602c5b1dfb72ee4836 has no counterparty functionality. Existing anonymous shareholder disclosure regressions passed in Investor 49208343330/job 151382082594 (340/340, strict analysis, actual Web build) and PG18 49208343143/job 151381922124 and backend 49208343163/job 151381921999 (251/251 each, zero failures/skips). Deal Broker 49208343116/job 151382085877 passed 161/161, analysis and actual Web build; database 49208343168 passed 16/16. Eight workflows succeeded; three final gates explicitly deferred (151383456934,151383035736,151381992712). B06-13 remains POLICY BLOCKED, full-scope checkbox unchecked, GAP-029 and SHP-05 open pending approved field-level disclosure policy, actor/ownership and revision scope, confidentiality constraints and authorized backend projection. No application code change justified; no new endpoint, identity disclosure, policy or gate. Preserve POL-03/14, GAP-025/026/028, B06-18/IBD-28, B06-19, B06-09/10/12 checkboxes, SHP-04/07, all 134 findings and 25 residuals. Nine completed scopes remain counted, no additional task completion claimed. Native, consolidated browser, staging UAT and final acceptance outstanding. No next task started; no merge, deployment, live migration or financial activation.


### B06-14 formal blocker disposition — 2026-12-14

B06-14 formal blocked disposition — reconciliation at bc97b3b01e9be2d47d828288c30455af8e598eb3. DOCUMENT_SECURITY.md authorizes owner or assigned staff, not cross-party Investor evidence access; migration 052 enforces current assigned listing review, exact linked clean active document, MIME and audit; listing-review.ts verifies private storage bytes, size and hash. Investor-read.ts explicitly excludes uploaded evidence; own KYC/document inventory is not shipment document access. Targeted retained comparisons: opportunities f576b87, shipment collection ea137a4 and investor reconciliation 19ed1f9 have zero ahead commits; secure listing evidence e4d2dd9 supplies staff-only route; integration 0c70666 and continuation 811343f show no Investor shipment document contract in relevant changes; A06 84f4352 supplies owner-only /me/documents metadata inventory, explicitly no download, independently scoped; backend #131 6b8504ae has no authorized shipment document projection. No safe additional application implementation identified in inspected candidates. Exhaustive semantic review of all 167 retained branches not claimed. Investor 49211551227/job 151392271127 passed strict analysis, 340/340 and actual Web build; Deal Broker 49211551242/job 151392374360 passed 161/161, analysis and actual Web build; PG18 49211551320/job 151392200311 and backend 49211551253/job 151392199363 passed 251/251 each, zero failures/skips; database 49211551244 passed 16/16. Eight workflows succeeded; three draft final gates explicitly deferred (151393510515,151393445065,151392268518). B06-14 remains BACKEND/POLICY BLOCKED; canonical checkbox unchecked; GAP-027 remains open, IBD-26, POL-03, SHP-10 and INV-05 retained. Requires approved document types, actor/listing/revision authorization, confidentiality/redaction, clean active immutable version, secure discovery/download, integrity and audit. Preserve all prior dependencies, 134 findings, 25 residuals, original branches, financial safeguards, native deferral, consolidated browser acceptance and staging UAT. Nine completed scopes unchanged. No application code, new endpoint, migration, invented policy, merge, deployment or financial activation. No next task started.


### B06-17 formal blocker disposition — 2026-12-14

B06-17 formal blocked disposition — reconciliation at ba6ef6af42fd59189d57cc42391a4596bcbab4af. Migration 132 reads effective published code/locale documents and accepts exact body digest with actor-scoped idempotent receipt; migration 134 reads own effective consent. SQL 096 uses explicitly synthetic rollback content, not approved policy. Business requirements list legal text by country/language as required. funding.ts and migration 066 bind listing version, financial rule code/revision and risk acknowledgment atomically; participation/submission.dart explicitly distinguishes this from legal document publication/acceptance. Neither general consent nor review receipt establishes applicable investment-specific legal disclosure. Targeted retained comparisons: opportunities f576b87 already ancestor; integration 0c70666 and continuation 811343f no additional investment-specific legal binding identified in relevant changes; A06 84f4352 adds general consent-history timestamp validation independently scoped; backend #131 128207d79b5ff4ce4c818c5081b38c54fb52bb7d no relevant legal/funding changes in comparison. No approved investment-specific publication or mapping recovered in inspected sources; no live publication status or exhaustive branch audit claimed. Investor 49213348249/job 151398142388 passed strict analysis, 340/340, own receipt revision/cursor and malformed receipt regressions, actual Web build; Deal Broker 49213348163/job 151398186271 passed 161/161, analysis and actual Web build; PG18 49213348114/job 151397968039 and backend 49213348109/job 151397967162 passed 251/251 each, zero failures/skips, exact consent identity/body digest regression; database 49213348196 passed 16/16. Eight workflows succeeded; three draft gates explicitly deferred (151399355173,151399291240,151398040473). B06-17 remains POLICY/BACKEND BLOCKED; canonical checkbox unchecked, POL-03, GAP-025, B06-18/IBD-28 and B06-19 retained. Requires approved published investment-specific content, applicable listing revision/document identity/hash mapping and server-side consent binding. No safe additional application implementation identified; no invented text, consent mechanism, gate, migration or endpoint. Preserve all previous dependencies, B06-15/16 supported scopes, 134 findings, 25 residuals, original branches, financial safeguards, native deferral, consolidated browser acceptance and staging UAT. Nine completed scopes unchanged. No next task started; no merge, deployment, live migration or financial activation.
A06 draft #144: see [Batch 10 scoped register](docs/COMMUNICATIONS_BATCH10.md) for requirement-level implementation and residual disposition. No checklist items closed or release approval inferred.

### Owner decision — Investor deal transparency (2026-12-17)

The owner supersedes any earlier target-only restriction concealing shipment totals and quantities. All authorized Investor experiences (Web, Android, iOS, and isolated demo) must show authoritative total Deal Amount, exact shipment item quantity and unit, and the existing investment target separately. Preserve currency, funding raised/remaining and target-based progress. Do not change contribution/settlement calculations or broaden access to private evidence, identities or unrelated commercial data. B06-09/GAP-028/SHP-04 remain open until revision-bound projection and consumer acceptance are verified; B06-11 existing engineering evidence is retained, not evidence of this new scope. See [owner decision](docs/POLICY_DECISIONS.md). No financial gate, live migration or deployment authorization.

Owner follow-up 2026-12-17: Deal Amount = total approved trade cost (goods + planned operational expenses), exactly the existing funding target, not expected sale or investor-only remaining amount. Presentation candidate in PR #204; quantity/unit and full acceptance remain open. Existing audit IDs unchanged.

Status 2026-12-22 (PR #210, to `manual-test`): Deal Amount and shipment item quantity with unit are built on cards, detail, investment review, holding, portfolio and both demos. Local evidence: 648/648 Investor tests and clean analysis; backend 622 pass, 1 TODO and 7 failures also present on untouched `manual-test`, on PostgreSQL 17 and 18; disconnected test builds for web, Android and unsigned iOS; headless browser pass at phone width with sample and demo data. Local Flutter was 3.50.0, not the pinned 3.50.2. The app's client and parsers were also run against the real backend on a disposable local database. Not done: screens against a real backend, device check, owner acceptance, B01 review of the batched read. B06-09 (product description), GAP-028 (descriptions and logistics) and SHP-04 (product information) stay open.

A06 draft #144: see [Batch 10 scoped register](docs/COMMUNICATIONS_BATCH10.md) for requirement-level implementation and residual disposition. No checklist items closed or release approval inferred.
