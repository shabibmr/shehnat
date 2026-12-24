# Investor illustrated redesign — task register

**Status:** draft implementation with scoped verified evidence (24 December 2026). No task is accepted. Read with the [implementation plan](IMPLEMENTATION_PLAN.md) (order, owners, rules) and the [screen specification](LIGHT_THEME_SCREEN_SPEC.md).

**94 tasks:** the previous 88 (76 of the original 108, 9 new ones, and 3 coordination tasks replacing IR-P01–10) plus six owner-authorized component foundation tasks IR-02.08–13. The other 32 original tasks are not dropped: 27 became the [keep-working checklist](#keep-working-checklist) and 5 became the [screen gate](#screen-gate). [Where every old ID went](#where-every-old-id-went) lists them all. IDs are never reused or renumbered.

**Current status count:** 4 Pending · 14 In progress · 65 Implemented · 11 Verified (scoped) · 0 Accepted.

**How to read a row**

- Paths are under `production/investor/lib/` unless they start with `test/`, `docs/`, `assets/` or `production/`. Files marked † are created by the task named beside them or by IR-01.07.
- Screen IDs come from [LOGICAL_SCREEN_RECONCILIATION.md](../LOGICAL_SCREEN_RECONCILIATION.md), finding IDs from [FINDINGS_REGISTER.md](../FINDINGS_REGISTER.md). Naming a finding means the task touches it, not that the redesign closes it.
- Status is separate from the acceptance checkbox: **Pending** = no current redesign implementation evidenced; **In progress** = partial work or outstanding task-specific proof; **Implemented** = source/candidate is present, not all verification conditions established; **Verified** = named implementation scope has explicit exact-source evidence; **Accepted** = all task-specific Done when conditions, applicable screen/keep-working gates, and required owner decisions/acceptance pass. A Verified scope does not imply a route, package, platform, or release is accepted.
- To close a task, record the commit, test names and result, and screenshot where a screen changed. Tick it only when "Done when" is true **and** the screen gate and relevant checklist rows pass. All 94 checkboxes remain unchecked.

## Ten follow-on tasks (24 December 2026, `redesign/next-10`)

Branched from `redesign/finish` at `41872ad5`. Tests and documents only; no app code changed. Flutter 3.50.2, local: analysis clean, 1,039 tests passed. No hosted run. Nothing is accepted.

| Task | Done | Still open |
| --- | --- | --- |
| IR-09.06 | `test/holding_states_test.dart`: active, profit, loss, cancelled with refund, unavailable, not found and refused on the investment page | Late recovery: the server has no investor record (GAP-038) |
| IR-15.05 | Holding, failed-read and blocked-account states in `test/investor_states.dart`, used by newer tests | Older tests still build their own data |
| IR-17.06 | `test/network_resilience_test.dart`: offline first load, slow network, no answer and repeated retry on five screens, no command sent | Real slow networks and devices |
| IR-16.06 | `test/route_keyboard_sweep_test.dart`: 14 routes at two widths | VoiceOver, TalkBack, browser keyboard, focus order ([record](../ACCESSIBILITY_ACCEPTANCE.md)) |
| IR-17.04 | First frame compared with the untouched build: no visible difference | Screen-by-screen scrolling and transitions |
| IR-01.10 | 27 findings rechecked in the [findings register](../FINDINGS_REGISTER.md); performance instruction added to the decision register | Documentation recheck, not a code audit |
| IR-18.01 | Screens, findings, task IDs, old IDs and 18 parents reconciled ([record](../LOGICAL_SCREEN_RECONCILIATION.md)) | Screen dispositions there predate the redesign |
| IR-18.03 | Demo-data browser check at phone width ([record](../RELEASE_ACCEPTANCE.md)) | Other browsers, real devices, real sign-in |
| IR-18.06 | [Hand-over and rollback plan](../RELEASE_ACCEPTANCE.md) | Owner decision |
| CO-3 | Combined suite run, this register updated and merged into `redesign/finish` | Hosted run and owner acceptance |

## Integrated checkpoint (24 December 2026, latest)

This section is the current state. Where an older section below says something different, this one applies.

**Combined source:** `97b8cd2f5f8382576755b87790ca1cea31ce1442` = `a1072294` + #218 + #219 + the owner-chosen read-safety port from #188. The gallery branch was then merged at the owner's request in `0e0f3c1daaa02fcd708b27710b7f577d372b3879`; that commit has local checks only.

| Merged in this order | Commit | Source |
| --- | --- | --- |
| [#218](https://github.com/shabibmr/shehnat/pull/218) C0 reconciliation report | `63956d6b` | `764a93c4` |
| [#219](https://github.com/shabibmr/shehnat/pull/219) 17 regression cases | `5eacb009` | `4da15aa0` |
| Correction to two #219 test assumptions (Demo marker, pushed-route address); no assertion weakened | `83954dc8` | — |
| Untouched-baseline evidence | `12062ec0` | `698ddb5f` |
| Owner decisions on #188, #193 and #204 | `426a37ec` | `9c065fff` |
| Read safety: refused or invalid background reloads clear old data | `97b8cd2f` | `1fb0b4db` |
| Gallery acceptance checks and side-menu label fix | `0e0f3c1d` | `cf0fd31d` |

| Check | Source | Flutter | Result |
| --- | --- | --- | --- |
| [Run 51502781981](https://github.com/shabibmr/shehnat/actions/runs/51502781981): analyzer, 14 configuration tests, full Investor suite | `97b8cd2f` | 3.50.2, hosted | Clean; 14 and 832 passed |
| Same run: Chrome contribution-lock tests and web build | `97b8cd2f` | 3.50.2, hosted | 14 passed; built |
| Same run: Android debug and release builds, unsigned iOS release build | `97b8cd2f` | 3.50.2, hosted | Built |
| Same run: candidate screenshots | `97b8cd2f` | 3.50.2, hosted | 10 capture tests passed; no owner review of these images |
| Investor analyzer and 14 configuration tests | `0e0f3c1d` | 3.50.2, local | Clean; 14 passed |
| Investor suite, including 15 gallery acceptance tests | `0e0f3c1d` | 3.50.0, local | 851 passed; no hosted run |
| Deal Broker static analysis | `97b8cd2f` | 3.50.2, local | Clean |
| `shehnat_ui` static analysis (package unchanged since) | after #218 and #219 | 3.50.2, local | Clean |
| Deal Broker suite | content of `97b8cd2f` | 3.50.0, local | 233 passed |

| Task(s) | What the evidence shows |
| --- | --- |
| IR-01.01, .05, .06 | Untouched `manual-test` `0042b962` passed 700 tests on 3.50.2, and 346 "before" images exist on the owner's Mac. [Record](C0_BASELINE_RECONCILIATION.md). |
| IR-01.02 | A count of the trace table gives 71 distinct screens and 134 distinct findings, matching the logical screen record and the findings register with none missing or extra. |
| IR-01.03, .04 | Every #188 row, #193 and #204 has an owner decision. [Record](OVERLAP_DECISIONS.md). Closing #193 is a separate owner action and has not happened. |
| IR-01.09 | Stopped by the owner on 24 December 2026. `main` is not in this branch or in `manual-test`. A draft resolution is parked in [#220](https://github.com/shabibmr/shehnat/pull/220); do not run, test or merge it without the owner. |
| IR-02.06 | The owner approved the Home, Explore and Details pilot at `a1072294` ([C2 approval](https://github.com/shabibmr/shehnat/pull/212#issuecomment-8019062584)). Differences from the written specification are not listed yet. |
| IR-02.11 | The owner approved the catalogue at `a1072294`. The accessibility part is open: see the [freeze exceptions](COMPONENT_INVENTORY.md#catalogue-freeze-co-2). |
| IR-02.13 | Both apps analyse clean on 3.50.2. The Deal Broker suite has only run on 3.50.0; no hosted job runs it on 3.50.2 for this branch. |
| IR-03.06, IR-06.06 | The #219 matrices cover all 21 routes for signed-out, onboarding, restricted, verified and shareholder sessions, and six Home states in Normal and Demo. |
| IR-03.07 | Side-menu labels no longer break at 840, 1024 and 1200 px up to 200% text. Stays Implemented until a hosted run covers it. |
| CO-2 | The frozen list and its hashes are [recorded](COMPONENT_INVENTORY.md#catalogue-freeze-co-2). |

**Gates**

| Gate | State |
| --- | --- |
| C0 | Conditions met. No task is owner-accepted. |
| C1A | Verified; every shareable widget is still in its own file. |
| C1B | Not passed. Catalogue approved and frozen; IR-02.11 accessibility exceptions and pinned Deal Broker tests (IR-02.13) are open. |
| C2 | Owner visual approval granted at `a1072294`. |
| Main sync | Stopped by the owner; not integrated (IR-01.09). `manual-test` is the base. |
| C3 streams | Batch E (IR-08/09/13, [#221](https://github.com/shabibmr/shehnat/pull/221), `f05707bf`) and Batch D (IR-04/05/12, [#222](https://github.com/shabibmr/shehnat/pull/222), `39042e36`) are reviewed and merged. See the Batch D and E evidence below. |

### Batch D and E evidence (merged after `97b8cd2f`)

| Check | Source | Flutter | Result |
| --- | --- | --- | --- |
| Investor suite after Batch E | `f05707bf` | 3.50.0, local | 878 passed |
| Investor analyzer after Batch E | `f05707bf` | 3.50.2, local | Clean |
| Investor suite after Batch D | `39042e36` | 3.50.0, local | 953 passed |
| Investor analyzer after Batch D | `39042e36` | 3.50.2, local | Clean |

Neither commit has a hosted run. Implemented rows are not owner-accepted.

- **IR-04.07, IR-04.08** stay In progress: email sign-in, confirmation and reset are tested with fakes only. The owner must enable Email/Password in Firebase.
- **IR-05.07** is blocked on server PR [#217](https://github.com/shabibmr/shehnat/pull/217), released together with both apps.
- **IR-09.06** stays In progress: the server has no investor-level late-recovery record (GAP-038).
- **IR-13** screens EQ-02, 03, 05, 06, 08, 10 and 11 have no server data to show.

### Wallet, inbox, help and demo evidence (`39042e36` to `2c897cc1`)

| Work | PR | Local evidence | Not proven |
| --- | --- | --- | --- |
| Wallet and Inbox (IR-10, IR-11) | #223 | 972 tests passed, pinned analyzer clean; `test/wallet_inbox_test.dart`, `test/demo/demo_widget_test.dart` | No device or hosted-origin check; no live payment |
| Help and Demo (IR-14, IR-15) | #224 | 983 tests passed, pinned analyzer clean; `test/help_demo_test.dart`, `HELP_TEXT_REGISTER.md`, `DEMO_COMPARISON.md` | Wording not approved (IR-14.05); demo labelling undecided (IR-15.03); only newer tests use `test/investor_states.dart` (IR-15.05) |

## Component fixes, ID expiry and screen gate (24 December 2026, after `992ed122`)

All commits are local to this branch with `[skip ci]`; **none has a hosted run**. Local checks use Flutter 3.50.2.

| Work | Commit | Evidence |
| --- | --- | --- |
| Amounts stay whole, receipt references are 48 px, loading bar is still under reduced motion (IR-02.11) | `bb023521` | Investor 985 passed; Deal Broker analyzer clean and 233 passed (IR-02.13) |
| ID expiry date in identity verification (IR-05.07). **Release only with [#217](https://github.com/shabibmr/shehnat/pull/217) and the Deal Broker change** | `b1407b6d` | `test/kyc_data_test.dart`, `test/kyc_id_expiry_refusal_test.dart`; 989 passed |
| Small "Demo" tag on demo screens (IR-15.03, owner decision) | `90d18495` | `test/demo/demo_widget_test.dart`; 989 passed |
| Opportunity Details on a sideways phone: actions scroll with the page below 500 px height (IR-07.03, G2) | `28cd1234` | `test/restored_ui_matrix_test.dart`; 992 passed |
| Screen captures of this source | `41872ad5` | 10 capture tests passed; not yet reviewed by the owner |

A one-off run of the 18 signed-in demo routes at 8 sizes (320 to 1200 px, both orientations), both appearances and 100% and 200% text passed 32 of 32 after `28cd1234` (tap targets, labels, contrast, overflow). It does not cover signed-out routes, right to left, 390-768 px beyond the sizes listed, screen readers, keyboard order or every loading and error state, so no screen row is accepted by it.

**Home and Details compared with the [screen specification](LIGHT_THEME_SCREEN_SPEC.md) (IR-02.06), for the owner to fix or accept.**

| Screen | Difference |
| --- | --- |
| Home | Fixed, owner review 24 December 2026: the title is SHEHNAT, with "Welcome back" and the investor's name above the wallet card. The refresh button stays |
| Home | Fixed, owner request 24 December 2026 (IR-06.02): the wallet card shows active capital and the settled result only. Active and completed counts are on Investments. Money on hold still appears when there is any |
| Home | Fixed, owner request 24 December 2026 (IR-06.05): "Posted settlement summary" was in the wallet card and again in a panel below. Home now shows it once with a link to the settlement page. The panel returns only when the wallet cannot load or the settled records disagree |
| Home | Fixed, owner review 24 December 2026: "Account actions" shows only when something needs doing. The shipments panel is a preview of up to two active holdings and at most two figures; deal amount, quantities and dates are on Investments |
| Details | Funding status sits under the route, not above the art; no category line |
| Details | Funding target and raised amounts are in the "Funding overview" panel, not beside the progress bar |

**Owner screen review, 24 December 2026.** The owner kept the current Details layout and also asked for these changes, now made:

- Page titles match the menu: Explore, Investments, Account.
- The invest, review, confirmation and investment pages say "investment". Legal and risk text still says "contribution" until compliance decides.
- The shorter receipt card is back, without the 48 px reference area from `bb023521`. The reference can still be selected and copied. A receipt with no details has no divider.
- Refresh buttons and links are outlined; solid green is kept for the main action.
- Recorded codes read as labels, such as "Photo ID".
- The calculator's rule note is in plain words. The owner approved this text on 25 December 2026, and reported Shibili's compliance approval the same day (IR-14.05).

The owner approved the current wording of the four draft help texts on 24 December 2026. On 25 December 2026 the owner reported that Shibili approved the app texts in the [text register](HELP_TEXT_REGISTER.md) for compliance. The owner approved the remaining app texts the same day. Shibili then reviewed three texts added to the register afterwards. Still open for IR-14.05: final terms and privacy text from counsel (only unfinished drafts exist), owner and compliance approval of that text, and publishing it and the investment-specific disclosures.

## Earlier checkpoints and evidence (24 December 2026)

The reviewed source is `6d1a4765608328bb0587ec19bbe0d9838da43f16`. [Run 51436065998 / job 158941045836](https://github.com/shabibmr/shehnat/actions/runs/51436065998/job/158941045836) checked out that exact SHA, used Flutter 3.50.2, enforced the lockfile, passed 14 configuration tests, clean analysis, 714 Flutter tests and two separate gallery capture tests. [Artifact 17707350381](https://github.com/shabibmr/shehnat/actions/runs/51436065998/artifacts/17707350381) contains candidate PNGs and the lockfile. This is a successful supplemental run, not formal CI Policy V2 platform acceptance or owner visual approval. Evidence belongs to the cited source SHA, not an untested later commit.

| Task(s) | Evidence and remaining condition |
| --- | --- |
| IR-01.01–06 | C0 report and source reconciliation exist; 21 live routes and prior counts retained. Untouched baseline still needs pinned-SDK evidence; #188 decisions, #193/#204 decisions and before capture matrix must be reconciled. |
| IR-01.07–08 | `e1352e09`, `ceac4025`: screen split and feature strings in place; compatibility imports and test coverage retained; reviewed head full suite passes. Record exact before/after task acceptance evidence before ticking. |
| IR-02.02, .04, .05 | Existing shared UI and Investor compositions in real Home and Details; four typed illustrations/fallback and feedback reused; tests passed. Broader family adoption, all nine art usages, component acceptance remain separate. |
| IR-02.03, IR-17.03 | Four 360px WebPs (ship, coffee, rice, wallet); five concepts still reference-only. Asset audit/edge/decode remains incomplete for all nine. |
| IR-02.08–10 | [Full exact-head component inventory and adoption matrix](COMPONENT_INVENTORY.md#current-head-source-audit-and-adoption-matrix); 228 production Dart files, 89 reusable/feature-owned public widget classes each in a separate file; 65 relocated entries verified, 21 route screens and five bootstrap/root widgets explicitly out of rule scope. Gallery source, six dedicated widget tests within 714, and two candidate captures passed. Scope verified, not accepted. |
| IR-02.11–13 | Gallery baseline checks pass; independent theme/text/direction combinations, real accessibility and owner review, page adoption, cross-app and package checks remain open. No bulk page migration before approval. |
| IR-03.01–.07 | Existing shell and 21 routes confirmed; normal-size label test at 390/1024 passed. Known 1.15× enlarged compact navigation issue and full G2/G4 remain open. |
| IR-06, IR-07 | #216 and #215 code integrated; source reuses OpportunityCard and common components. Distinguish candidate implementation from full per-state Normal/Demo tests, matching spec and owner review. |
| IR-17.01–02 | `InvestorDecorativeMotion` finite 220ms entrance and reduced-motion bypass are implemented and gallery-tested, but direct real-page integration and validated-success effect remain open. |
| CO-1–3 | Shared-file ownership and one-writer plan recorded; gallery owner approval and catalogue freeze not granted; future integration still requires combined evidence. |

### Foundation implementation iteration (24 December 2026)

Starting exact source `8055c245568f300e731024b2ff3e81f2024d7b19`, supplemental [run 51442977912 / job 158964865753](https://github.com/shabibmr/shehnat/actions/runs/51442977912/job/158964865753) succeeded. This iteration adds actual grouped English USD presentation (IR-02.07), preserves ungrouped editable/prefill grammar, and adds exact-cent boundary/validation regressions; fixes measured compact-menu label fit (IR-03.07), adds separate appearance/direction/mode/scale fixtures, financial and workflow gallery samples, capture matrix and source architecture regression guard (IR-02.09–11). Investor and Deal Broker candidate static analysis succeeded on Flutter 3.50.2 with offline enforced lockfiles. A standalone money-format smoke passed 33 assertions. Flutter widget test initialization was denied local loopback sockets; no candidate widget cases or captures are claimed passed locally. Hosted exact-head validation and owner inspection are still required. Shared-package consumer analysis is only partial evidence for IR-02.13. Production remains English-only; Arabic samples are gallery/RTL fixtures. All acceptance boxes remain unchecked.

### Implementation-first foundation iteration following 72446952 (24 December 2026)

- IR-02.03/.04 and IR-17.03: all nine individual 360px WebP assets and typed choices are present; see [artwork manifest](ARTWORK_MANIFEST.md). The existing debug gallery enumerates all nine. The decode/fallback regression was extended; formal edge, scale, theme and decode acceptance is pending.
- IR-03.01: the static catalogue now includes the live `/profile/documents` route and explicit entry/onboarding or five-shell destination ownership for all 21 routes (18 investor + 3 guarded equity). The router and access redirects are unchanged; mapping regression added.
- IR-17.01/.02: reusable motion offers finite 220ms entrance and 240ms confirmation preview, respects disabled animations and TickerMode, and wraps only decorative art in the existing Home and Opportunity Details pilot. Success animation is available in the synthetic gallery only, not connected to financial receipt states; its real page adoption remains gated. Existing financial controls and disclosures remain outside motion.
- Owner requested implementation-first batches: accumulate implementation and regression source, defer discretionary test/analyze/build/capture invocations to each additional substantial ~25 percentage-point implementation milestone or final completion. Existing mandatory CI Policy V2 and all owner review gates remain unchanged; no tests or analyzer run for this iteration. Report implementation separately from verification and acceptance.

### Pilot implementation correction and continuation (24 December 2026)

Starting head `e438e5474350685118820ec2f67e6a3a649a291c`. Comparison from `472b7d0f` shows six intervening commits changed only this register, a compact-navigation threshold and theme comments; the register had lost nine required rows and modified several acceptance requirements. Restored all 94 original rows and the full historical trace from the last complete register, and removed unverified theme annotations rather than counting comments as implementation.

- IR-03.02: actual rail keyboard Up/Down/Home/End handling, using the same selection helper as the compact bar without changing branch or route semantics.
- IR-03.07: phone-width enlarged text uses the existing selected-destination caption at the requested scale; standard-size measured-fit behavior remains. Added 1.15× regression source.
- IR-06.02: Home privacy is scoped to the current FinancialScope, masks personal wallet/holding/posted/activity amounts, and shows authoritative posted profit/loss beside active capital. Public opportunity terms remain visible; the toggle does not change financial data or permission. The separate statement avoids a duplicate profit/loss metric when the wallet hero is available.
- IR-06.05: existing AccountActivityPanel now has a compact Home preview using up to three recorded events with links to the existing wallet or inbox and no inferred status; full Account activity remains unchanged.
- IR-07.05: Details bottom bar includes the existing calculator shortcut and explicitly displays unavailable funding when not open; existing investment route, calculator draft and review safeguards are unchanged. The shortcut is a scroll action, not a financial command.

Added or extended regression source; no discretionary analysis, tests, builds or captures executed or claimed. Automatic mandatory CI remains unchanged. All acceptance checkboxes, C1B catalogue/owner gates and C2 pilot approval remain open. No later stream started.

### Foundation and existing pilot implementation batch (24 December 2026)

Starting exact head `740ace1ab540f6c5ad7e916c67011fa92327a4eb`. Five task source candidates completed; runtime and owner acceptance remain separate.

- IR-02.01: Investor-only Light and Mint token variants correct known low-contrast muted/status text and Mint strong boundaries. Base palette contrast calculations on the subtle surface: Light muted 4.18, positive 4.42, attention 3.73; corrected to 5.15, 5.89, 5.48 respectively. Mint muted 4.02, positive 4.47, attention 4.30, negative 3.72; corrected colours target at least 4.5, boundary 2.83 corrected to 3.47. Added a regression source covering background/surface/subtle plus signature/action pairs and input/outline scheme. This is token-level calculation, not rendered WCAG acceptance. No shared package or Deal Broker behavior changed.
- IR-02.02: actual Details overview adopts canonical InvestorCompactPanel and Home wallet controls adopt ShehnatButton signature/secondary variants with scoped signature colors; existing shared metric, typography, notice and spacing patterns retained. Feature-specific hero and financial layout retained, not duplicated as new components.
- IR-17.01: finite entrance and confirmation effects now suppress replay on background, disabled motion, or inactive ticker; keyed new art/gallery replay is distinct. Existing synthetic confirmed preview stays synthetic; no success animation linked to unvalidated financial outcomes. Actual downstream confirmation adoption remains gated.
- IR-07.01: discovery refresh fences outstanding pagination and prevents stale paging; transient refresh failure explicitly retains and labels old results, invalidating failures (403/401/revocation/contract mismatch) clear them; current search text preserved in combined predicates. Same data producers and filter API.
- IR-07.06: existing Details shows server-recorded closed/full/expired/cancelled/sold reason and separates review/recovery from the new-investment CTA when account eligibility is not verified. Existing route and financial command checks remain unchanged. Regression sources cover closed states, forbidden silent refresh, stale paging and explicit retry. Passing tests, all other state combinations and owner pilot approval are still required.

No discretionary analyzer, test, build or gallery capture result claimed. 94 rows and all 118 historical IDs retained; IR-02.11/.12/.13, C0 reconciliation, CO-2 and C2 remain open. No broader migration or later stream started. Existing mandatory CI and owner gates unchanged.

### Consolidated foundation/pilot checkpoint candidate (24 December 2026)

Starting exact head `e65f8ecb7adf3f18e60b3c0034f7695d4552c645`. Supplemental exact-head run [51495524341 / job 159141402675](https://github.com/shabibmr/shehnat/actions/runs/51495524341/job/159141402675) failed analysis on two missing Home compact-panel references and the deprecated ticker API; tests and captures were skipped. The new source fixes those diagnostics and adds:
- IR-06.04 / IR-07.02: existing Home/Explore card reports authoritative funding status, capital risk and the full-funding timing qualification. Home draws route/category names from the same existing metadata API, using a session-scoped read and explicit unavailable route fallback; the compact card is constrained to the actual viewport. Explore leases listing reads using the existing detail lease.
- IR-02.02 / IR-06.02: Home wallet action layout stacks at narrow or enlarged-text widths using the same approved controls and routing.
- IR-03 / G6 / KEEP-02: background read invalidation no longer retains an old projection after access denial, revocation or contract/snapshot conflict; transient refresh behavior and existing generation fences are retained. No permission, backend, money or command rules changed.
- IR-02.11: gallery direction is independent of fixture language, 150% text is selectable, and regression matrix includes separate Light/Mint/text and shorter viewport cases. Capture selection is explicit. New widget/unit regression sources cover status, route and read invalidation.

This is a source candidate for the existing consolidated checkpoint; current status counts and all 94 unchecked acceptance rows remain unchanged until exact-source verification. Owner gallery, catalogue freeze and pilot review remain separate. No later streams, staging, release or financial changes.

### Checkpoint failure correction following e66a512b

Exact-head supplemental [run 51496613111 / job 159144918127](https://github.com/shabibmr/shehnat/actions/runs/51496613111/job/159144918127) passed lockfile, architecture/configuration and strict analysis, then reported 720 tests passed / 18 failed; captures were skipped. Correct the observed regressions together: compact activity tiles now obtain a transparent Material for visible interaction feedback (Normal/Demo route matrices); the wallet hero displays posted profit/loss only with a validated summary and an explicit loading/unavailable state otherwise; activity privacy regression scrolls back to the existing control and asserts the unmasked value first; navigation test disposes its semantics handle before test completion. No assertions removed or financial outputs fabricated. Fresh exact-head hosted validation required; no acceptance marked.

### Empty posted-settlement boundary correction following b68f5dba

[Run 51497437777 / job 159147614129](https://github.com/shabibmr/shehnat/actions/runs/51497437777/job/159147614129) passed strict analysis and 737 Flutter tests; one existing regression failed because a valid zero-allocation summary still displayed a profit/loss metric. Candidate now presents the explicit no-posted-settlements state for zero allocations, only displays signed P/L when allocations are recorded, and preserves unavailable/loading states. Added a recorded-loss fixture regression; existing zero-allocation assertion is unchanged. No financial policy, data or command changes. Fresh exact-head run is required; captures were skipped in the failed run. No new acceptance.

## Component-first development gates

C1A records the implemented and scoped-verified component foundation (IR-02.08–10). C1B completes the remaining IR-02/IR-03/IR-17 foundations, IR-02.11 visual/accessibility approval, and IR-02.13 shared-package compatibility/architecture checks; confirm owner gallery acceptance and freeze the catalogue under CO-2 **before bulk migration**. IR-02.12 is an ongoing adoption task attached to C2 then each feature stream, not a demand to finish all screens before C2. The owner reviews the actual Home/Explore/Details pilot at C2; sync main before starting the four streams. A new shared widget requires inventory entry, owner, separate named Dart file, supported states and a gallery example/test; use a stable compatibility export/part for existing callers. Feature-specific logic, authorization, session and financial producers remain in their existing owners. Never conflate isolated gallery examples with live route or Normal/Demo acceptance.

## Screen gate

Every task that changes a screen must pass all of these before it is ticked. The feature owner does this, not a later stream.

| Gate | Check | Replaces |
| --- | --- | --- |
| G1 | Works in both normal and demo mode, using the same widgets | — |
| G2 | No clipped text, amount or button at 320, 390, 768 and 1200 px wide, in portrait and landscape, and at 200% text | IR-16.02, IR-16.03 |
| G3 | Correct in every supported appearance, using theme tokens rather than fixed colours | IR-16.05 |
| G4 | WCAG AA contrast, sensible reading order, visible focus, keyboard reachable, 44 px touch targets | IR-16.01 |
| G5 | Nothing moves when the device asks for reduced motion, and no information is lost | IR-17.02 (applied) |
| G6 | Loading, empty, error, retry and restricted states all shown; late replies from an old session are ignored | IR-17.05 |
| G7 | Static analysis is clean and the full Investor test suite passes | — |

## Keep-working checklist

These already exist. They are not things to build: each screen task must leave them working, and the listed tests must still pass. If a row turns out to be missing or broken, open a task for it.

| Row | Must still work | Proven by (`test/`) | Replaces |
| --- | --- | --- | --- |
| KEEP-01 | Deep links, route parameters, browser back, notification targets, inbox reachable from Home, sign-in and eligibility redirects | `router_test.dart`, `investor_navigation_test.dart` | IR-03.03, .04, .05 |
| KEEP-02 | Token refresh, logout, revocation and no data leaking between accounts | `session_lifecycle_test.dart`, `token_refresh_test.dart`, `logout_recovery_test.dart`, `auth_session_widget_test.dart` | IR-04.04, IR-12.05 |
| KEEP-03 | Registration, consent, legal documents and required disclosures on the action path | `investor_registration_test.dart`, `legal_consent_history_test.dart`, `legal_documents_test.dart` | IR-04.02, .05, IR-14.04 |
| KEEP-04 | KYC fields and validators, secure upload, correction and resubmission; approval decided only by staff on the server | `kyc_bloc_test.dart`, `kyc_data_test.dart`, `kyc_repository_test.dart`, `kyc_widget_test.dart` | IR-05.02, .03, .05 |
| KEEP-05 | Exact-cent amounts, limits and loss scenarios; no double submission; calculator hand-off, retry and receipt; never a guaranteed return | `money_test.dart`, `investment_calculator_test.dart`, `participation_bloc_test.dart`, `accelerated_a03_durable_store_test.dart`, `accelerated_a03_receipt_test.dart` | IR-08.01, .03, .04, .05 |
| KEEP-06 | Deal amount, quantity and unit disclosure from #210 | `deal_amount_test.dart`, `shipment_quantities_test.dart` | IR-07.04 |
| KEEP-07 | Loss, cancellation, refund and recovery disclosure; holdings paging and retry | `portfolio_pagination_test.dart`, `posted_statement_test.dart`, `holding_filter_test.dart` | IR-09.04, .05 |
| KEEP-08 | Deposit proof and status, staff verification, exact ledger, statement export, withdrawal recovery | `top_up_cubit_test.dart`, `wallet_statement_bloc_test.dart`, `withdrawal_cubit_test.dart`, `withdrawal_outcome_test.dart` | IR-10.03, .05 |
| KEEP-09 | Inbox ownership, paging and read state; profile validation; bank account ownership; support, appearance, security and logout | `notification_inbox_test.dart`, `profile_bloc_test.dart`, `bank_accounts_widget_test.dart`, `support_reference_test.dart` | IR-11.02, IR-12.02, .04 |
| KEEP-10 | Equity stays read-only (POL-11, POL-18), with approved rules, records and history | `equity_access_test.dart`, `equity_statement_test.dart`, `equity_history_panel_test.dart` | IR-13.03, .04 |
| KEEP-11 | Demo data labelled and never able to reach a real financial command | `demo/demo_isolation_test.dart`, `demo/demo_backend_test.dart` | IR-15.02 |
| KEEP-12 | English-only for v1 (POL-17), text kept in `l10n/`, existing number, date and right-to-left handling not broken | `no_hardcoded_strings_test.dart`, `instant_format_test.dart`, `responsive_accessibility_test.dart` | IR-16.04 |

## Before the pilot review

### IR-01 — Baseline and shared files · Foundation

| Accepted | Status | ID | Task | Files | Screens · findings | Done when |
| --- | --- | --- | --- | --- | --- | --- |
| [ ] | Verified | IR-01.01 | Pin the branch heads, rules and tool versions | `docs/redesign/C0_BASELINE_RECONCILIATION.md` | — | Heads are recorded and the untouched baseline passes on Flutter 3.50.2 |
| [ ] | Verified | IR-01.02 | Confirm this register's screen and finding links against the code; replaces IR-P01 | `router/app_router.dart`, `router/screens.dart` | All 71 · GAP-086 | Every screen and finding has one confirmed home in the [trace table](#every-screen-and-finding-has-a-home) |
| [ ] | Verified | IR-01.03 | Decide port or drop for #188, once per feature; replaces IR-P02 | [Decision table](IMPLEMENTATION_PLAN.md#21-older-redesign-188-decide-once-per-feature) | — | Every row has a decision, a reason and the tests that come with it |
| [ ] | Verified | IR-01.04 | Settle #211, #193 and #204 | `participation/pages.dart`, `l10n/investor_strings.dart` | INV-03, SHP-04 · GAP-028, GAP-030 | #211 is in the integration branch; #193 and #204 each have a recorded decision |
| [ ] | Verified | IR-01.05 | Capture "before" screenshots of `manual-test` | `test/visual/modern_light_capture.dart` | All parents · GAP-093 | Phone and desktop images exist for signed-in, restricted and demo states |
| [ ] | Verified | IR-01.06 | Publish the baseline matrix | `docs/redesign/C0_BASELINE_RECONCILIATION.md` | — | It lists heads, open items and owner decisions, with no test marked blocked that has since run |
| [ ] | Implemented | IR-01.07 | **New.** Split `pages.dart` (2,640 lines, seven screens) into one file per screen with no behaviour change | `participation/pages.dart` → `home_page.dart`†, `shipments_page.dart`†, `shipment_detail_page.dart`†, `invest_page.dart`†, `portfolio_page.dart`†, `investment_detail_page.dart`†, `wallet_page.dart`†, `journey_page.dart`† (shared parts) | — | `pages.dart` only re-exports; the diff is moves only; the full suite passes before and after |
| [ ] | Implemented | IR-01.08 | **New.** Split the shared text file by feature, keeping one `InvestorStrings` entry point | `l10n/investor_strings.dart` | DEF-15, GAP-091 | Each stream edits only its own text file; a test fails if two files define the same name |
| [ ] | Pending | IR-01.09 | **New.** Bring `main` into `manual-test`, then into the integration branch, after the pilot review and before the four streams | 30 conflicting files at the last check, 18 of them Investor app or test files | GAP-082, GAP-083 | Conflicts are resolved file by file, the full suite passes, and the demo decision reads "after sign-in, reset by button" everywhere |
| [ ] | Implemented | IR-01.10 | **New.** Recheck the 27 "Blocked" findings that cite a POL decision, now that POL-01 to POL-18 are decided | `docs/FINDINGS_REGISTER.md`, `docs/POLICY_DECISIONS.md` | GAP-001–006, 012–014, 016, 017, 025, 032, 038, 040, 055, 057, 063, 069, 070, 074–077, 079, DEP-17, DEP-20 | Each has its true state (open, deferred by decision, or still blocked and by what); the Phase 2 performance instruction is written into the decision register |

### IR-02 — Design system and artwork · Foundation

| Accepted | Status | ID | Task | Files | Screens · findings | Done when |
| --- | --- | --- | --- | --- | --- | --- |
| [ ] | Implemented | IR-02.01 | Check the existing colour tokens for contrast | `theme/shehnat_theme.dart` | GAP-090 | Contrast is recorded for each supported appearance and any failure is fixed |
| [ ] | Implemented | IR-02.02 | Set the shared patterns for spacing, headings, cards, buttons, amounts and status | `widgets/shared.dart`, `widgets/investor_layout.dart`, `widgets/investor_financial.dart` | — | Home and Details use them with no one-off copies |
| [ ] | Implemented | IR-02.03 | Export the five remaining illustrations with clean edges; #214 already has ship, coffee, rice and wallet | `assets/redesign/` | — | All nine exist as separate files with source recorded and edges checked at 1×, 2× and 3× |
| [ ] | Implemented | IR-02.04 | Set where each illustration may appear | `widgets/investor_hero_art.dart` | — | No picture implies growth, a guarantee or a confirmed result; unknown goods use the neutral ship |
| [ ] | Implemented | IR-02.05 | Build the shared illustration, empty, loading and status widgets | `widgets/investor_feedback.dart`, `widgets/investor_hero_art.dart`† | GAP-094 | Each has a size limit and a widget test |
| [ ] | In progress | IR-02.06 | Owner confirms the reference design for Home and Details | `docs/redesign/LIGHT_THEME_SCREEN_SPEC.md` | DASH-01, SHP-03 | Approval and any differences are recorded |
| [ ] | Implemented | IR-02.07 | **New.** Show thousands separators: `$12,500.00`, not `$12500.00` | `money.dart` | DASH-01, WAL-01, SHP-03 | Every displayed amount is grouped; the amount typed or pre-filled in the Invest form still parses to the exact cent; `test/money_test.dart` covers negative, zero and large values |
| [ ] | Verified | IR-02.08 | **New.** Canonical component inventory and source-tree duplication/adoption baseline | `docs/redesign/COMPONENT_INVENTORY.md`, `widgets/`, `production/packages/shehnat_ui/lib/`, all Investor UI source | All 71 · GAP-094 | Exact SHA, full audited paths, widget definitions, actual constructor usage, duplication decisions and owners are recorded; static evidence does not claim runtime adoption |
| [ ] | Verified | IR-02.09 | **New.** One public shareable widget class per Dart file, preserving compatibility libraries | `widgets/widget_parts/`, feature and screen `widget_parts/`, `production/packages/shehnat_ui/lib/src/widget_parts/` | — | Full production source-tree declaration audit proves one reusable/feature-owned public widget class per file; route-only and app bootstrap classes explicitly classified; public imports/private state preserved, regressions pass; enforce the rule on future additions |
| [ ] | Verified | IR-02.10 | **New.** Interactive, development-only Component Gallery | `production/investor/tool/component_gallery.dart`, `test/component_gallery_test.dart`, `test/visual/modern_light_capture.dart` | — | Ten categories use existing components with synthetic data, local callbacks, theme, scale, direction, responsive settings, state and motion previews; never registered in app/demo routes or exposed in release; exact-source suite and candidate captures pass |
| [ ] | In progress | IR-02.11 | **New.** Component Gallery visual/accessibility acceptance and catalogue approval (C1B) | `production/investor/tool/component_gallery.dart`, `test/component_gallery_test.dart`, `docs/redesign/COMPONENT_INVENTORY.md` | GAP-087–090, GAP-094 | Test 320/390/768/1200 and adaptive thresholds, portrait/landscape, independently combine supported appearances with 100/115/150/200% text, LTR and existing RTL regression; verify contrast, targets, semantics, keyboard, error/empty/restricted and reduced motion. Owner reviews actual artifacts and accepts frozen catalogue before bulk migration; RTL sample is not production translation approval |
| [ ] | In progress | IR-02.12 | **New.** Adopt approved components page by page; remove only proven duplicates | All route/feature UI and `docs/redesign/COMPONENT_INVENTORY.md` | All 71 · GAP-094 | C2 then every stream maps actual consumers to canonical components and records adoption or justified feature-specific exceptions; add new reusable components only when no existing one fits; preserve G1–G7 and all KEEP rows. No bulk migration before C1B approval; no deletion based only on absence of Investor call sites |
| [ ] | In progress | IR-02.13 | **New.** Shared package compatibility and architectural regression | `production/packages/shehnat_ui/`, Investor and Deal Broker consumers/tests | — | Verify stable API/imports and behavior for both apps, package/consumer analyzer and unit/widget tests with exact lockfiles; run applicable platform checks under CI Policy V2. Record exact SHAs/jobs, retain all safeguards, no shared package behavior change without owner coordination |

### IR-17 — Motion foundations · Foundation

| Accepted | Status | ID | Task | Files | Screens · findings | Done when |
| --- | --- | --- | --- | --- | --- | --- |
| [ ] | Implemented | IR-17.01 | Build one short entrance and one success effect, with no looping | `widgets/investor_hero_art.dart`† | — | They follow the timings in the plan and never delay a control or a risk notice |
| [ ] | Implemented | IR-17.02 | Honour the device's reduced-motion setting in decorative effects | Same | GAP-088 | A widget test shows the still version when the setting is on |
| [ ] | Implemented | IR-17.03 | Keep artwork small | `assets/redesign/`† | — | File sizes are recorded and images decode at the size shown |

### IR-03 — Navigation · Foundation

| Accepted | Status | ID | Task | Files | Screens · findings | Done when |
| --- | --- | --- | --- | --- | --- | --- |
| [ ] | Implemented | IR-03.01 | Map all 21 routes to Home, Explore, Investments, Wallet and Account | `router/app_router.dart`, `router/screens.dart` | GAP-086 | The catalogue lists every live route, including `/profile/documents`, and maps signed-out/onboarding, five shell destinations and guarded equity paths; route parity test passes |
| [ ] | Implemented | IR-03.02 | Check the existing adaptive menu and fix only real gaps | `screens/shell.dart` | GAP-087, GAP-089 | It works from 320 to 1440 px by touch and keyboard |
| [ ] | Verified | IR-03.06 | Test navigation signed out, onboarding, restricted, verified and in demo | `test/investor_navigation_test.dart`, `test/router_test.dart` | GAP-066 | Each state has a passing test |
| [ ] | Implemented | IR-03.07 | **New.** Stop "Investments" breaking across two lines in the bottom menu | `screens/shell.dart` | GAP-087 | No menu label breaks inside a word from 320 to 430 px at normal text size; also resolve the existing enlarged-text issue at 1.15× and applicable G2/G4 sizes |

### IR-06 — Home · Pilot

Current work: #216 integrated; components already used, pilot and full per-state acceptance pending. C1B owner gallery approval precedes bulk migration.

| Accepted | Status | ID | Task | Files | Screens · findings | Done when |
| --- | --- | --- | --- | --- | --- | --- |
| [ ] | Implemented | IR-06.01 | Build Home to the light specification with a short header and inbox | `features/home/presentation/home_overview.dart`, `participation/home_page.dart`† | DASH-01 | It matches the specification or the owner has accepted the difference |
| [ ] | Implemented | IR-06.02 | Show available balance, then active capital beside settled profit | Same | DASH-01–03 · GAP-019, GAP-020, GAP-023 | Settled profit moves up from the separate posted-statement panel; hiding balances hides every amount; a figure that failed to load never shows as zero |
| [ ] | Implemented | IR-06.03 | Show one next step that fits the account's state | `features/home/presentation/home_overview.dart` | DASH-01 | Each eligibility state has one tested next step |
| [ ] | Implemented | IR-06.04 | Show a short list of open opportunities with status, amount and risk | `widgets/opportunity_card.dart`, `participation/home_page.dart`† | SHP-01 | It uses the Explore card, not a copy |
| [ ] | Implemented | IR-06.05 | Show progress and recent activity without repeating cards | `features/activity/presentation/account_activity_panel.dart`, `participation/home_page.dart`† | DASH-04–07 · GAP-021, GAP-022, GAP-024 | Nothing appears twice and each item opens its own page |
| [ ] | Verified | IR-06.06 | Test empty, active, partial, failed, restricted and loading states | `test/home_presentation_test.dart` | DASH-01–07 | Each state has a passing test in normal and demo mode |

### IR-07 — Explore and opportunity details · Pilot

Current work: #215 integrated; card and detail candidates use common components, pilot acceptance pending. C1B owner gallery approval precedes bulk migration.

| Accepted | Status | ID | Task | Files | Screens · findings | Done when |
| --- | --- | --- | --- | --- | --- | --- |
| [ ] | Implemented | IR-07.01 | Search and filter opportunities with the filters the server supports | `features/discovery/`, `participation/shipments_page.dart`† | SHP-01, SHP-02 | Search, category, origin and destination work together and page correctly |
| [ ] | Implemented | IR-07.02 | Simplify the opportunity card | `widgets/opportunity_card.dart`, `widgets/card_quantities.dart` | SHP-01 | Name, route, status, minimum, cycle and funding are readable at a glance |
| [ ] | Implemented | IR-07.03 | Build the illustrated Details page with description, progress, terms and disclosures | `participation/shipment_detail_page.dart`† | SHP-03–10 · GAP-025–029 | It matches the specification; information that is not available says so |
| [ ] | Implemented | IR-07.05 | Show one main action and add "Calculate my possible return", which opens the calculator already on the page | `participation/shipment_detail_page.dart`†, `features/participation/presentation/investment_calculator.dart` | SHP-03, SHP-08 · GAP-031 | Both buttons sit in the bottom bar when investing is allowed; when it is blocked, the reason is shown |
| [ ] | Implemented | IR-07.06 | Test expired, full, cancelled, sold, restricted, unavailable and stale listings | `test/discovery_widget_test.dart`, `test/participation_test.dart` | SHP-01–10 | Each state has a passing test |

**After C1B gallery approval/freeze, owner review of the real Home, Explore and Details screens happens here. No stream starts before it.** IR-01.09 (sync with `main`) comes straight after.

## After the pilot review: four streams

### IR-04 — Sign-in and onboarding · Stream A

| Accepted | Status | ID | Task | Files | Screens · findings | Done when |
| --- | --- | --- | --- | --- | --- | --- |
| [ ] | Implemented | IR-04.01 | Simplify welcome and sign-in, with room for Google and email/password | `screens/auth_pages.dart` | AUTH-01–03 | Both methods are offered; phone code, PIN and biometrics are not shown (deferred by POL-01) |
| [ ] | Implemented | IR-04.03 | Show clear loading, error and retry, and block double taps | `screens/auth_pages.dart`, `features/authentication/presentation/bloc/auth_bloc.dart` | AUTH-02, AUTH-03 | Every failure has a message and a way forward |
| [ ] | Implemented | IR-04.06 | Test failed, late, revoked and switched-account sign-ins | `test/auth_bloc_test.dart`, `test/auth_onboarding_test.dart` | GAP-007, GAP-008, DEF-13 | Tests pass for both sign-in methods |
| [ ] | In progress | IR-04.07 | **New (POL-01).** Email/password registration and sign-in. Owner: Stream A lead. Needs the repository owner to enable the Email/Password provider in Firebase | `features/authentication/data/repositories/firebase_session_repository.dart`, `features/authentication/presentation/bloc/auth_bloc.dart`, `screens/auth_pages.dart` | AUTH-03, REG-01 · GAP-001 | A new investor can register, confirm their email and sign in on web, Android and iOS; wrong password, unconfirmed email and disabled account each have a clear message |
| [ ] | In progress | IR-04.08 | **New (POL-01).** Forgot password. Owner: Stream A lead. Follows IR-04.07 | Same | AUTH-05 · GAP-004 | The reset email works end to end, and the message does not reveal whether an account exists |

### IR-05 — Verification (KYC) · Stream A

| Accepted | Status | ID | Task | Files | Screens · findings | Done when |
| --- | --- | --- | --- | --- | --- | --- |
| [ ] | Implemented | IR-05.01 | Show verification as clear steps with the next action | `features/kyc/presentation/verification_stepper.dart`, `features/kyc/presentation/kyc_page.dart` | REG-02–06, REG-08–10 · GAP-009 | Each step shows its state and one next action |
| [ ] | Implemented | IR-05.04 | Show pending, returned, rejected, approved and restricted exactly as the server reports | `features/kyc/presentation/kyc_page.dart`, `features/kyc/presentation/kyc_review_comments.dart` | REG-11, REG-12 · GAP-011 | Each state has its own message and test |
| [ ] | Implemented | IR-05.06 | Test upload in demo and normal mode, interruption, rejection and redirects | `test/kyc_journey_test.dart`, `test/kyc_widget_test.dart` | REG-04 · GAP-018 | Tests pass in both modes |
| [ ] | Implemented | IR-05.07 | **New (POL-02).** Ask for the ID expiry date and reject expired IDs. Owner: Stream A lead for the app, Backend KYC owner for the field and the rule; no expiry field was found in the backend or migrations, so this needs a separate backend PR first | `features/kyc/domain/kyc_data.dart`, `features/kyc/presentation/kyc_page.dart`, `production/backend/src/kyc-routes.ts` | REG-03 · GAP-010 | The date is required, a past date is refused in the app, and the server refuses it too |

### IR-12 — Account, legal and support · Stream A

| Accepted | Status | ID | Task | Files | Screens · findings | Done when |
| --- | --- | --- | --- | --- | --- | --- |
| [ ] | Implemented | IR-12.01 | Group profile and settings into clear sections | `features/profile/presentation/profile_details.dart`, `screens/investor_pages.dart` | GAP-094 | Every existing destination is still reachable |
| [ ] | Implemented | IR-12.03 | Link documents, receipts, agreements, legal and privacy pages | `features/documents/presentation/document_inventory_page.dart`, `registration/legal_documents_view.dart` | GAP-016, GAP-017 | Each link opens a real, permitted document or says it is not available |
| [ ] | Implemented | IR-12.06 | Test settings, appearance, legal access, invalid fields and logout | `test/profile_widget_test.dart`, `test/document_inventory_test.dart` | — | Tests pass, including after switching account |

### IR-08 — Calculator and investing · Stream B

| Accepted | Status | ID | Task | Files | Screens · findings | Done when |
| --- | --- | --- | --- | --- | --- | --- |
| [ ] | Implemented | IR-08.02 | Guide the investor through amount, review, consent and confirmation | `participation/invest_page.dart`†, `features/participation/presentation/investment_calculator.dart` | SHP-11–15 · GAP-026, GAP-031 | One step at a time; risk and terms are visible before confirming; loss is shown as clearly as profit |
| [ ] | Implemented | IR-08.06 | Test rounding limits, low balance, lost eligibility, double tap, unknown result and account switch | `test/participation_bloc_test.dart`, `test/investment_calculator_widget_test.dart` | SHP-11–15 · DEF-14 | Tests pass, and an unknown result never creates a second investment |

### IR-09 — Investments and shipment progress · Stream B

| Accepted | Status | ID | Task | Files | Screens · findings | Done when |
| --- | --- | --- | --- | --- | --- | --- |
| [ ] | Implemented | IR-09.01 | Simplify the investments list with status, filters and exact amounts | `participation/portfolio_page.dart`†, `features/portfolio/presentation/holding_filter.dart` | INV-01, INV-04 · DEF-08, DEF-09 | Filters match the server totals, and a partly loaded list says so |
| [ ] | Implemented | IR-09.02 | Show the shipment timeline using the #211 widget | `participation/investment_detail_page.dart`†, `participation/shipment_timeline.dart` | INV-02, INV-03 · GAP-030 | It shows only recorded milestones, with no estimated position |
| [ ] | Implemented | IR-09.03 | Separate money invested, returned, pending and settled | `features/portfolio/presentation/posted_statement.dart`, `participation/investment_detail_page.dart`† | INV-04–08 · GAP-032–039 | Each figure comes from one server value and none is counted twice |
| [ ] | In progress | IR-09.06 | Test active, settled, loss, refund, cancelled, late recovery and unavailable holdings | `test/posted_statement_test.dart`, `test/portfolio_overview_test.dart` | INV-01–08 | Each state has a passing test |

### IR-13 — Equity (read-only) · Stream B

| Accepted | Status | ID | Task | Files | Screens · findings | Done when |
| --- | --- | --- | --- | --- | --- | --- |
| [ ] | Implemented | IR-13.01 | List the equity screens and who may see them | `features/equity/`, `features/access/` | EQ-01–12 | The list matches the server's permissions |
| [ ] | Implemented | IR-13.02 | Simplify the equity overview | `features/equity/presentation/equity_pages.dart` | EQ-01, 04, 07, 09, 12 · GAP-068, GAP-071, GAP-078 | It shows only the investor's own recorded data, with no top-up or payout action |
| [ ] | Implemented | IR-13.05 | Show clear "not available" and "no access" states | Same | EQ-02, 03, 05, 06, 08, 10, 11 · GAP-069, 070, 072–077, 079 | No estimated value is shown |
| [ ] | Implemented | IR-13.06 | Test people with and without access, empty data and exact amounts | `test/equity_access_test.dart`, `test/equity_capital_test.dart` | EQ-01–12 | Tests pass |

### IR-10 — Wallet · Stream C

| Accepted | Status | ID | Task | Files | Screens · findings | Done when |
| --- | --- | --- | --- | --- | --- | --- |
| [ ] | Implemented | IR-10.01 | Show available and held balances, with a clear way to the statement | `participation/wallet_page.dart`†, `features/wallet_statement/presentation/wallet_statement_view.dart` | WAL-01, WAL-07–10 · GAP-049–051, DEF-10 | Available and held are never added together without a label |
| [ ] | Implemented | IR-10.02 | Guide a deposit by **USD bank wire only** (POL-04), including uploading proof of the transfer | `features/top_up/presentation/top_up_page.dart` | WAL-02–04 · GAP-040–048 | No cash, card or gateway option appears; the known demo upload fault is reproduced and fixed; "proof received" is never shown as money credited |
| [ ] | Implemented | IR-10.04 | Guide a withdrawal to the investor's own verified bank account (POL-06, POL-07) | `features/withdrawal/presentation/withdrawal_page.dart`, `features/withdrawal/presentation/bank_accounts_page.dart` | WAL-05, WAL-06, WAL-11, REG-07 · GAP-015, GAP-052–059, DEF-11 | Amount, hold and approval status are shown, and a bank account is asked for only before the first withdrawal |
| [ ] | Implemented | IR-10.06 | Test failed upload, interruption, double tap, restriction and holds | `test/top_up_page_test.dart`, `test/withdrawal_cubit_test.dart` | WAL-01–11 | Tests pass in both modes |

### IR-11 — Inbox and activity · Stream C

| Accepted | Status | ID | Task | Files | Screens · findings | Done when |
| --- | --- | --- | --- | --- | --- | --- |
| [ ] | Implemented | IR-11.01 | Simplify the inbox with unread status and useful groups | `features/notifications/presentation/notifications_page.dart` | GAP-060, GAP-061 | Unread counts match the server |
| [ ] | Implemented | IR-11.03 | Open the right page from a notification, with a safe fallback | `features/notifications/data/inbox.dart`, `router/app_router.dart` | GAP-062, GAP-064, GAP-066 | An invalid or forbidden target opens the inbox, not an error |
| [ ] | Implemented | IR-11.04 | Show each event's true status, date and receipt | `features/activity/presentation/account_activity_panel.dart` | DASH-07 · GAP-022, GAP-067 | Nothing is inferred beyond the record |
| [ ] | Implemented | IR-11.05 | Refresh without showing the previous account's content | `features/notifications/presentation/inbox_cubit.dart` | DEF-12 | An account-switch test passes |
| [ ] | Implemented | IR-11.06 | Test empty, unread, expired, deleted and invalid items | `test/notification_inbox_test.dart`, `test/account_activity_test.dart` | GAP-063, GAP-065 | Tests pass; email delivery and preferences stay with their own findings |

### IR-14 — Help and guidance · Stream D

| Accepted | Status | ID | Task | Files | Screens · findings | Done when |
| --- | --- | --- | --- | --- | --- | --- |
| [ ] | Implemented | IR-14.01 | List the approved help, risk and Sharia text we already have | `l10n/`, `registration/legal_documents.dart` | GAP-017, GAP-025 | Each item has a source and approval state |
| [ ] | Implemented | IR-14.02 | Add short help where it is needed, not long text on Home | `widgets/investor_companion.dart` | — | Home stays within the specification |
| [ ] | Implemented | IR-14.03 | Explain available balance, participation, shipment and realised return in plain words | `l10n/`, `widgets/investor_companion.dart` | — | Wording matches how the server defines each figure |
| [ ] | In progress | IR-14.05 | Owner and compliance review the wording | — | GAP-026, DEP-17 | Approval is recorded before anything is published |
| [ ] | Implemented | IR-14.06 | Test help links, offline fallback and complete disclosures | `test/legal_documents_test.dart`, `test/semantic_information_test.dart` | — | Tests pass |

### IR-15 — Demo tools · Stream D

| Accepted | Status | ID | Task | Files | Screens · findings | Done when |
| --- | --- | --- | --- | --- | --- | --- |
| [ ] | Implemented | IR-15.01 | Compare demo and normal mode screen by screen | `demo/`, `app.dart` | GAP-080, GAP-081 | Every difference is listed with an owner |
| [ ] | Implemented | IR-15.03 | Close the presentation gaps found | `demo/demo_app.dart`, `demo/demo_backend.dart` | GAP-081 | The list from IR-15.01 is empty or accepted by the owner |
| [ ] | Implemented | IR-15.04 | Prove demo cannot bypass real sign-in, KYC or eligibility | `demo/demo_stores.dart`, `app.dart` | GAP-082, GAP-083 | Demo starts only after sign-in and resets only by its button (POL-16) |
| [ ] | In progress | IR-15.05 | Provide shared test data for every main state, with no personal data | `test/participation_fixtures.dart`, `test/demo/demo_support.dart` | GAP-093 | All streams use the same data |
| [ ] | Implemented | IR-15.06 | Test switching, reset, account change and blocked commands | `test/demo/demo_isolation_test.dart`, `test/demo/demo_widget_test.dart` | GAP-084, GAP-085 | Tests pass and nothing is written to staging |

## Final checks and acceptance

### IR-16 and IR-17 — Whole-app checks · Stream D

| Accepted | Status | ID | Task | Files | Screens · findings | Done when |
| --- | --- | --- | --- | --- | --- | --- |
| [ ] | In progress | IR-16.06 | Go through the finished app with VoiceOver, TalkBack and keyboard only | `test/route_accessibility_sweep_test.dart`, `docs/ACCESSIBILITY_ACCEPTANCE.md` | GAP-087–090 | Results are recorded per device and serious faults are fixed |
| [ ] | In progress | IR-17.04 | Look for visible slowdowns only. Measuring and setting performance targets is Phase 2 by owner instruction | — | DEF-09 | No screen is visibly slower than the "before" build |
| [ ] | Implemented | IR-17.06 | Retest offline, slow network, repeated taps and first load | `test/startup_test.dart`, `test/read_bloc_test.dart` | GAP-094 | Each case recovers without a duplicate command |

### IR-18 — Acceptance · Integration

| Accepted | Status | ID | Task | Files | Screens · findings | Done when |
| --- | --- | --- | --- | --- | --- | --- |
| [ ] | Implemented | IR-18.01 | Reconcile every task and old ID with the 71 screens, 18 parents and 134 findings | `docs/LOGICAL_SCREEN_RECONCILIATION.md`, `docs/FINDINGS_REGISTER.md`, `production/investor/TASKS.md` | All · GAP-086 | Nothing is unaccounted for |
| [ ] | Pending | IR-18.02 | Sync with `main` again and run full CI on the exact head | — | DEF-06, DEP-02 | Analysis, tests and the Web, Android and iOS builds pass on that commit |
| [ ] | In progress | IR-18.03 | Collect browser and real-device evidence | `docs/RELEASE_ACCEPTANCE.md` | DEF-07, DEP-01, DEP-15 | Evidence names the commit and device |
| [ ] | Pending | IR-18.04 | Get product, design, compliance and accessibility sign-off | `docs/RELEASE_ACCEPTANCE.md` | DEP-19 | Each has a name, a date and any exception |
| [ ] | Pending | IR-18.05 | Run staging acceptance, only after the owner approves it | — | DEP-05–09 | Only the approved scenarios ran and the money gates stayed closed |
| [ ] | Implemented | IR-18.06 | Publish the hand-over with open blockers and a rollback plan | `docs/RELEASE_ACCEPTANCE.md` | DEP-10–14, DEP-16, DEP-18, DEP-20 | The owner can decide on merge and release separately |

### Coordination · Integration

| Accepted | Status | ID | Task | Replaces | Done when |
| --- | --- | --- | --- | --- | --- |
| [ ] | In progress | CO-1 | Keep one writer per shared file. Record each branch's owner and files, and recheck open PRs before every merge into the integration branch | IR-P03, P04, P08 | No two open branches edit the same file without a recorded agreement |
| [ ] | Implemented | CO-2 | Freeze the shared widgets, artwork, text, routes and test data before the pilot is finished | IR-P05, P07 | The frozen list is recorded, and later changes go through its owner |
| [ ] | In progress | CO-3 | Merge one branch at a time, test the combined result, and keep this register current | IR-P06, P09, P10 | Each merge records the commit, the test result and what is still open |

## Every screen and finding has a home

One home each, so nothing is missed or counted twice. A task elsewhere may also mention it.

| Group | Screens (71) | Findings (134) |
| --- | --- | --- |
| IR-04 | AUTH-01–06, REG-01 | GAP-001–008, DEF-13 |
| IR-05 | REG-02–06, REG-08–12 | GAP-009–014, GAP-016–018 |
| IR-06 | DASH-01–07 | GAP-019–024 |
| IR-07 | SHP-01–10 | GAP-025, GAP-027–029 |
| IR-08 | SHP-11–15 | GAP-026, GAP-031, DEF-14 |
| IR-09 | INV-01–08 | GAP-030, GAP-032–039, DEF-08, DEF-09 |
| IR-10 | WAL-01–11, REG-07 | GAP-015, GAP-040–059, DEF-10, DEF-11 |
| IR-11 | — | GAP-060–067, DEF-12 |
| IR-12 | — | GAP-094, DEP-17 |
| IR-13 | EQ-01–12 | GAP-068–079 |
| IR-15 | — | GAP-080–085 |
| IR-01, IR-16 | — | GAP-086–093, DEF-15 |
| IR-18 | — | DEF-01–07, DEF-16–20, DEP-01–16, DEP-18–20 |

Screens for methods that POL-01 defers (AUTH-04 phone code, AUTH-06 PIN and biometrics) stay listed and are not built here.

## Where every old ID went

| Old ID | Now |
| --- | --- |
| IR-03.03, IR-03.04, IR-03.05 | KEEP-01 |
| IR-04.04, IR-12.05 | KEEP-02 |
| IR-04.02, IR-04.05, IR-14.04 | KEEP-03 |
| IR-05.02, IR-05.03, IR-05.05 | KEEP-04 |
| IR-08.01, IR-08.03, IR-08.04, IR-08.05 | KEEP-05 |
| IR-07.04 | KEEP-06 |
| IR-09.04, IR-09.05 | KEEP-07 |
| IR-10.03, IR-10.05 | KEEP-08 |
| IR-11.02, IR-12.02, IR-12.04 | KEEP-09 |
| IR-13.03, IR-13.04 | KEEP-10 |
| IR-15.02 | KEEP-11 |
| IR-16.04 | KEEP-12 |
| IR-16.01 | Screen gate G4 |
| IR-16.02, IR-16.03 | Screen gate G2 |
| IR-16.05 | Screen gate G3 |
| IR-17.05 | Screen gate G6 |
| IR-P01 | IR-01.02 |
| IR-P02 | IR-01.03 |
| IR-P03, IR-P04, IR-P08 | CO-1 |
| IR-P05, IR-P07 | CO-2 |
| IR-P06, IR-P09, IR-P10 | CO-3 |

Every other original ID keeps its number in the tables above.
