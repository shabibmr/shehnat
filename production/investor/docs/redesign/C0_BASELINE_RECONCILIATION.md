# C0 baseline reconciliation — 24 December 2026

**Status: baseline run and "before" captures complete (IR-01.01, .05, .06); not accepted.** No task checkbox is ticked here, `TASK_REGISTER.md` is unchanged, and no owner visual review has happened. The source reconciliation further down dates from 23 December and was not repeated.

## Heads (fetched 24 December 2026)

| Ref | Exact revision | State |
| --- | --- | --- |
| manual-test (**baseline tested**) | 0042b96257ed35d4bee85573ff2496f83f002b9c | Merge of #211; merge base of the integration branch |
| feat/investor-illustrated-redesign | 7244695291754c479316635316b6dd1e83df1d15 | 30 commits ahead of manual-test; #212 head |
| main | 93cf8c11c57db42eedb43f6669c12423ff6aeb92 | 231 commits not on manual-test; manual-test has 214 not on main |
| #188 | 382290596d73b0048795eabd07c99ad90e612bce | Open draft, base manual-test |
| #193 | cc25aaf79d539301f473b4d31085fcc7908375a9 | Open (not draft), base manual-test |
| #204 | 20a20ba2ff9e267e6dbdf728a3d364b3333fe558 | Open draft, base main |
| #211 | 01289c0cccd7b9d9113a616043773b26b2efdc41 | Merged into manual-test as 0042b962 |
| #214 / #215 / #216 | 916ef322 / 3361f522 / 454dddfa | Merged into the integration branch |

## Rules and tool versions

- `AGENTS.md`, `CLAUDE.md` and `docs/development/CI_POLICY_V2.md` govern. Nothing here is CI Policy V2 platform acceptance.
- Flutter **3.50.2** (framework 7ba05ddf9b, engine 243fd89367), Dart 3.14.2, from an SDK copy already on this Mac (nothing downloaded; the system Flutter is 3.50.0 and was not used). Python 3.15.2. macOS 27.2.1.
- `pubspec.lock` SHA-256 `478072e0502002dc7a59bb276702807a17dd5456de641e2742ac84c6239db9e9` (same on baseline and integration branch).

## Untouched baseline results (0042b962, 24 December 2026)

Run in a separate detached checkout, in `production/investor/`, with no tracked file changed.

| Command | Result |
| --- | --- |
| `flutter pub get --offline --enforce-lockfile` | PASS |
| `python3 -m unittest discover -s scripts -p 'test_*.py'` (configuration tests) | PASS, 14 passed, 0 failed |
| `flutter analyze --no-pub` | PASS, no issues |
| `flutter test --no-pub --reporter expanded` | PASS, 700 passed, 0 failed |
| `flutter test --no-pub --platform chrome test/contribution_lock_browser.dart` | PASS, 14 passed, 0 failed |
| `flutter test --no-pub --update-goldens --reporter expanded test/visual/modern_light_capture.dart` | PASS, 8 passed, 0 failed, 220 images |
| `flutter test --no-pub --update-goldens --reporter expanded test/visual/ir01_supplemental_capture.dart` (added after the runs above) | PASS, 4 passed, 0 failed, 126 images |

`--update-goldens` writes candidate images; it compares nothing, so the capture passes show that the screens rendered, not that they look right.

## "Before" captures (IR-01.05)

Phone is 390×844, desktop 1440×1000. Data is synthetic. Images are not committed (`test/visual/candidates/.gitignore` excludes PNGs). Copies, logs and the supplemental harness are on the owner's Mac, outside the repository, in:

`/Users/shabib/Library/Application Support/Claude/side-session-notes/local_b60f02aa-266b-4d0e-ae86-37b141377cff/ir01-baseline-0042b962/`

`untouched/` (220), `supplemental/` (126), `logs/`, `SHA256SUMS` (its own SHA-256 is `bdf2e25edb905eec4f2fb243649fc7ddcb7c597b7f558e9f5f3665a2f1a22d38`).

