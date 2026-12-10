# Investor App delivery roadmap

**Delivery target:** 15 December 2026 — Investor App (iOS, Android, web).  
**Audit date:** 11 December 2026 (final verification). **Audited main (engineering merge):** `d4bcfc0f80daeb5aa118fdbfc2a97e0b21361793`.  
**Release acceptance:** Open. Engineering implementation, CI, integration and staging acceptance are independent.

## Status definitions

- **Implemented:** scoped engineering feature exists in main; remaining live acceptance or separately tracked enhancements are not silently waived.
- **Partial:** baseline code or acceptance tooling exists, but required functionality or verification is incomplete.
- **Not implemented / Gated:** no production Investor App implementation of the requested workflow; existing backend capabilities or debug placeholders are not completion.
- **CI passed:** final merged feature-head workflow results verified in GitHub. **Baseline only:** existing regression suite passed, but not all acceptance requirements for that task are implemented/tested. **Not applicable yet:** feature-specific acceptance cannot be established.
- **Merged:** completed scoped feature integrated into main. **Baseline merged:** some supporting code is in main; full feature integration is outstanding.
- **UAT pending:** not signed off. **Not ready:** incomplete functionality/dependencies prevent full staging acceptance. No live staging UAT is asserted from CI or the presence of a deployment workflow.

## Current delivery status (18 tasks)

| ID | Priority | Feature | Implementation | CI validation | Main integration | Staging UAT |
|---|---|---|---|---|---|---|
| INV-01 | P0 | Flutter BLoC architecture | Implemented | Passed #38 | Merged | Pending |
| INV-02 | P0 | Firebase / Google authentication | Implemented; scoped security hardening accepted | Passed #45 and #56 (9/9 workflows, 130/130 Investor tests) | Merged d4bcfc0 | Pending live provider, multi-tab, native and staging verification |
| INV-03 | P0 | CI and HTTPS staging hosting | Implemented tooling | Passed #45 | Merged | Pending exact deployed revision and deep-link checks |
| INV-04 | P0 | Individual registration and persisted legal consent | Implemented | Passed #49 | Merged | Pending legal publication and live registration |
| INV-05 | P0 | KYC form, evidence and submission | Implemented | Passed #49 | Merged | Pending scanner, storage and migrations |
| INV-06 | P0 | KYC status and access control | Implemented; resume and foreground revalidation accepted | Passed #50 and #56 (9/9 workflows, 130/130 Investor tests) | Merged d4bcfc0 | Pending live review/revocation and wallet-form journey |
| INV-07 | P0 | Profile management | Implemented | Passed #51 | Merged | Pending live profile edit/conflict verification |
| INV-08 | P1 | Dashboard and shipment discovery | Implemented | Passed #53 | Merged | Pending server-backed dashboard/filter journey |
| INV-09 | P0 | Participation hardening | Partial | Baseline only | Baseline merged | Not ready; funding gate closed |
| INV-10 | P1 | Portfolio progress, settlements and pagination | Partial | Baseline only | Baseline merged | Not ready |
| INV-11 | P1 | Wallet statement pagination and filters | Partial | Baseline only | Baseline merged | Not ready |
| INV-12 | P1 | Add funds | Not implemented; payment decision required | Not applicable yet | Placeholder only | Blocked |
| INV-13 | P1 | Bank accounts and withdrawals | Not implemented in app; backend withdrawal foundation exists | Not applicable yet | Placeholder only | Blocked |
| INV-14 | P1 | Notifications inbox and delivery | Not implemented | Not applicable yet | Placeholder only | Not ready |
| INV-15 | P2 | Server-authorized equity and treasury | Gated; debug preview only | Not applicable yet | Preview only | Blocked by rules and authorization |
| INV-16 | P1 | Isolated demo account | Not implemented in production app | Not applicable yet | Not integrated | Not ready |
| INV-17 | P0 | Responsive UI, accessibility, localization and design tokens | Partial | Baseline only | Shared UI baseline merged | Not ready for full sign-off |
| INV-18 | P0 | Staging integration, device builds and release acceptance | Partial (acceptance tooling) | Baseline only | Tooling merged | Not ready; UAT/sign-off outstanding |

**Engineering summary:** 8 implemented (INV-01–08, including deployment tooling), 5 partial (INV-09–11, 17–18), 5 not implemented/gated (INV-12–16). Zero of 18 has evidenced final staging UAT sign-off in this audit. Do not interpret this as zero working features or a failed live deployment.

## Evidence and remaining acceptance by task

