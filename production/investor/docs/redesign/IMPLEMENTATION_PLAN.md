# SHEHNAT Investor — illustrated, user-centric redesign implementation plan

**Status:** Draft. The pilot code (#214, #215, #216) is in this branch as of 24 December 2026; no task is accepted yet.  
**Owner design direction:** 23 December 2026 — simplify Investor UX, retain complete functionality, adopt the approved light-theme Home and Opportunity Details concepts and the emerald/gold/ivory 2.5D illustration direction.  
**Development branch:** `feat/investor-illustrated-redesign`  
**Integration target for this draft:** `manual-test` at `0042b96257ed35d4bee85573ff2496f83f002b9c` (#210 deal transparency and #211 shipment milestones included).  
**Main observed:** `93cf8c11c57db42eedb43f6669c12423ff6aeb92` (PR #118 merged). This is not an assertion that manual-test is release-accepted or contains current main.  
**Platforms:** Flutter Web, Android and iOS; native and web parity are mandatory.  
**Task register:** [88 tasks, a keep-working checklist and a screen gate](TASK_REGISTER.md); all 118 earlier IDs are traced there.  
**UI design contract:** [Light theme screen specification](LIGHT_THEME_SCREEN_SPEC.md); [illustration atlas](assets/shehnat-illustration-atlas.webp).

**Revised 23 December 2026** after an owner-requested review: added the 16 December owner decisions, corrected the testing status, split the shared files before parallel work, moved accessibility, motion and demo checks into each feature, and cut repeated process text. No requirement was removed.

## 1. Objective and non-negotiable scope

The Investor app should feel like a trusted consumer investment product, not an operations dashboard. An investor should immediately know available money, owned investment progress, recorded returns and the next permitted action. The app should reveal trade and ledger detail on demand rather than remove it.

1. Preserve the full platform target and all original requirements. At the pinned manual-test baseline, direct row counting verified **71 distinct logical product screen requirements**, **18 Investor parents**, **134 distinct audit findings**, and **21 GoRoute declarations** (static catalogue contains 20 entries; /profile/documents is a live route missing from the static list). The logical IDs are not the same as runtime screen IDs. Reconcile actual source and current producer contracts; never reduce, close, or silently reclassify existing items.
2. Retain existing functionality, approved disclosures, versioned financial rules, authorization gates, immutable receipts, exact-cent amounts, stored-intent recovery, session generation and branch history.
3. This PR is presentation-led. It changes Investor app screens, artwork and tests only: no API, backend, migrations, ledger, secrets, CI configuration or financial rule changes. Missing functionality is recorded separately with its existing ID and authoritative owner; do not invent frontend financial producers.
4. Keep [AGENTS.md](../../../../AGENTS.md), [CI Policy V2](../../../../docs/development/CI_POLICY_V2.md), [product navigation specification](../../../../docs/investor-app/navigation-and-screen-specification.md), [TASKS.md](../../TASKS.md), [COMPLETION_PLAN.md](../../COMPLETION_PLAN.md), [FINDINGS_REGISTER.md](../FINDINGS_REGISTER.md), [logical reconciliation](../LOGICAL_SCREEN_RECONCILIATION.md), [B12 screen audit](../B12_SCREEN_AUDIT.md), [release acceptance](../RELEASE_ACCEPTANCE.md) and [Issue #93](https://github.com/shabibmr/shehnat/issues/93) authoritative. New IR IDs augment, not replace, the existing IDs. All requirements remain required; sequence reflects dependencies, not reduced scope or delivery dates.
5. Preserve the full legal/compliance policy (including existing Sharia approvals and all unactivated financial gates); changing product presentation does not alter approved terms. No dark-pattern pressure, guaranteed returns, promotional urgency, misleading financial projections or pretend account data in the live context.

### 1.1 Owner decisions that shape this work

POL-01 to POL-18 were decided on 16 December 2026. The [owner decision register](../../../../docs/production/OWNER_DECISIONS_20261216.md) is the authority; do not ask again. These affect the redesign:

| Decision | What it means here | Task |
| --- | --- | --- |
| POL-01 sign-in | Google **and** email/password with forgot-password at launch. Phone code, PIN and biometrics are deferred. The app has only Google today | IR-04.01, .07, .08 |
| POL-02 KYC | Ask for the ID expiry date and reject expired IDs. Neither the app nor the backend has this yet | IR-05.07 |
| POL-04 deposits | Manual USD bank wires only. No cash, card or gateway | IR-10.02 |
| POL-06, POL-07 withdrawals | Bank account needed only before the first withdrawal; two-person check; Owner approval from $10,000 | IR-10.04 |
| POL-11, POL-18 equity | Read-only for v1 | KEEP-10, IR-13 |
| POL-16 demo | Starts after sign-in, from the Home invitation or the Profile switch; resets only by its button; phone and web. `main` still carries the older wording until the sync | IR-01.09, IR-15.04 |
| POL-17 language | English only for v1. Arabic and right-to-left are Phase 2: do not build or review them here, but do not break what exists | KEEP-12 |
| Performance (owner instruction, 16 December) | Measuring and setting targets is Phase 2. It is not in the decision register yet; IR-01.10 adds it | IR-17.04 |

## 2. Baseline reconciliation and coordination — first executable work

- **Tests are not blocked.** The earlier C0 record says they are, but that was a limit of the environment it ran in. On the owner's Mac on 23 December 2026, `manual-test` (`f76ca777`) passed 648 of 648 Investor tests in about 40 seconds and the screenshot tool ran. That used Flutter 3.50.0; repeat on the pinned 3.50.2 before calling it acceptance evidence.
- **The pilot code is in this branch:** [#214](https://github.com/shabibmr/shehnat/pull/214) (foundation), [#215](https://github.com/shabibmr/shehnat/pull/215) (Explore and Details) and [#216](https://github.com/shabibmr/shehnat/pull/216) (Home), merged together on 24 December 2026 with the owner's approval, ahead of the exact-head checks and the owner's visual review. Both are still required. The combined code passes analysis and 705 of 705 tests on the owner's Mac (Flutter 3.50.0, not the pinned 3.50.2).
- **[#211](https://github.com/shabibmr/shehnat/pull/211) (shipment milestones) is in.** It merged into `manual-test` as `0042b962` and is included here. The investments timeline (IR-09.02) builds on it.
- **[#193](https://github.com/shabibmr/shehnat/pull/193) and [#204](https://github.com/shabibmr/shehnat/pull/204)** touch the same files and conflict with `manual-test`. Record one decision each (IR-01.04).
- **`main` and `manual-test` have drifted apart:** 231 commits only on `main`, 190 only on `manual-test`, 30 conflicting files. Sync once after the pilot review (IR-01.09) and again before acceptance (IR-18.02).
- Read `AGENTS.md` and the CI policy at the selected head. Read source and tests, not only PR descriptions. Never overwrite newer identity, session, money, paging or recovery fixes with older redesign code.

### 2.1 Older redesign (#188): decide once per feature

[#188](https://github.com/shabibmr/shehnat/pull/188) (`38229059`, open draft) already has candidate code for most of this redesign: 71 files, about 5,400 added lines, 24 of the files tests. Decide **port** or **drop** for each row before anyone rebuilds that feature. Do not merge it whole, and do not close or change it without the owner's approval. The per-file comparison is in [the C0 record](C0_BASELINE_RECONCILIATION.md).

| Feature | Candidate code in #188 (`lib/`) | Candidate tests (`test/`) | Decision |
| --- | --- | --- | --- |
| Navigation (IR-03) | `screens/shell.dart`, `router/` | `investor_navigation_test`, `router_test` | Open |
| Sign-in (IR-04) | `screens/auth_pages.dart` | `auth_onboarding_test` | Open |
| Verification (IR-05) | `features/kyc/presentation/` | `kyc_widget_test` (`kyc_journey_test` is already identical) | Open |
| Home (IR-06) | `features/home/presentation/home_overview.dart` | `home_presentation_test` | Open; #216 is current |
| Explore (IR-07) | `features/discovery/presentation/opportunity_widgets.dart` | `opportunity_presentation_test`, `discovery_widget_test` | Open; #215 is current |
| Investing (IR-08) | `features/participation/presentation/contribution_review_widgets.dart` | `contribution_review_experience_test` | Open |
| Investments (IR-09) | `features/portfolio/presentation/recorded_investment_journey.dart` | `investment_journey_experience_test` | Open; compare with #211 |
| Wallet (IR-10) | `features/wallet_statement/presentation/recorded_transaction_tracker.dart` | `recorded_transaction_tracker_test`, `investor_recovery_experience_test` | Open |
| Inbox (IR-11) | `features/notifications/presentation/inbox_delivery_card.dart`, `features/activity/presentation/recorded_account_activity_row.dart` | `notification_activity_experience_test` | Open |
| Account (IR-12) | `features/profile/presentation/profile_identity_facts.dart`, `local_appearance_preferences.dart` | `profile_privacy_experience_test`, `local_appearance_preferences_test` | Open |
| Equity (IR-13) | `features/equity/presentation/` | `equity_experience_test` | Open |
| Guide (IR-14) | `features/guide/` | `guide_learning_test`, `investor_companion_test` | Open |
| Demo learning (IR-15) | `demo/demo_learning.dart` | `demo/demo_learning_test` | Open |
| Shared widgets (IR-02) | `widgets/investor_dimensions.dart`, `investor_financial.dart`, `trade_art.dart` | `investor_dimensions_test`, `experience_accessibility_test`, `ux17_read_safety_test` | Open |

## 3. Target information architecture

Visible navigation is **Home / Explore / Investments / Wallet / Account**; internal paths, guards, deep links, selected branch and versioned queries remain compatible. Preserve existing URLs for bookmarks, notifications and browser refresh/back. Design names are display strings only, not a reason to rename domain identifiers or API endpoints.

| Destination | Existing routes / related workflow | Default presentation | Secondary / progressively disclosed |
| --- | --- | --- | --- |
| Welcome, sign-in, registration | /welcome, /login, /register | approved brand, Google and email/password sign-in with forgot-password (POL-01), account creation, safe session restore/retry | consent/privacy references, provider/error states; no phone code, PIN or biometrics (deferred by POL-01) |
| Verification | /kyc, /kyc/status | guided steps: personal, address, financial, evidence, legal, review; current status/correction | submitted records, evidence state, revisioned terms, reviewer reasons |
| Home | /home | current-account greeting; available balance + permitted actions; investment snapshot; one next-action/notification and concise opportunities | detailed holds, contribution records, statements, activity in their respective destinations |
| Explore | /shipments | browsable, comparable opportunity cards with named trade, route, minimum, planned cycle and authoritative progress | search/category/origin/destination filters and pagination; amount/quantities and financial detail accessible |
| Opportunity | /shipments/:id | trade-specific art, opportunity title/route, funding, min/cycle, risk, calculate/invest actions | deal amount, trade quantities with units, expected sales/cost, margin, broker/Treasury terms, approved logistics/documents and risks |
| Participation | /shipments/:id/invest | amount > review exact current terms > required risk/terms consent > submit > recorded result or recovery | full calculation, approved version, receipt, retry same intent only; separate permission/limits errors |
| Investments | /portfolio; /portfolio/:id?versionId=… | active/completed/other filters; current owned capital and authoritative recorded returns; individual progress | contribution/refund, historical version, shipment records, timeline, quantities/operations, posted settlement details |
| Wallet | /wallet; /wallet/add; /wallet/withdraw | balance, holds and add/withdraw actions above activity; guided deposit/withdrawal | distinct request histories, journal/statement filters, exports, receipts and actual states |
| Account | /profile; /profile/bank-accounts; /profile/documents; /profile/notifications | identity/verification, bank accounts, documents, inbox, preferences, demo entry/exit | legal revision and evidence history; restricted/delivery distinctions and support references |
| Equity | /profile/equity; /profile/equity/capital; /profile/equity/treasury | visible only on server-authorized accounts; own authoritative equity data | capital history, posted Treasury distributions and approved documents; never infer valuation/ownership |
| Guide / learning | candidate /profile/guide in #188, not baseline | reuse reviewed contextual learning after reconciliation; separate from financial execution | editorial and locale approval prior to publication; no unsupported financial advice |

A verified count of 21 runtime GoRoutes is not a count of completed features: all AUTH-01–06, REG-01–12, DASH-01–07, SHP-01–15, INV-01–08 (logical), WAL-01–11 and EQ-01–12 remain mapped. Correct stale navigation/catalogue documentation from actual router without creating invalid routes. No mock-only action or fabricated functionality in production.

### Personas and state-driven hierarchy

- First authenticated user: meaningful welcome, required verification CTA or existing first-home Demo invitation; can explore only where current server contract permits. No financial actions bypass KYC.
- KYC incomplete/correction/pending/rejected/restricted/approved but inactive: a single contextual action and actual review instructions, no invented approval. Keep exact server outcomes. Rejection is not equivalent to a temporary loading state.
- Verified, empty account, active investor, fully/partially settled investor, suspended/withdrawal restricted and equity-authorized investor: show correct owned data and next action; no empty placeholder for failed/unloaded records.
- Each screen has initial loading, refreshing, ready, empty, partial/paginated, transient offline/service error, denied/revoked, malformed/changed projection, restriction/gate closed and command-pending/unknown-result states as applicable. Denied/revoked/invalid ownership clears data rather than retaining stale amounts; only explicitly classified transient read failures may preserve a clearly labelled valid snapshot. Existing server rules win.
- Demo runs after actual authentication; keep existing first-home invitation, profile switch, clear local practice indicator, account-scoped namespace, reset confirmation and exit. Never mix balances, permissions, documents, commands, actual restrictions or receipts between demo and live. Record known cross-tab last-write-wins limitation until separately authorized, proven fix.

## 4. Visual design and 2.5D motion

The [light screen contract](LIGHT_THEME_SCREEN_SPEC.md) records the two approved visual directions. Establish common component hierarchy before refactoring screens. Reuse semantic Shehnat tokens and existing Material 3 / material_ui architecture: original logo unchanged; approved Light palette #06503A primary, #043B2B signature, #BD9E41 accent, #F7F8F5 canvas, #FFFFFF surface, #202923 ink, #66736B muted, #DCE3DD border and existing distinct status tokens. Use existing Manrope/Inter/IBM Plex Sans Arabic typography resources; tabular figures, LTR amount/identifier isolation, logical RTL geometry, 8px rhythm, 16px compact gutters, 24px panel padding where space permits, 44px minimum touch targets, 48px standard primary controls. Existing Light/Mint and approved alternative appearance behavior must remain; the light theme is the approved reference, not permission to delete other supported themes. No app-wide shared package changes without owner coordination; prefer Investor-owned compositional adapters.

The 9 generated reference illustrations in the committed transparent WebP atlas support context-specific artwork: ship, coffee, rice, wallet, calculator, global shipment tracking, verification, document upload and confirmation. This planning asset is under docs only and not added to pubspec, bundle or live app. Prepare individual alpha-clean, compressed production assets with original aspects, documented provenance and visual review (including edges, small sizes, correct semantics and contrast on all supported surfaces). No illustrated image is a real current ship, approved commodity quantity, official document, certification, actual financial result or guarantee. Map unknown categories to neutral trade art. Preserve approved photography if applicable. No new brand logo, third-party commercial asset, external loading/tracking network or artwork-generated text.

Motion: short, purposeful, native Flutter transitions. Recommended initial targets 150–250ms controls/navigation micro-transitions per Modern v2; 400–800ms once-per-entry 2.5D scene transitions as candidates for product/reduced-motion review. Explain loading only as indeterminate until authoritative progress exists. Funding displays server progress and never animates an invented percentage. Shipment motion represents an illustrative scene, not location or delivery ETA. Upload feedback uses actual local/transport/server status; success illustration only after validated outcome. No looping decoration, count-up wallet values, celebration of unconfirmed/loss/restricted financial outcomes, animation blocking risk copy/controls or replaying commands. For OS reduce-motion or local preference, render static final states without removing information; stop/cancel on background/disposal or session change. Use actual reduced-motion API and native animation primitives first, no new runtime library unless justified and separately reviewed; check bundle size before acceptance; performance measurement is Phase 2.

## 5. Engineering strategy and execution order

Use the pinned Flutter 3.50.2, GoRouter, flutter_bloc and the existing layers. Presentation code derives labels and order, never new money figures. Every step produces working code, tests and evidence.

### 5.1 Order of work

```mermaid
flowchart TD
  F[Fix PR 214 - done] --> M[Land PR 211 - done]
  M --> G[Bring PRs 214, 215 and 216 into the integration branch - done]
  G --> S[Split pages.dart and the text file: IR-01.07, .08 - done]
  S --> H[Finish Home: IR-06]
  S --> E[Finish Explore and Details: IR-07]
  D[Decide PR 188 per feature: IR-01.03] --> H
  D --> E
  H --> V[Owner reviews the real Home and Details]
  E --> V
  V --> Y[Sync with main: IR-01.09]
  Y --> A[Stream A: IR-04, 05, 12]
  Y --> B[Stream B: IR-08, 09, 13]
  Y --> C[Stream C: IR-10, 11]
  Y --> Q[Stream D: IR-14, 15]
  A --> X[Whole-app checks: IR-16.06, 17.04, 17.06]
  B --> X
  C --> X
  Q --> X
  X --> Z[Acceptance: IR-18]
```

1. **Split after the pilot branches are in, not before.** #211 and #215 both edit `pages.dart`; splitting first would make each of them conflict. The rest of the foundation work (IR-02, IR-03, IR-17.01–.03) runs alongside.
2. **The owner reviews the real Home and Details before any stream starts.** Reading, test data and test design may start earlier.
3. **The backend part of IR-05.07 (ID expiry) should start early.** It needs its own backend PR and would otherwise hold up Stream A.
4. **A missing decision or backend feature blocks only its own task.** Record who owns it and carry on.

### 5.2 Streams, branches and files

| Stream | Branch | Tasks | Files it owns |
| --- | --- | --- | --- |
| Foundation | `redesign/foundation` (#214) | IR-01, 02, 03, IR-17.01–.03 | `router/`, `screens/shell.dart`, `theme/`, `widgets/` except the two Explore cards, `money.dart`, `assets/redesign/`, `pubspec.yaml` |
| Pilot Home | `redesign/home` (#216) | IR-06 | `features/home/`, `participation/home_page.dart` |
| Pilot Explore | `redesign/explore` (#215) | IR-07 | `features/discovery/`, `participation/shipments_page.dart`, `shipment_detail_page.dart`, `widgets/opportunity_card.dart`, `widgets/card_quantities.dart` |
| A | `redesign/onboarding-account` | IR-04, 05, 12 | `screens/auth_pages.dart`, `screens/investor_pages.dart`, `features/authentication/`, `features/kyc/`, `features/profile/`, `features/documents/`, `registration/` |
| B | `redesign/investment-journeys` | IR-08, 09, 13 | `features/participation/`, `features/portfolio/`, `features/equity/`, `participation/invest_page.dart`, `portfolio_page.dart`, `investment_detail_page.dart`, `shipment_timeline.dart` |
| C | `redesign/wallet-activity` | IR-10, 11 | `features/top_up/`, `features/withdrawal/` (including bank accounts), `features/wallet_statement/`, `features/notifications/`, `features/activity/`, `participation/wallet_page.dart` |
| D | `redesign/experience-quality` | IR-14, 15, 16.06, 17.04, 17.06 | `demo/`, `widgets/investor_companion.dart`, shared test data |
| Integration | `feat/investor-illustrated-redesign` (#212) | CO-1–3, IR-18 | `app.dart`, `participation/pages.dart`, `journey_page.dart`, `participation/data.dart`, trackers |

- IR-01.07 and IR-01.08 are in place: streams B and C no longer share a screen file, and each stream has its own text file in `l10n/` (`home_strings.dart`, `explore_strings.dart`, `account_strings.dart` for A, `investment_strings.dart` for B, `wallet_strings.dart` for C, `demo_strings.dart` for D). Only the integration owner edits `common_strings.dart`, `investor_strings.dart` and `pages.dart`.
- Foundation files pass to the integration owner after the freeze (CO-2). A stream that needs a change there sends a small patch to that owner.
- `money.dart` belongs to the Investor app. `production/packages/shehnat_ui` is also used by the Deal Broker app, so a change there needs separate agreement.
- Child branches merge only into the integration branch, one at a time, with the combined tests run each time. No force pushes, and no child merges straight into `manual-test` or `main`.
- Names of people are recorded when work starts; this table assigns roles only.

### 5.3 Demo mode

Demo is a mode inside the real app, after sign-in. It is not a second login and not the old `Demo/` prototype. Each feature owner builds and tests both modes (screen gate G1) with the same screens and wording. Only the data behind them differs: demo uses labelled made-up records and simulated receipts, and can never reach a real balance, document or command. Stream D owns the shared demo tools and the final comparison. Record real differences instead of calling them complete.

### 5.4 Checkpoints and evidence

| Checkpoint | Passed when |
| --- | --- |
| C0 — baseline | IR-01.01–.06 done; baseline passes on Flutter 3.50.2; every #188 row decided |
| C1 — foundation | #211 and the three pilot branches are in the integration branch; files are split; IR-02, IR-03 and IR-17.01–.03 done; shared parts frozen (CO-2) |
| C2 — pilot review | Home and Details pass the screen gate; the owner has reviewed the real screens |
| C3 — streams | `main` is synced first; then each stream merges as it passes, with the combined tests run each time |
| C4 — whole app | All streams are in; IR-16.06, 17.04 and 17.06 done; no serious fault open |
| C5 — acceptance | IR-18 complete. Approval, merge, staging and release are separate owner decisions |

**CI:** PRs into `manual-test` or into these branches do not start the Investor workflows, so a child PR with no failing checks has simply not been checked. Until that changes, run analysis and the full suite locally on the exact commit and record it. [#213](https://github.com/shabibmr/shehnat/pull/213) would add extra checks on the owner's Mac mini; its own checks passed at last look and it is waiting for a merge decision. Extra checks never replace CI Policy V2: final acceptance still needs all three platform builds on the exact, synced commit. Never count a skipped or deferred check as a pass.

## 6. Critical financial / trust invariants

| Area | Required behavior and regression |
| --- | --- |
| Money | Use precise cents, validated parsing, existing currency/rounding rules. Distinguish available wallet balance, held amounts, gross/net contributions, recorded paid capital, returned capital and posted profit/loss. No fake totals from paginated data, no double counting, no valuation or annualized rate from an estimate. Mask appropriate sensitive balances consistently. |
| Listings and calculator | Approved listing revision, amount, quantities and units remain accessible. Profit pool percentage is share of net profit allocated amongst contributions, not personal ROI. Distinguish forecast, loss scenario and authoritative posted outcomes. Reuse existing approved scenario engine including ordinary/shareholder loss, deposit waiver, reserve/service fees and exact rounding; do not replicate policy with the mock's illustrative +8%/−10%. Validate minimum, balance, remaining funding, amount and terms. |
| Participation | Maintain server account/party/listing version checks, reviewed consent, stable idempotency key, durable saved intent, exact same-key retry, immutable receipt and cross-tab command lock. Unknown outcomes show recovery, never a second command. A changed listing/terms/quantity invalidates prior review. |
| Deposits | Distinguish approved instructions/reference, proof selection/upload, staff verification, wallet credit, rejection and reversal. Avoid sample bank details in live UI. Current known upload issue in demo is a test target; validate both authenticated demo and approved normal fixtures for file selection, format/size, duplicate/unknown upload, session isolation and appropriate retry. No live transfer or provider activation. |
| Withdrawals / bank | Verified owned beneficiary selection, requested amount, internal hold, independent approval, restriction, release and external payment are distinct. Preserve bank proof and ownership, page/read fencing, review/confirm, exact same-key retry, immutable receipt and blocked withdrawals for restricted/suspended users. |
| KYC and documents | Required fields, allowed file validation, vetted evidence, owned metadata/recovery, current application revision, confirmed submission versus approval, correction, legal consent versions and server access guards preserved. No storage of real KYC data in UI-only preferences, previews or screenshots. |
| Portfolio/equity | Use authoritative versioned holdings, separate operational milestone from posted settlement, only own valid records and actual producer output. Equity restricted by current server entitlement. No implied treasury capital valuation, reserve distribution or incomplete settlement. |
| Security | Session identity changes/revocations/logouts/refresh clear all scoped state, including modal/recovery/calculator inputs and background async results. No direct role/authorization bypass, demo leakage, raw error/secret/PII disclosure, fabricated approval or financial switch. |

## 7. Test, review and evidence gates

**Required technical evidence**: exact source SHA, current common-base/source branch, applicability and selected/deferred platforms according to repository CI policy; lockfile and strict analyzer, Flutter unit/widget/architecture/config/security tests, existing backend API drift/DB/security/financial tests as applicable, failure diagnostics and executed counts, artifact/hash references. No dummy commits or reruns for already-passed unchanged work; no skip CI. For ordinary draft iteration select exactly one platform using CI Policy V2 first-parent ordinal and affected scope; exceptions require all three. The prior PR #131/#139 exceptions do not apply here. At batch completion synchronize latest integrated main and intended target, verify branch protection (historical 403 is not proof) and all applicable actual exact-head Web/Android/iOS gates before any separately authorized ready/merge. Keep draft until authorized. No bypass; retain mandatory consolidated browser batch policy (10-merged-PR cadence), signing, physical-device and staging UAT gates.

**Visual matrix**: Light and all existing supported themes, 320/360/390/430 logical-width handsets, 768 and 840 threshold tablet/rail, 1024, 1200 and 1440 desktop, portrait/landscape/short height; 100%, 150%, 200% text; long currency values. Existing right-to-left tests must keep passing; new Arabic or RTL review is Phase 2 (POL-17). Each feature runs the short version in the register's screen gate; the full matrix runs once on the whole app. Keyboard focus/Tab/back, pointer/touch, screen readers (TalkBack/VoiceOver), contrast, accessible names/announcements, no clipped actions or horizontal overflow. Preserve protected browser history/deep links and tab restoration. Cross-check candidate golden captures with approved design; validate actual rendering, not HTML/prototype or synthetic concept as acceptance. Do not update goldens merely to hide failures. Document exact device, viewport, theme, locale and revision.

**Journey tests**: user personas from §3 and all product logical screen IDs, including null/unknown/error and stale/paginated states. Run login/session restore/revocation/logout, KYC upload/consent/revision correction, demo enrollment/reset/exit isolation, discovery/filters/paginate, opportunity disclosure, calculator positive/negative/zero loss/cap/exact-cent, contribution review/replay/timeout/stale terms/double submit, verified wallet deposit proof/history, withdrawal hold/recovery, statements/download, portfolio version/milestone/returns, inbox counts and own equity checks. Test denied and cross-account access. Use disconnected fixtures, test Firebase/options or isolated disposable backend where allowed; no live money or staging writes. Keep prior #188 candidate tests and #210/#211 regression evidence when compatible.

**User acceptance**: proposed observable criteria (owner to ratify before measuring, not existing SLO): five representative synthetic persona users can locate available balance and next action immediately; find an opportunity, distinguish profit pool from personal return, locate risk and calculate without guidance; complete directed KYC/deposit/withdrawal/participation recovery tasks without losing current state; locate historical records and correct verification status. Record success/task time/missteps and qualitative findings; target 90% successful task completion after refinement, with zero critical misunderstanding of financial amount, account, risk, outcome or permission. Compare against baseline on same test fixture and device. Record app asset sizes. Render, scroll, memory and startup measurement and any performance budget are Phase 2 by owner instruction; here, only fix visible slowdowns. All critical accessibility/security/financial defects block acceptance; any genuine unresolved policy/provider dependency stays visibly recorded.

**Release boundary**: independent design, product, compliance/Sharia wording, backend contract, engineering and UAT acceptance required. No unauthorized merge, deployment, staging write, live migration, release signing or financial gate activation; user must separately authorize these actions. Record exact blockers, ownership and required decision in Issue #93 and scoped trackers after verification, rather than silently closing required functionality.

## 8. Definition of done per task

A task is done when its "Done when" line in the register is true, the screen gate passes and the relevant keep-working rows still pass. Each checked task must link the actual implementation/reuse commit and file, mapped UX and original requirement IDs, verified baseline, test name/run/source SHA and outcome, design capture/approval where relevant, any retained dependency, and non-regression evidence. Candidate ≠ implemented ≠ verified ≠ merged ≠ staging accepted. If a requirement depends on missing policy/producer, preserve its original ID and use the existing gated state; file a precise request with owner and acceptance contract without adding an invented feature. This plan, assets and mock values alone do not satisfy a single engineering acceptance gate.

**Next step:** finish Home and Details for the owner's review.