| State | Phone | Desktop | Files |
| --- | --- | --- | --- |
| Demo mode | yes | yes | `untouched/{mobile,desktop}-` 02–18, 21, 23–25 and `-mint-rtl-*` (large text, RTL) |
| Signed in, normal mode | yes (40) | yes (32) | `supplemental/signed-in-*`, 18 routes; also `untouched/*-27-first-home-demo-invitation*` |
| Restricted (identity not submitted) | yes (30) | yes (24) | `supplemental/restricted-*`, 17 routes |
| Signed out | yes | yes | `untouched/*-01-welcome*`, `19-login`, `20-registration`, `22-registration-validation` |
| Component states | yes | yes | `untouched/*-26-component-states`, `28-mint-large-text` |

The untouched harness has no restricted state and, apart from Home, no signed-in normal-mode route, so the supplemental harness was written for those. It is untracked and changes no app source. Its limits:

- Signed in uses the demo session and demo backend without the demo switch, so it shows normal-mode widgets over synthetic data.
- Restricted covers only `not_submitted`, not pending, rejected or a restricted or suspended account. It clears money and records, and returns 403 for `/listings*` and `/me/equity/*` as a stand-in for the server.
- Restricted redirects: `/wallet/add` and `/wallet/withdraw` go to `/kyc/status`; `/profile/bank-accounts`, `/profile/equity`, `/profile/equity/capital` and `/profile/equity/treasury` go to `/profile`. Those files show the page it landed on.
- Only a few images were opened by eye; none has had owner review.

## Open items

| Item | State | Task |
| --- | --- | --- |
| Port or drop #188, per feature | Decided by the owner, 24 December ([record](OVERLAP_DECISIONS.md)) | IR-01.03 |
| #193 and #204 | Decided: close #193 without merging, keep #204 open. Both PRs are still open | IR-01.04 |
| Screen and finding links | Confirmed: 71 screens and 134 findings, one home each | IR-01.02 |
| Bring main into manual-test and the integration branch | Stopped by the owner, 24 December; draft parked in #220 | IR-01.09 |
| Recheck findings blocked on POL decisions | Pending | IR-01.10 |

## Open owner decisions

- Close #193 (decided, not yet done).
- Whether and when to sync `main` (IR-01.09; stopped for now).
- Accept or fix the catalogue freeze exceptions (IR-02.11). The gallery and the C2 pilot design are approved.
- Ratify the user acceptance criteria in the implementation plan before they are measured.

POL-01 to POL-18 are already decided and are not reopened.

## Earlier record (23 December 2026, superseded where it differs from the above)