### INV-01 — Architecture (P0)
- Main: `lib/app.dart`, feature-scoped repositories and separate BLoC/event/state files; session-owned FinancialScope; shared `shehnat_ui`; GoRouter. `pubspec.yaml` uses flutter_bloc, no Riverpod dependency. Investor workflow checks source and lockfile for Riverpod.
- Accepted engineering: architecture migration, participation replay and regression preservation.
- Remaining: regression on the exact release revision and device/staging navigation. Maintain flutter_bloc for all state management and dependency injection; no Riverpod.

### INV-02 — Authentication (P0)
- Main: `features/authentication/`, Firebase bootstrap/session repository, token freshness, account verification, registration-required state, identity changes, logout, session rejection and recovery. Auth and Google auth regression tests.
- Remaining: verify actual staging Firebase project/configuration and authorized domain, Google provider, backend issuer/audience/JWKS; real registered/unregistered login, token freshness before the server's 15-minute limit, logout and revoked/changed identity; verify iOS/Android configuration and builds. Debug credentials must not become production sign-in.

### INV-02 detailed authentication acceptance audit — 10 December 2026

Investor source audited against main at `8090742` (20 incoming commits during review, none in Investor paths). Baseline engineering passed PR #45 and subsequent regression runs. Follow-up PR #56 merged into main at `d4bcfc0f80daeb5aa118fdbfc2a97e0b21361793` after all nine PR/push workflows passed on synchronized head `e5039bd97dc645d03e3c18030439bb668141ac3d`. Both Investor runs passed strict analysis, 130 tests and release web build. Tested = automated coverage verified in accepted CI; Partial = incomplete live or other acceptance coverage; Outstanding = required manual evidence not established. None implies live UAT. The following 22 rows retain all original requirements.

| ID | Requirement | Coverage | Evidence and remaining work |
|---|---|---|---|
| 02.01 | Firebase project configuration | Outstanding | Confirm staging project/options, domain, issuer/audience/JWKS; no secret values recorded. |
| 02.02 | Live Google web sign-in | Outstanding | Actual staging popup, cancellation, registered/new/denied identities. |
| 02.03 | Backend issuer/audience/signature | Tested | auth-session.test.mjs uses real jose verifier and synthetic signed JWT/JWKS; live configuration pending. |
| 02.04 | Expired, invalid, tampered tokens | Tested | Backend test covers expired, stale, future, foreign issuer/audience, malformed and tampered JWT. |
| 02.05 | Token refresh during requests | Partial | token_refresh_test.dart covers ten-minute refresh and identity change; live provider expiry and clock skew pending. |
| 02.06 | New and existing user login | Tested | Google auth, investor registration and API session tests; live provider pending. |
| 02.07 | Account switching and isolation | Tested | New scope checks before/after transport, stale Google result regression; live cross-account verification pending. |
| 02.08 | Revocation and suspension | Partial | Active actor and session rejection tests; live provider revocation latency and suspension UAT pending. |
| 02.09 | Active permission changes | Tested | Access and participation BLoC/widget tests, revocation during durable intent; actual-app resume and one-minute foreground revalidation regressions; polling pauses outside resumed lifecycle and is session-owned. Live role changes pending. |
| 02.10 | Logout and sensitive cache clearance | Tested | Existing logout/scope tests plus retired-client fence; Failed sign-out retry and persistent cleanup marker added; browser back/reload and cross-tab cleanup pending. Immediate queued-logout fence and delayed-login/restore regression added in Stream A; retain uncertain money intents. |
| 02.11 | Session recovery after restart | Partial | Restore, malformed/transient response tests; real browser/native persistence pending. |
| 02.12 | Network interruption | Tested | Bounded credential wait and transient acquisition recovery test; live offline/provider/JWKS exercises pending. |
| 02.13 | Concurrent token refresh and races | Tested | Client single-flight acquisition, delayed credential/response tests. Observed A-B-A transitions fenced; provider-wide and cross-tab concurrency remain unverified. |
| 02.14 | Multiple tabs and sessions | Outstanding | Actual Firebase cross-tab persistence, same-UID relogin and competing sessions. |
| 02.15 | Unauthorized deep links | Tested | Router and wallet guard widget tests, including open wallet route KYC revocation, denied subsequent deep links and retained recovery intent; staging route/role verification pending. |
| 02.16 | Release excludes debug auth | Partial | Debug-only UI/bootstrap plus safe root fallback; web release build passed; inspect actual release artifacts and native builds. |
| 02.17 | Android Google sign-in | Outstanding | Actual package, signing SHA-1/SHA-256, platform options and device test. |
| 02.18 | iOS Google sign-in | Outstanding | Bundle, OAuth callback scheme, client ID/options and signed device test. |
| 02.19 | Security code review | Partial | Reviewed backend auth, Firebase repo, BLoC, scope, API, token policy and bootstrap; independent review pending. |
| 02.20 | Exploratory and failure injection | Partial | Deterministic delayed token/response, old identity, retired scope and recovery tests added; live exploratory testing pending. |
| 02.21 | Defects and regression | Tested | Both Investor runs on e5039bd passed 130/130 tests, including corrected sequential logout, queued logout suppression, foreground permission/KYC refresh, wallet route revocation and same-key durable contribution recovery. |
| 02.22 | Fresh CI and staging UAT | Partial — CI accepted, UAT outstanding | All nine applicable PR/push runs at e5039bd passed; merged d4bcfc0. Staging-security workflow used automated tests, not live UAT. Record actual deployment SHA, tester evidence and signed UAT separately. |

