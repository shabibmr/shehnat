# SHEHNAT Investor — illustrated, user-centric redesign implementation plan

**Status:** Planning / draft; implementation and acceptance not started in this branch.  
**Owner design direction:** 23 December 2026 — simplify Investor UX, retain complete functionality, adopt the approved light-theme Home and Opportunity Details concepts and the emerald/gold/ivory 2.5D illustration direction.  
**Development branch:** `feat/investor-illustrated-redesign`  
**Integration target for this draft:** `manual-test` at `f76ca777c22aefd09c236babdbad46c78f71d8eb` (PR #210 deal amount and quantities transparency already integrated).  
**Main observed:** `93cf8c11c57db42eedb43f6669c12423ff6aeb92` (PR #118 merged). This is not an assertion that manual-test is release-accepted or contains current main.  
**Platforms:** Flutter Web, Android and iOS; native and web parity are mandatory.  
**Execution register:** [118 tasks — 108 original implementation/acceptance + 10 coordination](TASK_REGISTER.md).  
**UI design contract:** [Light theme screen specification](LIGHT_THEME_SCREEN_SPEC.md); [illustration atlas](assets/shehnat-illustration-atlas.webp).

## 1. Objective and non-negotiable scope

The Investor app should feel like a trusted consumer investment product, not an operations dashboard. An investor should immediately know available money, owned investment progress, recorded returns and the next permitted action. The app should reveal trade and ledger detail on demand rather than remove it.

1. Preserve the full platform target and all original requirements. At the pinned manual-test baseline, direct row counting verified **71 distinct logical product screen requirements**, **18 Investor parents**, **134 distinct audit findings**, and **21 GoRoute declarations** (static catalogue contains 20 entries; /profile/documents is a live route missing from the static list). The logical IDs are not the same as runtime screen IDs. Reconcile actual source and current producer contracts; never reduce, close, or silently reclassify existing items.
2. Retain existing functionality, approved disclosures, versioned financial rules, authorization gates, immutable receipts, exact-cent amounts, stored-intent recovery, session generation and branch history.
3. This PR is a presentation-led planning branch. No production source, API, backend, migrations, ledger, secrets, CI configuration or financial rule changes are included in this initial checkpoint. Missing functionality is recorded separately with its existing ID and authoritative owner; do not invent frontend financial producers.
4. Keep [AGENTS.md](../../../../AGENTS.md), [CI Policy V2](../../../../docs/development/CI_POLICY_V2.md), [product navigation specification](../../../../docs/investor-app/navigation-and-screen-specification.md), [TASKS.md](../../TASKS.md), [COMPLETION_PLAN.md](../../COMPLETION_PLAN.md), [FINDINGS_REGISTER.md](../FINDINGS_REGISTER.md), [logical reconciliation](../LOGICAL_SCREEN_RECONCILIATION.md), [B12 screen audit](../B12_SCREEN_AUDIT.md), [release acceptance](../RELEASE_ACCEPTANCE.md) and [Issue #93](https://github.com/shabibmr/shehnat/issues/93) authoritative. New IR IDs augment, not replace, the existing IDs. All requirements remain required; sequence reflects dependencies, not reduced scope or delivery dates.
5. Preserve the full legal/compliance policy (including existing Sharia approvals and all unactivated financial gates); changing product presentation does not alter approved terms. No dark-pattern pressure, guaranteed returns, promotional urgency, misleading financial projections or pretend account data in the live context.

## 2. Baseline reconciliation and coordination — first executable work

- [Existing redesign PR #188](https://github.com/shabibmr/shehnat/pull/188) remains open and draft on `feat/investor-user-centric-ux`, observed head `382290596d73b0048795eabd07c99ad90e612bce`, original base `b47e1b5668fae603325da109dc0b9503099ec044`. Git compare manual-test to that head returned diverged: prior candidate 34 commits ahead / 82 behind; 71 changed files. Its [UX-01–18 implementation matrix](https://github.com/shabibmr/shehnat/blob/382290596d73b0048795eabd07c99ad90e612bce/production/investor/docs/UX_REDESIGN_IMPLEMENTATION.md) and [acceptance matrix](https://github.com/shabibmr/shehnat/blob/382290596d73b0048795eabd07c99ad90e612bce/production/investor/docs/UX18_ACCEPTANCE_MATRIX.md) contain substantial candidate code and unexecuted/stale evidence. **Reuse verified, compatible implementation rather than duplicate it.** Inspect commits, review comments, acceptance and current matching code before porting. No wholesale merge, cherry-pick, force merge, deletion, retarget or closure of #188 without a reconciled plan and owner authorization. This PR is not a claim that #188 work is absent or accepted.
- Coordinate [#211](https://github.com/shabibmr/shehnat/pull/211) (shipment milestone timeline; overlapping participation/pages.dart, new timeline and tests), [#193](https://github.com/shabibmr/shehnat/pull/193) (manual-test checks and Investor source overlaps), [#204](https://github.com/shabibmr/shehnat/pull/204) (main transparency implementation) and merged #210. Other currently open PRs can change; refresh actual PR list/write sets before each relevant batch.
- Create a three-way requirement/producer matrix: pinned manual-test implementation; current main implementation; #188/other retained candidates. Classify each as compatible reuse, already present, actual missing presentation, independently provable defect, backend/policy dependency, or conflict requiring coordination. Never overwrite newer identity/session/finance/pagination/recovery fixes with stale UX work. Track exact file, commit, tests and disposition.
- Read current AGENTS instructions and CI policy at the selected head and latest main. Read all existing scoped acceptance records and reconcile original logical IDs, original candidate UX-01–18 and new IR tasks. Inspect source and tests, not PR descriptions alone. Preserve [Modern Light v2](../../../../docs/design-system/modern-v2/README.md), shared Shehnat UI and existing supplied logo. Record any divergence from this plan before engineering work.
- Take baseline runs/captures only after checking existing exact-head CI; do not rerun passing unchanged work unnecessarily. Record baseline fixture, theme, locale, viewport, scale, route, SHA, workflow/job IDs, failing steps, latency/package sizes. A manually tested branch is not formal release acceptance.

## 3. Target information architecture

Visible navigation is **Home / Explore / Investments / Wallet / Account**; internal paths, guards, deep links, selected branch and versioned queries remain compatible. Preserve existing URLs for bookmarks, notifications and browser refresh/back. Design names are display strings only, not a reason to rename domain identifiers or API endpoints.

| Destination | Existing routes / related workflow | Default presentation | Secondary / progressively disclosed |
| --- | --- | --- | --- |
| Welcome, sign-in, registration | /welcome, /login, /register | approved brand, Google sign in, account creation, safe session restore/retry | consent/privacy references, provider/error states; no unsupported login/password/PIN features |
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

Motion: short, purposeful, native Flutter transitions. Recommended initial targets 150–250ms controls/navigation micro-transitions per Modern v2; 400–800ms once-per-entry 2.5D scene transitions as candidates for product/reduced-motion review. Explain loading only as indeterminate until authoritative progress exists. Funding displays server progress and never animates an invented percentage. Shipment motion represents an illustrative scene, not location or delivery ETA. Upload feedback uses actual local/transport/server status; success illustration only after validated outcome. No looping decoration, count-up wallet values, celebration of unconfirmed/loss/restricted financial outcomes, animation blocking risk copy/controls or replaying commands. For OS reduce-motion or local preference, render static final states without removing information; stop/cancel on background/disposal or session change. Use actual reduced-motion API and native animation primitives first, no new runtime library unless justified and separately reviewed; test battery/performance and bundle size before acceptance.

## 5. Engineering strategy and execution order

Use the existing Flutter SDK pin (README: Flutter 3.50.2; confirm toolchain/lock before work), GoRouter, flutter_bloc and existing clean boundaries. Split large screen composition only when it reduces coupling without changing command behavior. Keep domain/data/transport authoritative; presentation-only adapters derive labels and hierarchy, not new monetary truth. Each group must produce real source, behavioral regression tests and evidence, not documentation-only completion.

1. **IR-01** baseline/reuse and coordination inventory; run IR-02 design/assets and IR-03 shell/navigation in parallel where the shared contracts are agreed.
2. After foundation contract freeze, implement **IR-06 Home and IR-07 Explore/Opportunity Details** in parallel on independent scoped branches. Preserve existing authentication/KYC and financial contracts. Present the implemented screens for owner approval before broad rollout.
3. After approval, parallelize **IR-04/05/12 (A), IR-08/09/13 (B), IR-10/11 (C), IR-14–17 (D)** using the branch, dependency and ownership model below. IR-15–17 standards, fixtures and regression requirements apply from foundation onward; do not defer accessibility or Demo parity to the end.
4. Integrate increments under the checkpoints and execute cross-stream tests without duplicating existing implementations.
5. **IR-18** whole-app acceptance and reconciliation: all existing and coordination IDs, exact-head CI including platform-specific requirements, independent product/design/compliance review, real-device tests and staging UAT under separate approval. Do not mark ready/merge just for a visual review.

Composition target (subject to verified existing file ownership):

- `lib/screens/shell.dart`, `lib/router/app_router.dart`, `lib/router/screens.dart`: stable paths, adaptive shell, guards and catalog; display labels localized.
- `lib/theme/shehnat_theme.dart`, `lib/widgets/` and existing shared `production/packages/shehnat_ui`: token application, presentation layout, panels, amount/annotation, action groups, scene mapping, status/feedback and motion accessibility. No competing shared-package writes.
- `lib/screens/auth_pages.dart`, `lib/features/authentication/`, `lib/features/kyc/`, `lib/registration/`: retain session/legal/evidence BLoCs and commands, introduce guided composition.
- `lib/features/home/presentation/home_overview.dart`, `lib/participation/pages.dart`, `lib/widgets/opportunity_card.dart`, `lib/widgets/card_quantities.dart`, `lib/features/discovery/`: extract targeted view components and authoritative read states; protect #210 quantities/amount transparency and #211 timeline work.
- `lib/features/participation/`, `lib/participation/`: reuse calculator domain, version-pinned terms, immutable receipts, browser locks and persisted intents. Presentation binds exact validated values.
- `lib/features/portfolio/`, `lib/features/wallet_statement/`, `lib/features/top_up/`, `lib/features/withdrawal/`, `lib/features/activity/`, `lib/features/notifications/`, `lib/features/profile/`, `lib/features/documents/`, `lib/features/equity/`: reorganize read/history/action layouts and verified state-specific views. Treat current main/branch contracts as decisive; no unsupported backend fallbacks.
- `lib/demo/`, `lib/l10n/`, `test/`, `test/visual/modern_light_capture.dart`: retain account-scoped isolation, typed copy, test fixtures, capture harness; add regression files where existing coverage is insufficient.

### 5.1 Parallel execution model and dependency graph

Parallelism is a controlled implementation strategy, not a change of scope or an authorization to merge, activate gates or skip acceptance. PR #212 is the single draft integration PR. Target `manual-test` for the existing owner visual workflow; reconcile latest main as well as the target before final engineering acceptance. Existing authentication/KYC/eligibility and financial contracts are mandatory for Home and Details; their entire visual redesign need not precede the first visual review.

```mermaid
flowchart TD
  B[IR-01: reconcile baseline and earlier PRs] --> D[IR-02: visual contracts and assets]
  B --> N[IR-03: navigation and shell]
  D --> F[Freeze shared contracts]
  N --> F
  F --> H[IR-06: Home]
  F --> E[IR-07: Explore and Details]
  H --> V[Owner review of implemented Home and Details]
  E --> V
  V --> A[Stream A: IR-04, 05, 12]
  V --> I[Stream B: IR-08, 09, 13]
  V --> W[Stream C: IR-10, 11]
  V --> Q[Stream D: IR-14, 15, 16, 17]
  A --> X[Integrated regression and parity]
  I --> X
  W --> X
  Q --> X
  X --> Z[IR-18: integration and acceptance]
```

The graph represents delivery gates, not a blanket ban on independently safe read-only reconciliation, fixture preparation or test design before an implementation gate. IR-02 and IR-03 can overlap once shared token/route interfaces are agreed; their acceptance is a joint prerequisite for the pilot. IR-06 and IR-07 may proceed concurrently after that freeze, with a coordinated card contract and single writer for shared files. **Stop before broad visual implementation until the owner reviews actual source-rendered Home and Opportunity Details.** IR-04/05 preparation can occur earlier, but redesigning them is not a prerequisite for the pilot; existing signed-in, restricted and demo behaviors must work unchanged.

After approval run at most four lead streams independently. Stream B may sequence or split its own discovery-dependent and historical/financial read work, but must serialize shared participation files; no assumption of unlimited workers. IR-15/16/17 standards and fixture work begin with foundation/pilot and continue in every feature; integrated parity, accessibility and performance verification must follow the respective feature changes.

### 5.2 Dependency ledger and task-level gates

All 108 original task IDs remain required. The following assigns all groups and establishes task-level edges; the detailed per-task producer/owner ledger is the deliverable of IR-P01, after source inspection. A range denotes all listed IDs within that range, not a requirement to finish unrelated tasks before safe independent work. An acceptance task depends on its applicable implementation tasks, including retained existing behavior. A missing authoritatively approved contract blocks only the affected path, not independently safe work; record its owner and continue the other streams.

| Group | Required inputs and task-level execution gates | Parallel assignment |
| --- | --- | --- |
| IR-01 | .01 precedes comparison/trace .02–.05 (parallel reads permitted); .06 consolidates .02–.05 and IR-P01/02 decisions | Foundation |
| IR-02 | .01/.02 specify tokens and components; .03/.04 asset preparation and meaning can overlap; .05 follows component/asset contract; .06 reviews reference direction, not the separate implemented pilot gate | Foundation visual owner |
| IR-03 | .01 maps routes; .02/.03 need agreed token/layout contracts from IR-02.01/.02; .04/.05 preserve existing guards and links; .06 verifies all before integration freeze | Foundation shell owner |
| IR-04 | .01–.05 after pilot review and foundation; .06 verifies auth/session invariants; existing auth/session contracts available before IR-06/07 | A |
| IR-05 | .01–.05 use current auth and KYC producer/validators; coordinate IR-04.02/.04; .06 exercises upload and mode parity, including IR-15 fixtures | A |
| IR-06 | .01/.02/.03 after foundation and current read/eligibility contracts; .04 shares IR-07.02/.04 card contract, not competing source; .05 routes to existing features; .06 full pilot persona/state tests | Pilot Home |
| IR-07 | .01/.02 follow current discovery contracts; .03/.04 use #210 accepted disclosure and #211 coordination; .05 preserves eligibility/current calculator entry; .06 verifies states. No dependency on completion of IR-08 or IR-09 to render the pilot | Pilot Explore |
| IR-08 | .01/.02 after IR-07 current-version handoff; .03–.05 retain exact-cent calculations and durable command/recovery contracts; .06 verifies financial and isolation cases | B |
| IR-09 | .01–.05 rely on approved owned versioned projections and #211 disposition; .06 tests historical/refund/settlement cases. Share participation composition with IR-08 through designated owner | B |
| IR-10 | .01–.05 depend on current wallet, owned-bank, proof and ledger contracts; .06 tests recovery/restrictions/negative paths and IR-15 fixtures; coordinate IR-12.02 for bank ownership | C |
| IR-11 | .01–.05 follow IR-03 routing/guard contract and existing inbox producers; .06 verifies recipient/session isolation; coordinate Home shortcut with pilot owner | C |
| IR-12 | .01–.05 coordinate IR-04.04, IR-05, IR-10 bank views and IR-13 authorized equity entry; .06 tests settings/identity; use current protected routes rather than block on other visual redesigns | A |
| IR-13 | .01 entitlement mapping before .02–.05; .06 verifies authoritative equity and role fences; coordinate IR-12 account access | B |
| IR-14 | .01 content inventory before .02–.04; .05 editorial/compliance approval before publishing; .06 verifies links/disclosures | D |
| IR-15 | .01/.02/.05 shared fixture/mode contract work begins in foundation and pilot; .03/.04 apply to each feature and isolation boundary; .06 verifies all integrated normal/demo journeys after respective work | D plus all feature owners |
| IR-16 | .01/.02/.04/.05 standards frozen with IR-02/03; .03/.06 run per feature and integrated across themes, locales, devices and text sizes | D plus all feature owners |
| IR-17 | .01/.02/.03/.05 shared motion/assets/state contract with IR-02; .04/.06 measure and regress each affected journey, then integrated candidate | D plus all feature owners |
| IR-18 | .01 reconciles all 118 IDs and original scope; .02/.03 require integrated exact-head candidate; .04 independent signoffs; .05 separately authorized staging UAT only; .06 records all blockers and separate release/merge authorization | Integration |

### 5.3 Proposed branches and ownership

These are branch assignments to create only when starting authorized implementation; this planning revision creates none. Branch from the latest accepted checkpoint of the master redesign branch, not from stale #188 or an independent copy of main. Use draft child PRs into `feat/investor-illustrated-redesign` or isolated local worktrees with equivalent recorded review/acceptance; only the integration owner may update the master redesign branch after applicable evidence passes. Preserve branch history, avoid force updates, and never independently merge children into `manual-test` or `main`. Use atomic fast-forward/expected-head-protected updates and recheck actual intersecting write sets before each integration. If the master head moves, refresh and reconcile rather than overwrite.

| Branch | Owner / deliverable |
| --- | --- |
| `redesign/foundation` | Foundation lead: IR-01–03, with allocated design/assets and shell sub-owners |
| `redesign/home` | Pilot Home lead: IR-06 |
| `redesign/explore` | Pilot Explore lead: IR-07 |
| `redesign/onboarding-account` | Stream A lead: IR-04, IR-05, IR-12 |
| `redesign/investment-journeys` | Stream B lead: IR-08, IR-09, IR-13 |
| `redesign/wallet-activity` | Stream C lead: IR-10, IR-11 |
| `redesign/experience-quality` | Stream D lead: IR-14–17 shared support, fixture and acceptance work |
| `feat/investor-illustrated-redesign` | Integration lead: PR #212, coordination tasks IR-P01–10 and IR-18 |

Roles are assignments to be recorded with actual owners during execution, not claims of available personnel. Feature branches have exclusive feature-local write sets. For these shared paths, one named writer at a time; other streams provide proposed scoped patches, interfaces, strings and tests for the designated writer rather than direct edits. When extracting a large shared file, integrate extraction with non-regression tests first, then distribute disjoint component paths. Do not create duplicate services, command paths or screen implementations.

| Shared paths (under production/investor unless stated) | Designated writer / coordination |
| --- | --- |
| `lib/router/app_router.dart`, `lib/router/screens.dart`, `lib/screens/shell.dart`, `lib/app.dart` | Foundation shell/integration owner; guard/route changes reviewed with A, C and D |
| `lib/theme/shehnat_theme.dart`, common widgets, illustration/motion/status primitives, asset manifest and pubspec | Foundation visual owner, handed to integration after freeze; D proposes quality changes; no shared package changes without separate coordination |
| `lib/features/home/presentation/home_overview.dart` | Home owner; inbox/activity/projection hooks from C, signed-in/demo inputs from A/D |
| `lib/widgets/opportunity_card.dart`, `lib/widgets/card_quantities.dart`, discovery widget contracts | Explore owner, coordinate Home and preserve #210 |
| `lib/participation/pages.dart`, shared participation data and shipment timeline composition | Integration owner (Explore during pilot, B after explicit handoff); coordinate #211, #204, #193, preserve #210 quantity/version semantics and saved-intent behavior |
| `lib/l10n/investor_strings.dart`, experience copy and common locale files | Designated localization owner (D after pilot); feature owners submit strings with approved meanings; no independent rewrites |
| `lib/demo/`, shared financial-scope/read-state adapters and common fixtures | D owns simulation infrastructure; authoritative session/financial adapter changes require owner review and existing producer contracts |
| `test/visual/modern_light_capture.dart`, shared test fixtures/router tests | Integration/quality owner; feature-specific tests remain with feature owner |
| `TASKS.md`, `COMPLETION_PLAN.md`, canonical findings, redesign register | Integration owner; stream leads provide evidence and disposition, no competing closure claims |

Refresh open PR inventory and actual intersections (including #188, #193, #204, #211 and merged #210) before assigning writes and before each commit/integration, not simply at kickoff. Preserve source, tests and existing branches; no status-only completion or wholesale replacement of newer fixes.

### 5.4 Demo Mode is a cross-stream requirement

Demo Mode remains an authenticated mode of the production Investor app, not a second login or the old `Demo/` prototype. Retain the first authenticated Home invitation and Profile switch. Each workstream must implement and test its screens in **both normal and demo modes**, using the same production presentation components, labels, navigation, layouts, illustrations and reduced-motion behavior. Existing mode-specific data and command adapters stay isolated rather than cloning separate UI or exposing real commands in demo. IR-15 owns shared simulation/fixture contracts, entry/reset/exit, mode fencing, and cross-mode acceptance; each feature owner owns its own parity tests.

| Scope | Normal mode | Demo mode |
| --- | --- | --- |
| Home/Explore/Details | Current authoritative owned/listing projections | Clearly labeled synthetic projections; same read states, layout and disclosure |
| Auth/KYC/account | Real authentication, eligibility, valid evidence workflow | Same authentication and original allowed demo entry; isolated synthetic evidence/status only where supported; no bypass of real gates |
| Calculator/participation | Existing validated rules and authorized command/receipt | Same approved calculation and presentation contracts; simulated commands/receipts isolated from real money |
| Investments/timeline/equity | Owned versioned holdings and recorded milestones/settlement; entitled equity only | Synthetic isolated records, labels and scenario entitlements; never infer live rights or GPS/ETA |
| Wallet/deposits/withdrawals | Owned balances, approved proof, holds, approvals and saved-intent recovery | Synthetic ledger/action adapters; proof selection/upload behavior tested without real evidence exposure, real transfer or staff approval |
| Inbox/guide/settings | Owned events and preferences, approved help | Synthetic events clearly labeled; mode/session reset cannot leak live data; same approved guidance |

For every changed screen record normal/demo fixture, current identity, route, theme, expected status, exact test and screenshots where applicable. Test errors, denied/revoked state, unknown results, mode switching and identity resets; ensure synthetic state, consent, saved intents, documents, balances and receipts cannot cross namespaces. IR-10/15 specifically reproduce the known deposit-proof issue in both modes. Do not use fabricated live values, staging writes, real money or unauthorized policy/provider changes. Record actual parity gaps rather than labeling unsupported behavior complete.

### 5.5 Integration checkpoints and CI evidence

| Checkpoint | Entrance / exit criteria |
| --- | --- |
| C0 — baseline | IR-01/IR-P01–04: pin current target/main/#188/overlap SHAs, map full scope, classify reuse and actual blockers, record current CI and known red baseline |
| C1 — shared contract freeze | IR-02/03 + IR-P05/07: agree token, asset, route, component, mode, fixtures, localization and write ownership contracts; reconcile cross-stream interfaces and confirm non-regression |
| C2 — pilot integration and owner review | Home and Explore candidates integrate without overwriting each other; exact-head normal/demo Light/Mint, narrow/wide, alternate themes, 200% text and reduced-motion evidence; owner reviews implemented Home/Details before broad rollout; usability approval is not financial or release acceptance |
| C3 — parallel delivery increments | After C2, A–D integrate independently as their scoped dependencies and tests pass. Recheck latest integration head, competing writes, applicable CI, canonical trace and normal/demo parity each time. Block only conflicting or unsafe changes; serialize shared-file edits, then run affected cross-stream regression tests |
| C4 — integrated whole-app candidate | All streams, shared contracts and IR-P01–09 evidence reconcile; execute cross-feature, normal/demo, accessibility, performance, command/recovery and session-isolation regressions; verify no unresolved critical defect or hidden residual |
| C5 — final acceptance | IR-18 and IR-P10: exact-head synchronized target/main evidence, CI V2 full platform acceptance, required browser cadence, independent product/design/compliance and device review, separately authorized staging UAT and explicit release/merge decision. Remain draft until separately authorized; do not count skipped final gates as passed |

At C0 verify actual workflow triggers for the intended integration and child PR targets. #210's PR report states that pull requests into `manual-test` run none of its checks, reports 648/648 local Investor tests with Flutter 3.50.0 (not the pinned 3.50.2), PG17/18 622 pass/7 fail/1 TODO (same failures reported on untouched manual-test on PG17), and incomplete real-backend/device/owner acceptance. This is reported prior evidence, not verified current acceptance. Investigate actual baseline and #193 fix evidence; distinguish pre-existing failures from redesign regressions and keep unresolved blockers open. Use permitted repository-enabled exact-head workflow or local/disposable verification when triggers are absent; obtain owner-approved CI workflow arrangements if mandatory hosted acceptance is otherwise unavailable. No assumption that child PRs automatically trigger CI, no workflow modifications or policy exceptions from this planning revision, no dummy commits/skip-CI, and no invented pass. Apply CI V2 one selected platform per ordinary applicable iteration and all platforms for exceptions/final acceptance; collect actual selected/deferred job results and exact candidate SHA. Keep consolidated browser policy, security/financial/API/DB applicability, branch-protection verification and UAT gates unchanged. Final readiness/merge requires separate authorization and the actual policy gate; if draft/manual-test cannot provide that gate, report blocked and seek explicit direction rather than mark ready or retarget.

For each integration record parent and candidate SHAs, source branch, intersecting path review, task IDs, analysis/tests and executed/selected/deferred jobs, fixture/screenshot IDs and blockers. A green child is not green integration: verify affected combined journeys on the new exact head and reuse unchanged evidence only when applicability and source identity are demonstrable. Re-evaluate the dependency graph when current authoritative producers or overlapping PRs change.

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

**Visual matrix**: Light and all existing supported themes, 320/360/390/430 logical-width handsets, 768 and 840 threshold tablet/rail, 1024, 1200 and 1440 desktop, portrait/landscape/short height; 100%, 150%, 200% text; long currency values, translations and Arabic/RTL test fixtures even if language production approval pending. Keyboard focus/Tab/back, pointer/touch, screen readers (TalkBack/VoiceOver), contrast, accessible names/announcements, no clipped actions or horizontal overflow. Preserve protected browser history/deep links and tab restoration. Cross-check candidate golden captures with approved design; validate actual rendering, not HTML/prototype or synthetic concept as acceptance. Do not update goldens merely to hide failures. Document exact device, viewport, theme, locale and revision.

**Journey tests**: user personas from §3 and all product logical screen IDs, including null/unknown/error and stale/paginated states. Run login/session restore/revocation/logout, KYC upload/consent/revision correction, demo enrollment/reset/exit isolation, discovery/filters/paginate, opportunity disclosure, calculator positive/negative/zero loss/cap/exact-cent, contribution review/replay/timeout/stale terms/double submit, verified wallet deposit proof/history, withdrawal hold/recovery, statements/download, portfolio version/milestone/returns, inbox counts and own equity checks. Test denied and cross-account access. Use disconnected fixtures, test Firebase/options or isolated disposable backend where allowed; no live money or staging writes. Keep prior #188 candidate tests and #210/#211 regression evidence when compatible.

**User acceptance**: proposed observable criteria (owner to ratify before measuring, not existing SLO): five representative synthetic persona users can locate available balance and next action immediately; find an opportunity, distinguish profit pool from personal return, locate risk and calculate without guidance; complete directed KYC/deposit/withdrawal/participation recovery tasks without losing current state; locate historical records and correct verification status. Record success/task time/missteps and qualitative findings; target 90% successful task completion after refinement, with zero critical misunderstanding of financial amount, account, risk, outcome or permission. Compare against baseline on same test fixture and device. Record median and tail render/scroll/memory, app asset sizes and startup under agreed device conditions; propose a performance budget after baseline measurement, do not assert measured gains prematurely. All critical accessibility/security/financial defects block acceptance; any genuine unresolved policy/provider dependency stays visibly recorded.

**Release boundary**: independent design, product, compliance/Sharia wording, backend contract, engineering and UAT acceptance required. No unauthorized merge, deployment, staging write, live migration, release signing or financial gate activation; user must separately authorize these actions. Record exact blockers, ownership and required decision in Issue #93 and scoped trackers after verification, rather than silently closing required functionality.

## 8. Definition of done per task

Each checked IR task must link the actual implementation/reuse commit and file, mapped UX and original requirement IDs, verified baseline, test name/run/source SHA and outcome, design capture/approval where relevant, any retained dependency, and non-regression evidence. Candidate ≠ implemented ≠ verified ≠ merged ≠ staging accepted. If a requirement depends on missing policy/producer, preserve its original ID and use the existing gated state; file a precise request with owner and acceptance contract without adding an invented feature. This plan, assets and mock values alone do not satisfy a single engineering acceptance gate.

**Initial execution instruction:** Start with IR-01 and compatibility reconciliation. Then implement the approved scoped Home and Opportunity Details using verified existing code and assets, with source/regression tests; present exact-head Light/Mint, narrow/wide and reduced-motion evidence for review before extending the pattern. Retain all 108 original additive tasks plus IR-P01–10 (118 total) and all canonical requirements. No child branch or broader rollout is required by the planning-only revision; create implementation branches at their authorized gate.
