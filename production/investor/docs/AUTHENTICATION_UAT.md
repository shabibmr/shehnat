# Investor authentication and access-control manual UAT

**Scope:** INV-02, INV-06; supporting INV-03 and INV-18.  
**Status:** Not executed. All cases below are pending.  
**Engineering baseline:** PR #56, head `e5039bd97dc645d03e3c18030439bb668141ac3d`, merged `d4bcfc0f80daeb5aa118fdbfc2a97e0b21361793`. Nine feature-head workflows and three post-merge workflows passed; Investor 130/130, clean analysis and web release build. CI fixtures are not live UAT.

## 1. Prerequisites (before any authorized live test)

- [ ] Release owner records exact **deployed** commit, web build/version, backend version, environment, date/time UTC and tester. Do not assume current staging equals main.
- [ ] Environment owner confirms staging is isolated, approved test identities/accounts are available, migrations and configuration correspond to the reviewed revision, and all financial execution gates remain disabled. Do not apply migrations or deploy as part of this checklist preparation.
- [ ] Firebase owner confirms correct project, Google provider enabled, authorized domain `staging.algoray.tech`, appropriate OAuth consent/test-user configuration, Web app public options, and matching backend OIDC issuer (`https://securetoken.google.com/<project-id>`), audience (project ID), and JWKS configuration.
- [ ] Confirm staging settings exist: FIREBASE_API_KEY, FIREBASE_PROJECT_ID, FIREBASE_WEB_APP_ID, FIREBASE_MESSAGING_SENDER_ID, OIDC_ISSUER, OIDC_AUDIENCE, OIDC_JWKS_URL. Verify matches without recording secrets, raw JWTs or credentials.
- [ ] Prepare synthetic identities A (approved investor), B (another approved investor), C (unregistered), D (pending/returned/rejected KYC), E (inactive/suspended), F (staff-only). Use separate test accounts for provider-disable/revocation experiments; obtain authorization from environment owner before state changes.
- [ ] Confirm HTTPS and same-origin /api/ requests, /investor/ base and reload/deep-link routing. Actual deployment is outside this checklist; workflow is manual-only.

## 2. Web/Firebase and access control (P0)

| ID | Acceptance mapping | Steps | Expected result | Status |
|---|---|---|---|---|
| W01 | 02.01, 02.02, 02.06 | Open https://staging.algoray.tech/investor/ in a clean browser; sign in with A via Google | Verified customer session; correct own profile; no debug credential path | Pending |
| W02 | 02.02 | Cancel Google popup; retry; test popup-blocked browser | No session on cancellation; understandable failure/retry; no raw provider errors | Pending |
| W03 | 02.06 | Sign in with C; inspect registration route; attempt protected deep links | Registration required; no financial access until approved workflow; no duplicate registration | Pending |
| W04 | 02.03, 02.04, 02.08 | Sign in with E/F; in an authorized isolated test, check expired/foreign/tampered credential rejection | No investor session for inactive/staff-only identity; invalid credentials denied; never expose tokens in evidence | Pending |
| W05 | 02.05, 02.13 | Keep A signed in beyond ten-minute refresh threshold; make simultaneous read requests and revisit after 15 minutes | Fresh credential acquired before stale-token rejection; requests isolated; no repeated login on transient refresh | Pending |
| W06 | 02.07, 02.10 | Sign out A; use browser Back/reload; then sign in B | No A data displayed or accessible; B owns new scope; protected routes require current session | Pending |
| W07 | 02.11, 02.20 | Reload browser and close/reopen after normal login and after logout | Valid session reverified; logged-out account cannot silently restore; no stale protected data | Pending |
| W08 | 02.12, 02.20 | Use browser offline mode during load/refresh, then reconnect | Access fails closed while verification unavailable; recovery is explicit; no unauthorized financial dispatch | Pending |
| W09 | 02.08, 02.09, 02.15 | With an approved synthetic account, use an authorized administrator to change permission/KYC; keep browser foreground and then repeat on resume | One-minute foreground and resume checks detect changes; commands denied during loading/failure; wallet command route redirects when denied | Pending |
| W10 | 02.08 | Revoke/disable a dedicated test provider identity using authorized Firebase console; measure actual token/session rejection and next refresh | No access after definitive rejection; record observed revocation latency; do not claim immediate remote revocation | Pending |
| W11 | 02.15 | As signed-out, registration-required, pending, rejected and suspended users, try direct /investor/wallet/add and /investor/wallet/withdraw URLs and reload | Protected commands denied; KYC/recovery status remains reachable as appropriate | Pending |
| W12 | 02.16 | Inspect exact release artifact and open login screen without Firebase configuration in an isolated build | No debug/pasted-token sign-in in distributed release; misconfiguration fails closed | Pending |