**Security findings and fixes:** ApiClient lacked explicit retired-state fencing (including injected transport); stale token acquisition and HTTP responses could outlive a session. Scope replacement compared token/account strings instead of SessionAccount instance. Concurrent requests could acquire credentials redundantly. AuthBloc did not recheck provider identity at every asynchronous sign-in/restore outcome. Root widget fallback could use the debug repository outside debug independently of main. Commit 509f76c introduces before/after transport guards, explicit closed state, single-flight bounded token acquisition, session-instance scope replacement, provider identity publication checks and release-safe default. Local stale/ambiguous financial response throws SessionRevoked rather than a definitive HTTP rejection, preserving durable intent recovery. New session_lifecycle_test.dart and Google BLoC regression cover these paths. Existing API error test awaits the same assertion before client close.

**Iteration 2:** added observed identity generation fencing, failed-logout retry and durable Firebase cleanup marker, bounded shared token timeout with late callback suppression, transient JWKS fetch outage (503; never authorizes), app scope replacement and same-key financial recovery regressions. 02.07/10/12/13/20/21 include these checks; accepted by final PR #56 CI. **Iteration 3:** synchronized main at 9be47d1 (15 incoming commits including migration 064, no overlapping paths); added injectable persistent logout recovery with restart/failure tests, generation-aware stale revocation cleanup, malformed JWKS response rejection and transient recovery tests, and client 503 non-revocation assertion. 02.10/12/13/20/21 coverage expanded; accepted by final PR #56 CI. **Remaining risk:** if both marker storage and provider cleanup fail, restart protection cannot be guaranteed; native/web provider stream delivery ordering, invisible same-UID transitions, multiple tabs, remote revocation latency (JWT freshness is not immediate revocation), real provider outage acceptance, live Firebase and release artifact verification. No claim of complete security from mocks; do not delete uncertain contribution intents on logout. Do not weaken financial authorization or release gates.

**Stream A iteration 4:** fixed the synchronous session fence when explicit sign-out is queued behind an asynchronous login or restore; stale publication and earlier queued restore are suppressed, and registration queue state is released if superseded. Added app-resume permission/KYC refresh and actual app regression for revoked approval/permission. Changes through `f258261` are historical intermediate work, superseded by accepted final head `e5039bd`. Main comparison at that head showed zero incoming commits. Open amendment and shareholder-waiver PRs remain separate; no financial commands or recovery storage modified. Continuous foreground revocation and live provider/OS lifecycle ordering still require verification.

**Stream A iteration 5:** reproduced the exact CI failure from job 149374528288: two unnecessary Flutter widgets imports, with tests and release build skipped. Removed imports without suppressing analyzer rules. Added session-owned one-minute foreground permission/KYC refresh, canceled on background, session replacement and disposal; resume revalidation retained. Loading/failure stays fail-closed, and backend authorization remains authoritative. Added actual-app fake-time regression for foreground revocation, background pause and resume recovery (`81b712d`). The interval is an engineering UI freshness choice, not a guarantee of immediate remote revocation or an approved financial policy. Existing wallet command route guards may redirect during refresh; coordinate form preservation with the wallet stream. No financial intent deletion or financial command changes. Final engineering CI passed; manual acceptance remains outstanding.

**Manual verification:** confirm Google provider and authorized staging.algoray.tech domain, matching Firebase web public options and backend securetoken issuer/audience/JWKS without exposing secrets. Verify exact deployed revision, actual browser restart/multi-tab/expiry/revocation/offline tests and signed Android/iOS device builds with platform-specific configuration. Record tester, date, evidence and approvals. No deployment, live migration or financial gate activation in this audit.