The first C0 pass tested manual-test `f76ca777` on Flutter 3.50.2: analyzer and 14 configuration tests passed, but the Flutter test suite and captures could not run there (local socket denied). Both have now run, on `0042b962`. Its hosted [run 51278364654](https://github.com/shabibmr/shehnat/actions/runs/51278364654) failed in the trigger planner and ran no Flutter test or build.

Source counts from that pass, on `f76ca777` and not recounted: **71** logical screen rows, **18** INV parents, **134** finding rows, **21** GoRoute declarations.

## Current pilot source: protect and reuse

- `lib/participation/pages.dart`: `HomePage` already gates the current authenticated session and FinancialScope, displays HomeWalletOverview, first-home Demo invitation, versioned active holding progress, #210 quantities/deal amount, contextual next action, posted returns, latest notice and listings. It is a long shared file containing both pilot pages plus calculator/history/wallet composition. Freeze its common imports, route and projection contracts with a single integration writer; extract feature-local composition in a tested separate step before parallel Home and Explore editing.
- `lib/features/home/presentation/home_overview.dart`: existing `chooseHomeAction`, `HomeNextAction`, `HomeWalletOverview`, `HomeNotificationBell`, `HomePostedOverview`; retain session-bound greeting, read/error and eligibility behavior and current money semantics. Existing older #188 Home candidate diverges; adapt presentation rather than copy it wholesale.
- `lib/widgets/opportunity_card.dart` + `card_quantities.dart`: reuse current cards and #210 immediate quantity/amount disclosure, not prior candidate versions or invented amounts.
- `ShipmentDetailPage` / `_ShipmentDetailBody` / `_OpportunityOverview`: already implements server-derived current listing, funding progress, minimum, remaining, cycle, share, terms, versioned quantities, approved calculation/pre-fill handoff, progress and risk. Existing pinned overview is capped at half the viewport and vertically scrollable; assess visual hierarchy against the current captures. #211 milestone implementation touches this shared file; coordinate read-only timeline and versioned holding context without implying a settlement or GPS/ETA.
- `lib/screens/shell.dart` already provides five adaptive destinations and keyboard/RTL behavior; preserve existing route keys, branch navigation history and guards while introducing approved labels.
- `lib/widgets/investor_art_panel.dart` already provides scoped responsive visual composition, and `test/visual/modern_light_capture.dart` has actual route and scroll capture fixture. Do not duplicate shared widgets or alter approved golden references.
- Recovered 900x900 atlas byte hash `755b608ac4a0ab6d67e89d5e3a7e02af494008fd9aa6e3e3d4b52c82702dc064` matches specification. Visual inspection shows pronounced colored edge artifacts between cutouts; alpha cleanup/asset review required before production use. No runtime illustrations exported or approved yet.

## Exclusive scoped writes and branch boundary

`redesign/foundation` is an isolated C0 working branch (not a completed or integrated C1). Integration lead is current writer for `lib/participation/pages.dart`, router, shell, strings, shared test harness, and tracker. Foundation lead owns token/asset manifest, local presentation primitives and shared shell contract; no edits to shared packages absent coordination. After C0/C1 acceptance, create `redesign/home` and `redesign/explore` from accepted foundation checkpoint. Home lead exclusively owns home overview/extracted Home view; Explore lead owns opportunity card and extracted Details view. Shared pages, strings, financial read adapters, fixture/harness changes require integration writer; exact source write sets and tests must be rechecked before each integration. Do not create or begin later A–D branches before pilot approval; no new commits on existing retained PRs, no independent merges to main or manual-test.

## Concurrent PR write sets (23 December; #211 has since merged)

Enumerated 25 open user PRs (including #212). Changed-file paths fetched for 24 other open PRs. Pilot-path intersections below; backend and policy-dependent work remains coordinated even when paths do not overlap. No assumption that unknown future PRs are safe.

| PR | Investor paths changed | Direct pilot/shared path intersections |
| --- | ---: | --- |
| #211 | 3 | `lib/participation/pages.dart` |
| #209 | 0 | — |
| #208 | 0 | — |
| #207 | 0 | — |
| #206 | 0 | — |
| #205 | 0 | — |
| #204 | 8 | `lib/l10n/investor_strings.dart`, `lib/participation/pages.dart` |
| #199 | 0 | — |
| #195 | 0 | — |
| #194 | 0 | — |
| #193 | 24 | `lib/features/home/presentation/home_overview.dart`, `lib/l10n/investor_strings.dart`, `lib/participation/pages.dart`, `lib/widgets/opportunity_card.dart`, `test/visual/modern_light_capture.dart` |
| #192 | 0 | — |
| #188 | 71 | `lib/features/home/presentation/home_overview.dart`, `lib/l10n/investor_strings.dart`, `lib/participation/pages.dart`, `lib/router/app_router.dart`, `lib/screens/shell.dart`, `test/visual/modern_light_capture.dart` |
| #183 | 0 | — |
| #156 | 0 | — |
| #154 | 2 | — |
| #153 | 0 | — |
| #143 | 0 | — |
| #142 | 0 | — |
| #132 | 0 | — |
| #126 | 0 | — |
| #124 | 0 | — |
| #122 | 0 | — |
| #121 | 0 | — |

## #188 exact per-path blob reconciliation (preliminary)

Compare candidate changes from its actual fork b47e1b5668fae603325da109dc0b9503099ec044 to #188 head with pinned target and main. The 71-row inventory is byte-identity and candidate disposition, not a claim of semantic compatibility or successful re-use. Blob IDs are abbreviated for readability; `—` means absent. Counts: 3 target preserves fork; review compatible reuse; 31 candidate-only path; review integration; 36 both sides changed; reconcile semantics; 1 already byte-identical. Candidate-only paths require design/contract/test review; do not add unnecessary duplicate components. Path-level semantics and exact implementation disposition remain open.

| Path (production/investor/) | Fork blob | Target blob | Main blob | #188 blob | Preliminary disposition |
| --- | --- | --- | --- | --- | --- |
| `docs/NAVIGATION.md` | 4674d8e25d1e | 4674d8e25d1e | 4674d8e25d1e | 0e0c75713929 | target preserves fork; review compatible reuse |
| `docs/UX18_ACCEPTANCE_MATRIX.md` | — | — | — | 18c3f2001d33 | candidate-only path; review integration |
| `docs/UX_REDESIGN_IMPLEMENTATION.md` | — | — | — | e1de89ca186e | candidate-only path; review integration |
| `lib/app.dart` | 1af87ec05a94 | daf8b9efb70e | e73ab9db8e27 | 30d4aa4e111e | both sides changed; reconcile semantics |
| `lib/demo/demo_app.dart` | e6414ab89659 | bde6e24aa410 | — | 4e6e4549fa67 | both sides changed; reconcile semantics |
| `lib/demo/demo_learning.dart` | — | — | — | 0e8ffb417928 | candidate-only path; review integration |
| `lib/features/activity/presentation/account_activity_panel.dart` | 762e5fd3e241 | fd1fdd13acdc | 67b4e4fbfd6b | 8f9e10fdabc2 | both sides changed; reconcile semantics |
| `lib/features/activity/presentation/recorded_account_activity_row.dart` | — | — | — | a9eba3dc9d69 | candidate-only path; review integration |
| `lib/features/discovery/presentation/opportunity_widgets.dart` | — | — | — | 0363d21ffce2 | candidate-only path; review integration |
| `lib/features/documents/presentation/document_inventory_page.dart` | c64dd528c19c | 529b0e492be6 | effbe106c306 | f984b8097c28 | both sides changed; reconcile semantics |
| `lib/features/equity/presentation/equity_history_panel.dart` | 5f0e36ec2599 | 6cc3a7d2eb69 | e63690b04c7f | ed81f3896d06 | both sides changed; reconcile semantics |
| `lib/features/equity/presentation/equity_pages.dart` | 79cc43b56721 | 0f04c752335d | 082a205f2017 | cf84daa2a1e4 | both sides changed; reconcile semantics |
| `lib/features/guide/domain/guide_catalog.dart` | — | — | — | f505eb054fa7 | candidate-only path; review integration |
| `lib/features/guide/presentation/guide_learning_panel.dart` | — | — | — | 427d6d117e97 | candidate-only path; review integration |
| `lib/features/guide/presentation/guide_page.dart` | — | — | — | 7dd4cfbcd10b | candidate-only path; review integration |
| `lib/features/home/presentation/home_overview.dart` | — | 1937f3f8fa63 | — | a4ee2556db36 | both sides changed; reconcile semantics |
| `lib/features/investor_data/presentation/bloc/read_bloc.dart` | 40d0e838117a | 40d0e838117a | cb1398391ceb | 8fac23c450f8 | target preserves fork; review compatible reuse |
| `lib/features/kyc/presentation/kyc_page.dart` | c72c7f9feac2 | 835b333e1d79 | 73ac60323572 | e9738725fa39 | both sides changed; reconcile semantics |
| `lib/features/kyc/presentation/verification_stepper.dart` | — | 118c18d52a9a | — | 661541328da1 | both sides changed; reconcile semantics |
| `lib/features/notifications/presentation/inbox_delivery_card.dart` | — | — | — | 5c8316974610 | candidate-only path; review integration |
| `lib/features/notifications/presentation/notifications_page.dart` | e826af1356b4 | 6e7f34b762c8 | 3c5a6ed0e63b | b04eaada71c9 | both sides changed; reconcile semantics |
| `lib/features/participation/presentation/contribution_review_widgets.dart` | — | — | — | 35f3b2f7cf10 | candidate-only path; review integration |
| `lib/features/portfolio/presentation/portfolio_overview.dart` | ded697df7ba3 | bd78f65a6f10 | 9853db8bbffd | a5ec180c0e52 | both sides changed; reconcile semantics |
| `lib/features/portfolio/presentation/posted_statement.dart` | d47436063234 | 0c0ddb6300b7 | ed0f45c9c7da | d6476303e96c | both sides changed; reconcile semantics |
| `lib/features/portfolio/presentation/recorded_investment_journey.dart` | — | — | — | a09dcc4342c9 | candidate-only path; review integration |
| `lib/features/profile/presentation/local_appearance_preferences.dart` | — | — | — | 0a283132bf2d | candidate-only path; review integration |
| `lib/features/profile/presentation/profile_details.dart` | d5dfb31254ae | 3b23327846d5 | ac7cb6c97729 | f39aa0808007 | both sides changed; reconcile semantics |
| `lib/features/profile/presentation/profile_identity_facts.dart` | — | — | — | 624ff5f051ee | candidate-only path; review integration |
| `lib/features/top_up/presentation/top_up_page.dart` | f6950f6d8acb | 9d91402ddba9 | 6dba49014ded | 6750bc634850 | both sides changed; reconcile semantics |
| `lib/features/wallet_statement/presentation/recorded_transaction_tracker.dart` | — | — | — | 8a5c1313358b | candidate-only path; review integration |
| `lib/features/wallet_statement/presentation/statement_totals_panel.dart` | b125f65a7393 | 3b1f20c4c055 | 74c257fde273 | 154f4c6de113 | both sides changed; reconcile semantics |
| `lib/features/wallet_statement/presentation/wallet_statement_view.dart` | 06d0537540d7 | de761e9231fb | 68a726bc26fd | 299b43814cba | both sides changed; reconcile semantics |
| `lib/features/withdrawal/presentation/bank_accounts_page.dart` | a2fda57d0a75 | 661266b5007c | ea1fa96b42c2 | ec30223115a5 | both sides changed; reconcile semantics |
| `lib/features/withdrawal/presentation/withdrawal_page.dart` | 716cd871b840 | 58b6267267e0 | 6557b641b989 | 71a027b4e64a | both sides changed; reconcile semantics |
| `lib/l10n/experience_copy.dart` | — | — | — | bbe572c94e3e | candidate-only path; review integration |
| `lib/l10n/investor_strings.dart` | 85e31c20476e | 846e9367bbdc | d9b13e0bdf1d | e49b959c9f0a | both sides changed; reconcile semantics |
| `lib/participation/pages.dart` | 8e4b4fb1f023 | 5aa57f68ad41 | aa2902ed018e | 5e10d139288f | both sides changed; reconcile semantics |
| `lib/router/app_router.dart` | e80ec278fe14 | 7f5453630fd4 | e80ec278fe14 | 12a0f195a8e6 | both sides changed; reconcile semantics |
| `lib/router/screens.dart` | 5ec00617bc3f | 5ec00617bc3f | 5ec00617bc3f | 4890d6e17e6a | target preserves fork; review compatible reuse |
| `lib/screens/auth_pages.dart` | 1edd46b014ed | 564924568641 | 2b5cc2d03ba6 | c9646189b403 | both sides changed; reconcile semantics |
| `lib/screens/investor_pages.dart` | 6c3168e0af14 | 7b4765d4cba5 | bc628d4aafe8 | 6ef8c56fe28f | both sides changed; reconcile semantics |
| `lib/screens/shell.dart` | b20c8213e55a | ad85b2ea6a82 | dd5f91c15184 | dc24baf1b79a | both sides changed; reconcile semantics |
| `lib/widgets/investor_companion.dart` | — | c8c61c3e3f6e | — | 0f740a5c368d | both sides changed; reconcile semantics |
| `lib/widgets/investor_dimensions.dart` | — | — | — | 710519cd6573 | candidate-only path; review integration |
| `lib/widgets/investor_feedback.dart` | d39efaca607e | 81611696b1c1 | 955109caaf3e | 99a8fa56efe5 | both sides changed; reconcile semantics |
| `lib/widgets/investor_financial.dart` | d8925cbfc4bc | da77b7f5c8c0 | 2e1da0d4bb01 | e2211e867df1 | both sides changed; reconcile semantics |
| `lib/widgets/trade_art.dart` | 31dbe6f07fff | c01c903e411c | — | b63ad6e3a25f | both sides changed; reconcile semantics |
| `test/auth_onboarding_test.dart` | — | 1c9768d5aa58 | — | 17091e74b94a | both sides changed; reconcile semantics |
| `test/contribution_review_experience_test.dart` | — | — | — | 489a07e70832 | candidate-only path; review integration |
| `test/demo/demo_learning_test.dart` | — | — | — | 5fab41dfffb9 | candidate-only path; review integration |
| `test/discovery_widget_test.dart` | 94824fb34256 | 43133c2d6d14 | 4648671ffbfd | af0576889ba1 | both sides changed; reconcile semantics |
| `test/equity_experience_test.dart` | — | — | — | 3d3976041099 | candidate-only path; review integration |
| `test/experience_accessibility_test.dart` | — | — | — | ce9dd4fb67ff | candidate-only path; review integration |
| `test/guide_learning_test.dart` | — | — | — | 35760d3ec028 | candidate-only path; review integration |
| `test/home_presentation_test.dart` | — | cd482b837d47 | — | 54e6e8f696b9 | both sides changed; reconcile semantics |
| `test/investment_journey_experience_test.dart` | — | — | — | d1a92787597f | candidate-only path; review integration |
| `test/investor_companion_test.dart` | — | — | — | 9fbbd7012a59 | candidate-only path; review integration |
| `test/investor_dimensions_test.dart` | — | — | — | c5fffb7e584b | candidate-only path; review integration |
| `test/investor_navigation_test.dart` | — | 3545b0205fc5 | — | 6a02c7c5f3da | both sides changed; reconcile semantics |
| `test/investor_recovery_experience_test.dart` | — | — | — | 2ae004937190 | candidate-only path; review integration |
| `test/kyc_journey_test.dart` | — | 8b00acaa6345 | — | 8b00acaa6345 | already byte-identical |
| `test/kyc_widget_test.dart` | b27ad0f9910b | 14c1ab64d0fe | b27ad0f9910b | b78f832413ea | both sides changed; reconcile semantics |
| `test/local_appearance_preferences_test.dart` | — | — | — | 4a481b8f98e0 | candidate-only path; review integration |
| `test/notification_activity_experience_test.dart` | — | — | — | be63309d8563 | candidate-only path; review integration |
| `test/opportunity_presentation_test.dart` | — | — | — | 76528352c656 | candidate-only path; review integration |
| `test/profile_privacy_experience_test.dart` | — | — | — | fd96ecc7ed77 | candidate-only path; review integration |
| `test/recorded_transaction_tracker_test.dart` | — | — | — | 929ca6aee554 | candidate-only path; review integration |
| `test/router_test.dart` | f93b20f767ea | 777359de887f | f93b20f767ea | 40ebf76bc3a2 | both sides changed; reconcile semantics |
| `test/ux17_read_safety_test.dart` | — | — | — | 0009413ab409 | candidate-only path; review integration |
| `test/visual/modern_light_capture.dart` | e3365e0ff533 | 356fa30d0447 | — | 66d7118490fa | both sides changed; reconcile semantics |
| `test/widget_test.dart` | c3ad06603d26 | 9dc0dd0dc74e | ec4b49fd95af | cd4364b2fc5a | both sides changed; reconcile semantics |

## Checkpoint status

- IR-01.01: heads, rules and tool versions recorded; untouched baseline passes on 3.50.2.
- IR-01.05: phone and desktop captures exist for signed-in, restricted and demo states.
- IR-01.06: this document is the baseline matrix; the open items and owner decisions above remain open.
- IR-01.02–.04 are outside this update.