## 3. Multi-tab and browser session isolation (P0)

| ID | Acceptance mapping | Steps | Expected result | Status |
|---|---|---|---|---|
| B01 | 02.07, 02.10, 02.14 | A signs in, opens two tabs in same browser profile; sign out one tab and refresh/read in the other | Both tabs deny old session as provider events propagate; no protected data or stale request response published | Pending |
| B02 | 02.07, 02.13, 02.14 | Switch A to B in another tab while first tab has delayed read; release delay | No A data displayed in B session; delayed response discarded; no cross-account intent visibility | Pending |
| B03 | 02.07, 02.13, 02.14 | Rapid A→B→A transitions; repeat sign-out/sign-in with same UID and different session | Retired scopes do not revive; any unseen same-UID transition or leaked data is a release blocker | Pending |
| B04 | 02.10, 02.11, 02.20 | In isolated test environment inject logout provider/storage failure; reload; restore connectivity and retry sign-out | Failed cleanup fences session; persistent marker recovers where storage available; record residual dual-failure risk; no old protected session | Pending |
| B05 | 02.14 | Repeat B01–B03 in supported browsers including private profile and separate browser profiles | Record actual persistence and propagation semantics; independent sessions follow approved provider policy; no unauthorized access | Pending |

## 4. Android (P0)

Current source package/application ID: `com.shehnat.shehnat_investor`. Merged PR #61 removes the debug signing fallback; approved release key and signed artifact verification remain blocked until configured.

- [ ] Confirm intended package ID; register Android Firebase app; obtain platform-specific public app ID/API key and sender ID; register SHA-1/SHA-256 of the actual approved signing certificate(s).
- [ ] Provision authorized release/test-distribution signing configuration outside source control. Never commit keystore/passwords. Verify final artifact signer matches Firebase.
- [ ] Build signed Android artifact on approved runner with Flutter 3.50.2, explicit HTTPS API_BASE_URL and platform-specific FIREBASE_API_KEY, FIREBASE_APP_ID, FIREBASE_PROJECT_ID and FIREBASE_MESSAGING_SENDER_ID. Record revision, build type and artifact checksum. No publishing or deployment.

| ID | Acceptance mapping | Steps | Expected result | Status |
|---|---|---|---|---|
| A01 | 02.17, 02.16 | Install signed build on physical Android device; sign in A; cancel and retry Google | Correct verified account; no pasted-token/debug path | Pending |
| A02 | 02.05, 02.11, 02.12, 02.17 | Background/foreground, force-stop/reopen, network loss/recovery, refresh after ten minutes | Reverified session; closed access on error; no stale scope | Pending |
| A03 | 02.07–02.10, 02.17 | Switch A/B, logout, open protected links if configured, repeat with pending/disabled test account | Account isolation and denied commands; provider/route failures handled | Pending |

## 5. iOS (P0)

Current Runner bundle ID: `com.shehnat.shehnatInvestor`; deployment target iOS 15.0. Merged PR #61 supplies local build-setting placeholders for encoded Firebase app ID and reversed Google client ID; actual callback values are not configured. Confirm exact intended bundle ID and provider-required callback before signed-device acceptance.

- [ ] Register iOS Firebase app with exact bundle ID; verify public app options and iOS Google client ID; configure the provider-required callback URL scheme in Runner Info.plist and check redirect handling.
- [ ] Configure approved Apple development/test-distribution team, signing and provisioning on authorized macOS/Xcode runner. Do not place credentials in Git.
- [ ] Build signed iOS artifact with explicit HTTPS API_BASE_URL, platform-specific public Firebase options, FIREBASE_IOS_CLIENT_ID and FIREBASE_IOS_BUNDLE_ID. Record revision, artifact and device OS. No App Store or TestFlight publishing as part of this task.

| ID | Acceptance mapping | Steps | Expected result | Status |
|---|---|---|---|---|
| I01 | 02.18, 02.16 | Install signed build on physical iPhone; Google sign-in/cancel/retry and callback | Verified current customer; callback succeeds; no debug sign-in | Pending |
| I02 | 02.05, 02.11, 02.12, 02.18 | Background/foreground, terminate/relaunch, offline/online, token refresh | Correct current session; failures closed; no stale scope | Pending |
| I03 | 02.07–02.10, 02.18 | Switch accounts, logout/reopen, use protected links if configured; test pending/disabled account | No cross-account data; denied actions; correct reauthentication | Pending |

## 6. Staging and cross-stream acceptance