**Manual execution checklist:** [Authentication UAT](docs/AUTHENTICATION_UAT.md). Prior audit found Android release debug signing and missing iOS callback scheme; native release-readiness branch adds explicit release signing and local callback configuration scaffolds. Signed native release acceptance remains blocked until actual platform configuration and device verification are complete.

### INV-03 — Staging (P0)
- Main: `.github/workflows/production-investor.yml`, `staging-deploy.yml`, `production/staging/build-investor.sh`, Nginx routing and staging acceptance scripts. CI analyzes/tests/builds web under /investor/.
- Remaining: independently confirm the deployed revision at https://staging.algoray.tech/investor/, HTTPS, asset paths, direct deep links/reload, same-origin API and real authentication. Verify environment secrets/variables and protected deployment procedure. Earlier environment metadata was not readable via connector. A passing security acceptance test or web build is not a deployed release.

### INV-04 — Registration and consent (P0)
- Main: `features/authentication/`, `screens/auth_pages.dart`, `registration/`, registration and legal document tests; verified Google identity registration with duplicate-command guard. Migration 048 and KYC submit bind current published terms/privacy revisions to the atomic submission. No standalone consent write required for this agreed flow.
- Remaining: publish approved legal revisions, verify registration and exact persisted consent through live staging, including unavailable/changed legal versions, account switching and repeat submission. No fabricated legal text.

### INV-05 — KYC (P0)
- Main: `features/kyc/`, repository/BLoC/widget tests, migration 048 profile/consent and 058 own clean-evidence recovery. Country/profile form, validated identity fields, PDF/JPEG/PNG up to 5 MiB, clean scanner receipt, explicit evidence selection, atomic consent and application submit. Returned applications editable, rejected require owner reopen. No raw identity documents retained locally.
- Remaining: confirm reviewed migrations applied in the target environment, scanner/storage/encryption and legal publication configured; live draft/submit/return/correction/reopen/approval, retry and browser restart with own clean evidence; verify no cross-party or non-clean evidence use.

### INV-06 — Access (P0)
- Main: `features/access/`, KYC status page, GoRouter guards, `test/access_bloc_test.dart` and participation widget/BLoC tests. Server account/party/permission checks, fail-closed refresh, stale response protection, wallet command deep-link restriction and contribution dispatch recheck after durable intent. Merged PR #56 adds session-owned 60-second foreground and resume revalidation, app-level permission/KYC revocation and wallet-route regressions; all 9 workflows passed. Financial commands remain server-authorized; live wallet-form preservation is deferred to Stream D because the command pages are non-executing scaffolds.
- Remaining: live status/permission changes and session switching, revoked/suspended/returned/rejected users, direct routes and refresh failure. Review ongoing refresh and provider identity guards alongside INV-09. Investment requires investment.create; withdrawal uses active customer/approved KYC, restrictions, verified bank and its independent gate, not an invented permission or the internal funding gate.

### INV-07 — Profile (P0)
- Main: `features/profile/`, `profile_bloc_test.dart`, `profile_widget_test.dart`. GET me/party/KYC profile/country metadata; only displayName and version in PATCH party; read-only verified identity details, country-name lookup, optimistic conflict reload, session guard.
- Remaining: live read/update, server version conflict, permission denial, verified field immutability and identity replacement. Corrections to verified identity must use authorized KYC procedures.

### INV-08 — Dashboard and discovery (P1)
- Main: `features/discovery/`, `participation/pages.dart`, `financial_scope.dart`, discovery repository/BLoC/widget tests. Exact integer-cent wallet balance/holds and portfolio page contribution/refund sums, explicit partial-page disclosure, approved listings, search and category/origin/destination filters, loading/retry/empty states, focus retention, session-owned scope and confirmed-contribution refresh.
- Remaining: live data and filter/refresh UAT; verify permission errors and empty states. Account-wide portfolio totals beyond the loaded page belong to a separately validated summary/pagination contract (INV-10). Never describe contributions/refunds as guaranteed or realized returns.

### INV-09 — Participation hardening (P0; next engineering task)
- Main baseline: `features/participation/`, `participation/submission.dart`, `participation/pages.dart`, backend `funding.ts`, migrations 014/051 and funding SQL tests. Exact integer-cent input and balance/remaining/minimum checks, explicit review, UI risk acknowledgment, approved listing/rule references, secure account/listing-scoped amount/key persistence, duplicate-command/replay recovery, confirmed contribution/journal receipt, server gate and post-receipt refresh. Existing tests include revocation during persistence and lost response.
- Gap: actual contribution request accepts amountCents and Idempotency-Key only; durable intent stores amount/key, not pinned listing/rule/disclosure consent. KYC legal consent is not investment-specific consent. Complete approved disclosures and fee/risk terms; bind exact revisions to server-validated consent and idempotent atomic command without inventing unresolved financial rules. Preserve ambiguous-intent recovery and distinguish rejection from confirmed/replayed results.
- Acceptance: exact amount edge cases, stale versions, changed terms, mismatched replay payload, concurrent same/different key and capacity races, session/permission changes, restricted-runtime HTTP and real PostgreSQL integration regressions, ledger reconciliation and disabled-by-default gate. No gate activation.