- [ ] S01 (INV-03/18, 02.22): record exact deployed release; confirm TLS, asset load, browser refresh at protected routes, same-origin API and expected error behavior. Compare revision against accepted CI. Do not dispatch deployment from this checklist.
- [ ] S02 (INV-06, 02.08/09/15): approved/rejected/returned/suspended KYC and permission changes tested with authorized synthetic accounts; no stale commands.
- [ ] S03 (INV-09, 02.10/13/20): review synthetic CI evidence for ambiguous contribution response, session retirement and exact same-key durable recovery. Any live money-command test stays blocked while gates are disabled; run write-path failure injection only in a separate authorized disposable test environment, not live staging. Never clear uncertain intents to make a test pass.
- [ ] S04 (INV-11/13, Stream D): once real forms exist, verify in-memory session-owned draft preservation during benign refresh; permission/KYC denial, logout and account switch prevent dispatch and clear/isolate drafts appropriately. Keep uncertain durable intents separate. Current wallet command pages are non-executing scaffolds.
- [ ] S05 (02.19/20): independent reviewer examines provider configuration, debug exclusion, session and storage boundaries, stale callback handling, server authorization, privacy, revocation latency and failure injection findings.
- [ ] S06 (02.22): release owner signs evidence only after blocking defects resolved. No financial gate activation, live migration, deployment or financial/Sharia policy decision implied by sign-off.

## 7. Evidence and disposition

For every case record: case ID; mapped acceptance IDs; exact release commit; environment; test account alias; browser/device/OS; UTC timestamp; actual result; Pass/Fail/Blocked/Not run; redacted screenshot or log reference; defect ID; tester; reviewer. Never record JWTs, private keys, raw KYC documents, passwords, signing secrets or personal data. Use test identities only. Stop on cross-account leakage, unauthorized command, debug credential exposure or unexpected financial write; preserve minimal redacted evidence and notify release owner. Record provider/storage dual-failure limitation rather than declaring it solved.

| Sign-off | Owner to assign | Status |
|---|---|---|
| Firebase/provider configuration | Environment owner | Pending |
| Web and multi-tab | QA/tester | Pending |
| Android signed build/device | Mobile release owner | Blocked pending signing/config |
| iOS signed build/device | Mobile release owner | Blocked pending callback/signing/config |
| Independent security review | Security reviewer | Pending |
| Staging UAT and release | Authorized stakeholder | Pending |

Engineering closure does not close any manual case. Reference [TASKS.md](../TASKS.md) and [Firebase configuration](FIREBASE_CONFIGURATION.md). No test credentials, live actions, or deployments were performed when authoring this document.

**Native setup follow-up:** use the local templates and offline preflight documented in [Firebase configuration](FIREBASE_CONFIGURATION.md). Synthetic native engineering checks passed in merged PR #61; no actual approved signed build or device UAT has been executed. Verify real artifact signing and callback resolution before manual acceptance.


**Native engineering closure (11 December 2026):** PR [#61](https://github.com/shabibmr/shehnat/pull/61) merged at `3d7416e605e24dfe90921bb1a9e405de031ca778` after all applicable workflows on integrated head `73ff8f117a53e81b6098293036e492185dc21849` succeeded: [Investor PR](https://github.com/shabibmr/shehnat/actions/runs/48638919078), [Investor push](https://github.com/shabibmr/shehnat/actions/runs/48638909468), [native PR retry](https://github.com/shabibmr/shehnat/actions/runs/48638919062). Both Investor runs: seven offline checks, 130 Flutter tests, clean analysis, successful web release. Android [job 149495581198](https://github.com/shabibmr/shehnat/actions/runs/48638919062/job/149495581198): Temurin 21, debug APK, missing-key rejection, normal release lint and 55.1 MB synthetic-key signed release APK. iOS [job 149495580149](https://github.com/shabibmr/shehnat/actions/runs/48638919062/job/149495580149): missing-options rejection, 24.4 MB unsigned release Runner.app, final built Info.plist bundle and both synthetic callback schemes asserted, no empty/unresolved scheme. All four prior corrected-head runs at `c67754a` passed (48638335705, 48638323543, 48638335753, 48638323459); integrated change was TASKS.md only, so no native push run was triggered. First integrated native attempt encountered Maven Central HTTP 429 and cancelled iOS; retry passed without code changes. Main was synchronized at `7301ca1` before merge. This supersedes intermediate pending CI notes. No actual Firebase registration/configuration, approved signing, independent artifact signer verification, physical device tests, browser multi-tab, independent security review or staging UAT accepted. No deployment, live migration, publishing or financial gate activation. Post-merge CI is tracked separately.