**INV-09 development checkpoint (11 December 2026):** dedicated branch adds migration 066 (065 reserved by open BE-20 PR #58), restricted reviewed-investor funding command and separate manager deposit wrapper. The approved listing version/rule code/revision and explicit risk acknowledgment are pinned to the existing approved listing, persisted in an immutable contribution review receipt in the same transaction as posting. Anonymous shareholder waiver terms are snapshotted; no new fee, return, Sharia or legal text is invented. Legacy amount/key-only requests may recover an existing matching legacy receipt only; they cannot create a new contribution. Investor review state and durable intent preserve revision identifiers; refresh cannot silently replace reviewed terms; exact amount shape, current session guard and conservative ambiguous-error retention strengthened. Added restricted-runtime HTTP tests for waiver-aware consent, stale/missing terms, same-key concurrent replay, mismatched review, receipt storage and wallet balance, plus app/BLoC regression assertions. Initial c6adccd CI: adapter tests passed; Investor analyzer failed due malformed generated expressions and database/integration failed the old raw-command privilege expectation. Corrected generated expressions, strengthened privilege regression to assert denial of raw posting and grant only typed wrappers, and added actual-app changed-review test. At 89ef0d0 both database workflows, Investor PR and adapter PR passed; backend integration failed stale-review fixture due wrong variable yielding NaN. Fixed test payload, added manager wrapper permission/amount/gate checks, immutable receipt truncate denial, restricted HTTP different-key capacity race, canonical amount rejection, ledger reconciliation, historical receipt-only replay and disabled-gate tests. Added same-isolate per-account/listing command lock, stale saved-intent rejection and matching-intent cleanup regression tests. Fresh corrected CI and actual cross-tab storage concurrency and exact approved legal risk-document publication/consent revision policy remain outstanding. The Financial Business Rules Specification is explicitly a candidate engineering baseline, not live money approval. Existing request amount limit preserved pending reconciliation with the business requirements; no deployment, live migration or gate activation. INV-02/06 manual acceptance unchanged.

**Synchronization:** main `3d7416e` includes native smoke/signing configuration and updated authentication acceptance. All five reported f03e308 workflows passed. Preserve INV-02/06 live acceptance requirements; fresh combined CI required.

**Iteration 3 (11 December):** f03e308 passed all five reported checks. Synchronized native release changes from 3d7416e without removing INV-02/06 acceptance. Added Web Locks exclusive origin-scoped command protection (including durable persistence and conditional cleanup), with unsupported contexts blocked, and Chrome same-origin independent frame contention test; legacy/open old-version tabs and separate devices are not covered. Added restricted-runtime ordinary manager deposit tests (gate/permission/exact deposit/replay/balances), actual owner immutable review update/delete/truncate rejection, and app restart recovery after displayed approved revision changes. db.ts now includes BE-20 protected relations alongside investment_review_receipts and raw fund_listing denial. Combined migration test against PR #58 is separate; do not merge unaccepted BE-20 scope into this PR. Fresh CI required. Legal-document consent and unresolved financial policy approval remain outstanding.

### INV-10 — Portfolio (P1)
- Main baseline: own portfolio and contribution read screens show stage, recorded contributions/refunds and journal references; partial-page warning. Backend `investor-read.ts` already supports limit/offset for portfolio and holdings, GET /listings/:id/progress and GET /me/returns; migration 050 and investor-read regression tests provide a foundation.
- Gap: app does not consume progress/posted-returns endpoints or request further portfolio/contribution pages. Implement typed models, authoritative stage/step timeline, posted settlement/return statements, paginated load/refresh/deduplication, ownership/error/empty states. Reconcile amounts with ledger; no client-derived projected payout presented as actual return. Test multi-page and cross-account isolation.

### INV-11 — Wallet statements (P1)
- Main baseline: `WalletPage` displays available balance, separate holds/restrictions and recent transactions; client accepts limit/before and parses nextCursor. Backend `wallet.ts` supports limit/before, kind and credit/debit direction filters.
- Gap: wire load-more and supported filters to UI and a dedicated session-scoped BLoC; stable pagination/deduplication, reset on filter change, refresh, loading/error/empty states, signed amounts and ownership tests. Do not change ledger entries from the read screen.

### INV-12 — Add funds (P1)
- Main: `AddFundsPage` is a non-executing scaffold; approved-KYC route guard is not a top-up implementation.
- Dependency: approved payment mechanism, external provider/operating model, financial rules, independent authorization and reconciliation. Implement only approved funding contract, verified receipt/ledger credit, idempotency, cancellation/failure recovery, ownership and financial gates. No manual balance credit or fabricated payment receipt.

### INV-13 — Bank accounts and withdrawals (P1)
- Main: `WithdrawPage` is a non-executing scaffold. Backend `wallet.ts` implements POST /me/withdrawals, GET /me/withdrawals and staff decisions; migration 055 and withdrawal smoke tests cover the backend foundation.
- Gap: inspect the actual bank account management and verification contracts (do not rely on proposed endpoint catalog); implement permitted owned verified bank selection/management, exact amount validation, restrictions, independently authorized withdrawal request/history and failure/replay handling. Use server-approved finance/owner threshold and approval rules; do not duplicate or invent policy in UI. Confirm payout mechanism, cancellation/reconciliation as applicable and independent withdrawal gate. No implication that a requested withdrawal is a paid external transfer.

### INV-14 — Notifications (P1)
- Main: ProfilePage displays an inbox placeholder; proposed /me/notifications is not an implemented client workflow.
- Remaining: approved event types and recipient policy, authenticated inbox/history/read state, paging, notification preferences and delivery integration; session-safe deep links, deduplication, failure/retry and no sensitive data leakage. Verify backend contract before client implementation.

### INV-15 — Equity and treasury (P2, gated)
- Main: debug-only equity preview and placeholder EquityPage/TreasuryProfitPage. Backend shareholder administration (migrations 053/059) is not investor read authorization or a payout rule.
- Dependency: approved Financial Business Rules Specification, server-granted equity eligibility, capital/treasury statement read models and reviewed permissions/release gates. Replace debug preview with server authorization in release; test non-shareholder/suspended access, exact posted statements and no unapproved distribution computation. Do not activate treasury or equity financial execution.

### INV-16 — Demo (P1)
- Main: test fixtures and debug authentication/preview are not a production demo account workflow.
- Remaining: define isolated demo environment/account/data, explicit demo labeling, prevent all real financial writes and live identity/document leakage, reset/expiry policy and separate session tests. Do not reuse a real investor's identity or wallet.

### INV-17 — Design and accessibility (P0)
- Main baseline: shared `production/packages/shehnat_ui`, `shehnatTheme()`, reusable widgets, scrollable constrained layouts, navigation shell, compact 390×844 widget navigation and capture tests.
- Remaining: responsive phone/tablet/desktop and browser/keyboard coverage, focus and semantics/screen reader, contrast and text scaling, localization extraction/readiness and RTL check, shared token consistency and regression screenshots. Do not equate a 17-screen navigation test with full accessibility or device sign-off.

### INV-18 — Release acceptance (P0)
- Main baseline: staging security and investor acceptance tooling, web release CI and route tests; iOS/Android source scaffolds.
- Remaining: release checklist against exact revision, reviewed migrations/configuration, real Firebase login and cross-module KYC/approval flows, staging feature tests, signed iOS/Android builds and device verification, security/dependency review, financial reconciliation, defects closed and authorized stakeholder UAT sign-off. Record deployment SHA, evidence, tester/date, scope and approvals. Keep internal ledger/external payment distinctions and financial release gates. No release sign-off inferred from this audit.

## Verified merged CI history

| Feature PR | Validated head | Merge commit | Successful workflows |
|---|---|---|---|
| [#38](https://github.com/shabibmr/shehnat/pull/38) INV-01 | 0f18b39 | 4749961 | 7/7 |
| [#45](https://github.com/shabibmr/shehnat/pull/45) INV-02/03 | 5678413 | 8d63cd4 | 8/8 |
| [#49](https://github.com/shabibmr/shehnat/pull/49) INV-04/05 | 502687d | 05d4935 | 5/5 |
| [#50](https://github.com/shabibmr/shehnat/pull/50) INV-06 | c9689bc | 0420a9f | 2/2 |
| [#51](https://github.com/shabibmr/shehnat/pull/51) INV-07 | e3c0b19 | e39a3d8 | 2/2 |
| [#53](https://github.com/shabibmr/shehnat/pull/53) INV-08 | 9c518bb | ae40543 | 5/5 |
| [#56](https://github.com/shabibmr/shehnat/pull/56) INV-02/06 | e5039bd | d4bcfc0 | 9/9 |

Latest integrated INV-08 evidence: [Investor push](https://github.com/shabibmr/shehnat/actions/runs/48599661337), [Investor PR](https://github.com/shabibmr/shehnat/actions/runs/48599680916), [backend adapters](https://github.com/shabibmr/shehnat/actions/runs/48599661626), [backend integration](https://github.com/shabibmr/shehnat/actions/runs/48599661622), [database](https://github.com/shabibmr/shehnat/actions/runs/48599661885). All passed; 47 incoming main commits preserved before merge. Roadmap audit uses these recorded head-specific checks, not a new test execution on the documentation-only revision. Superseded failure/pending entries remain available in Git/PR history.

## Delivery sequence and dependencies

1. INV-09 complete participation security/disclosures and consent (P0); resolve approved financial-rule decisions before execution.
2. INV-10 and INV-11 consume existing backend read/pagination contracts; INV-14 inbox once approved backend contract exists.
3. INV-12/13 depend on payment/bank/withdrawal rules and independent release gates; INV-15 on approved shareholder/treasury rules and eligibility. INV-16 must be explicitly isolated.
4. INV-02–08 staging verification, INV-17 responsive/accessibility, and INV-18 device/UAT acceptance can be progressed alongside remaining engineering. Do not claim target-date readiness until outstanding scope and approval are resolved.

**Release constraints:** preserve Flutter BLoC, SHEHNAT shared design system, exact USD cents, tenant/account ownership, immutable approved terms, durable idempotency, independent approvals, ledger reconciliation and disabled-by-default financial gates. No live migrations, deployments or gate activation as part of this roadmap audit.

**Source precedence:** actual production source, accepted migrations and verified CI/PR history supersede older descriptive docs. `docs/api.md`, `lib/api/endpoints.dart`, `lib/router/screens.dart` and `../../docs/investor-app/participation-audit.md` contain historical descriptions (including earlier auth, read/withdrawal/consent contracts); reconcile these against current routes during relevant feature work. See `docs/FIREBASE_CONFIGURATION.md` for provider configuration. Historical staging status is not a substitute for live evidence.

### Shareholder funding cross-client checkpoint (PR #55 merged)
INV-09/15: anonymous approved Shareholder/waiver disclosure fields are consumed by typed listing models, discovery, detail and participation review. Waived terms replace the misleading nominal Deal Broker deposit display. Model and widget regressions authored; main integration verified at f812a07; integrated Stream A CI passed at e5039bd, while staging UAT and financial/Sharia sign-off remain open. No completion claimed.

**Stream A integration:** synchronized main at `f812a0729a65e9af347e34d2ae3e9b4fd77f915d`; preserved shareholder waiver disclosure changes and combined both participation fixture extensions. Final integrated checks passed at `e5039bd`.

**Analyzer follow-up:** foreground refresh head `81b712d` failed strict analysis on missing conditional braces, corrected at `4693558`. Tests and release build were skipped on the failed head. Synchronized the subsequent root/Admin documentation-only main revision `d173227b1f42b63ff07288e61756e9717e184fa9` without overwriting other streams' work. Final integrated CI passed at `e5039bd`.

**Stream A iteration 6:** verified both 4230bc3 Investor runs failed only `authentication followed by logout is sequential`; analyze passed and app-resume, foreground and same-key financial intent recovery regressions passed. Separated the original completed-login/then-logout contract from pre-dispatch logout; explicitly require no authenticated emission in the latter. Added actual-app open-wallet-route KYC revocation regression with durable recovery intent retained (`0be3744`). Current wallet AddFundsPage/WithdrawPage remain non-executing scaffolds; existing fail-closed redirect during loading is retained rather than weakening the route guard. Stream D must retain only session-owned in-memory form drafts across benign revalidation and recheck current access before command dispatch; actual form preservation cannot yet be verified. No financial policy, storage or gate changes. Synchronized main `02a25b4701f015ee7c919e80a5b0ef55d68fc6d9` including ADM-007 npm lockfiles, npm ci workflows and dependency-validation workflow. Final CI passed; manual Firebase, multi-tab, native and staging acceptance remain pending.

**Stream A engineering closure:** all nine exact-head workflows passed at `e5039bd97dc645d03e3c18030439bb668141ac3d`: [Investor PR](https://github.com/shabibmr/shehnat/actions/runs/48631072595), [Investor push](https://github.com/shabibmr/shehnat/actions/runs/48631061281), [backend adapter PR](https://github.com/shabibmr/shehnat/actions/runs/48631072327), [backend adapter push](https://github.com/shabibmr/shehnat/actions/runs/48631061081), [backend integration PR](https://github.com/shabibmr/shehnat/actions/runs/48631072291), [backend integration push](https://github.com/shabibmr/shehnat/actions/runs/48631061409), [Admin](https://github.com/shabibmr/shehnat/actions/runs/48631061311), [staging security acceptance tests](https://github.com/shabibmr/shehnat/actions/runs/48631061186), [dependency reproducibility](https://github.com/shabibmr/shehnat/actions/runs/48631061207). Both Investor runs completed strict analysis, 130 tests and web release build. PR #56 was marked ready and merged at `d4bcfc0f80daeb5aa118fdbfc2a97e0b21361793` against synchronized main. This supersedes all intermediate CI failures and pending engineering checks recorded in the historical notes. INV-02/06 scoped engineering accepted; actual Firebase, browser multi-tab and restart, native devices, independent security review, wallet forms, live revocation and staging UAT remain open. No live migration, deployment or financial gate activation performed. The roadmap update is documentation only.

**Post-merge verification:** exact merge `d4bcfc0f80daeb5aa118fdbfc2a97e0b21361793` passed [backend adapter](https://github.com/shabibmr/shehnat/actions/runs/48632117260), [backend integration](https://github.com/shabibmr/shehnat/actions/runs/48632117224), and [Investor validation](https://github.com/shabibmr/shehnat/actions/runs/48632117175) (strict analysis clean, 130/130 tests, web release build). Subsequent main changes through `f9eaaaa` are documentation-only relative to the accepted merge. All 22 acceptance rows are retained (10 tested, 7 partial, 5 outstanding); live tests not executed. Stream A scoped engineering closed. See linked manual checklist for remaining provider, mobile and security acceptance. No deployment, live migrations or financial execution gate activation.

**Final verification (11 December 2026):** rechecked live GitHub PR #56 merged state, all nine successful feature-head workflows and all three successful merge-commit workflows. Both final-head Investor job logs independently confirm clean analysis, 130 passing tests and successful release web compilation. Current main contains the merged changes; no additional merge or code changes were necessary. Reviewed persistent logout recovery, generation-aware retired session fencing, transient/malformed JWKS rejection and same-key uncertain contribution recovery. The 22 requirements remain 10 Tested, 7 Partial, 5 Outstanding. These are scoped engineering evidence, not live UAT. Keep the dual storage/provider failure limitation, unobserved provider transitions, live remote revocation latency, manual Firebase, browser multi-tab, signed native builds and independent security/staging acceptance explicitly open. No financial execution gate changes, deployment or live migration.

**Native release-readiness follow-up:** scoped Stream A remains merged/closed. Dedicated branch adds Android explicit release signing, iOS callback placeholders, ignored local public options, offline validation and regression checks. Actual project values, approved Android key, Apple signing/provisioning, native builds and live UAT remain blocked/pending. CI for this follow-up not yet accepted. No deployment, live migrations, mobile publishing or financial gate changes.

**Native tooling review:** initial PR/push CI at e30e70b passed (six offline tests, 130 Flutter tests, clean analysis and web release build). Added Release/Profile Xcode build-setting consistency enforcement and credential-free native compile checks, including Android missing-signing rejection and synthetic release signing and iOS unsigned release with resolved callback schemes. Fresh native CI pending; no claim of signed-device or live Firebase acceptance. PR #56 remains closed.

**Native CI iteration:** at `32b72a9`, [Investor PR](https://github.com/shabibmr/shehnat/actions/runs/48636521711) and [Investor push](https://github.com/shabibmr/shehnat/actions/runs/48636503470) both passed 7 offline checks, 130 Flutter tests, strict analysis and web release build. [Native PR](https://github.com/shabibmr/shehnat/actions/runs/48636521663) iOS passed unsigned Xcode release compilation and built Info.plist assertions for both callbacks; Android debug and missing-key rejection passed in both native runs. Both Android release jobs failed in `file_selector_android` / `firebase_core` dependency lint with `NoSuchMethodError: java.util.List.removeLast()` on JDK 17 (jobs 149474275705 and 149474208816). Native workflow now selects JDK 21 explicitly for Flutter/Gradle; retains Java/Kotlin target 17, lint, signing and callback guards. Fresh four-workflow CI required before merge. Local key properties, keystores, native local options and xcconfig are ignored and none tracked in audited tree. No actual Firebase configuration, signed-device or staging UAT accepted. Stream A PR #56 remains closed.

**Main synchronization:** incorporated 7301ca1 documentation-only Stream A final verification without reverting native release-readiness changes. All 22 acceptance rows retained; no code or manual UAT status changed by this merge. Exact integrated-head CI remains required before merging PR #61.
