# Older PRs: what to carry into the redesign (IR-01.03, IR-01.04)

Checked 24 December 2026 against `feat/investor-illustrated-redesign` at `72446952`. GitHub state read the same day. No PR was changed.

| PR | Head | State on GitHub | Against its target |
| --- | --- | --- | --- |
| [#188](https://github.com/shabibmr/shehnat/pull/188) older redesign | `38229059` | Open draft, targets `manual-test` | Conflicts |
| [#193](https://github.com/shabibmr/shehnat/pull/193) manual-test fixes | `cc25aaf7` | Open, targets `manual-test` | Conflicts |
| [#204](https://github.com/shabibmr/shehnat/pull/204) deal transparency | `20a20ba2` | Open draft, targets `main` | Mergeable |
| [#210](https://github.com/shabibmr/shehnat/pull/210) deal transparency | — | Merged into `manual-test`, 22 December | — |

## How this was checked

- Read #188's feature code and compared it with the same area at `72446952`; compared test titles. A matching title shows a test of that name exists, not that its body is equal.
- Ran #188's `ux17_read_safety_test.dart` on a scratch copy of `72446952`: 5 passed, 11 failed. The 11 are 9 "quiet refresh clears data" cases, "older page cannot restore data after quiet denial" and "transient quiet refresh releases superseded pagination flag".
- No other #188 test was run. #188 was not built or run as a whole.

"Port" means rewrite the named behaviour or test on the current code. No #188 file should be copied or merged whole: it forked from `b47e1b56`, before the current screens were rebuilt.

## The read-safety gap (most important)

The app reloads open screens in the background (`ReadRequested(silent: true)`). In `features/investor_data/presentation/bloc/read_bloc.dart`, a failed background reload is ignored whatever the error, so the old figures stay on screen. HTTP 401 and 403 `account_not_active` still sign the person out through `api/api_client.dart`. A plain 403, a 404, an unreadable or changed reply, or a version conflict do not. `IMPLEMENTATION_PLAN.md` section 3 requires denied, revoked or invalid ownership to clear data. A page-loading spinner can also stay stuck after a temporary failure.

#188 fixes this (commit `2d5ee0f0`) and brings the tests.

## #188, one row per feature

| Feature | Recommend | Reason | Tests that come with it | Owner decision |
| --- | --- | --- | --- | --- |
| Navigation (IR-03) | Drop | The redesign has five labelled destinations and a better label-fit check. All #188 navigation test titles already exist | None to bring. `/profile/documents` is still missing from `router/screens.dart`; fix under IR-03.01 | Drop |
| Sign-in (IR-04) | Drop | Rebuilt since (`AuthEntryCapabilities`, capital-risk line, current login design). All #188 sign-in test titles exist | None | Drop |
| Verification (IR-05) | Drop, with one small port | The step list and sections were rebuilt. The status page has no button to continue or correct an application | New test for that button (IR-05.04). #188's "guided sections" widget test is not needed | Drop; port the continue/correct button |
| Home (IR-06) | Drop | #216 is current. All #188 Home test titles exist | None | Drop |
| Explore (IR-07) | Drop | #215 is current. All #188 `discovery_widget_test` titles exist | None. `opportunity_presentation_test` targets #188's own widgets | Drop |
| Investing (IR-08) | Drop code | The review, stored-intent retry and changed-terms protection exist. #188's parts are presentation only | When doing IR-08.06, check the cases in `contribution_review_experience_test`: stale acknowledgement cleared, no second confirm while delayed, saved old intent shows its own amount | Drop code; keep the listed checks |
| Investments (IR-09) | Drop | #211's timeline already shows recorded milestones only | When doing IR-09.06, check "posted history opens exact historical holding revision" and "drift hides history" | Drop; keep the listed checks |
| Wallet (IR-10) | Drop code | Status and server explanation are already shown; #188 mostly adds pictures. Hiding balances on the Wallet page is a separate extra (below) | When doing IR-10.06, check "credited status without journal retains caveat" and "held approval and paid without receipt remain distinct" | Drop code; keep the listed checks |
| Inbox (IR-11) | Drop code | Current inbox and activity keep the same read-state rules | When doing IR-11.06, check "mark read emits exact id but awaits authoritative state" | Drop code; keep the listed check |
| Account (IR-12): appearance, reduce-motion switch, hide identity | Drop | Not listed in `docs/investor-app/navigation-and-screen-specification.md`. #188 cites pages 48–50 of an older specification for the appearance settings; that document was not checked. The approved direction is the Light theme | Would be `local_appearance_preferences_test`, `profile_privacy_experience_test` | Drop |
| Equity (IR-13) | Drop code, two small ports | Dates and exact amounts are already there. With no capital entries the screen says "none" even if the balance is not zero | Test for that case, and "negative entry retains non-ledger scope" (IR-13.06) | Drop code; port the two small items |
| Guide (IR-14) | Drop | A new section with six draft articles, none approved, so it would show nothing. IR-14 asks for short help where needed | Would be `guide_learning_test`, `investor_companion_test` | Drop |
| Demo learning (IR-15) | Drop | Demo mode and the return calculator already exist; this adds a second calculator with a typed-in rate | Would be `demo/demo_learning_test` | Drop |
| Shared widgets (IR-02): art and money widgets | Drop | Replaced by the approved illustrations and grouped money display in `money.dart` | When doing IR-02.01, consider the contrast check in `experience_accessibility_test` | Drop; keep the contrast check suggestion |
| Shared widgets (IR-02): read safety | **Port** | See "The read-safety gap" | `ux17_read_safety_test` (16 cases) and the "quiet invalidation" cases in `investor_recovery_experience_test` | **Port** |
| Shared widgets (IR-02): reduce motion on the loading bar | Port | `InvestorLoading` still animates when the device asks for reduced motion | "reduced motion loading still announces pending without animation" | Port |

## #211, #193, #204 (IR-01.04)

| PR | Recommend | Reason | Owner decision |
| --- | --- | --- | --- |
| #211 | Done | Merged into `manual-test` as `0042b962` and included in the redesign | Already in |
| #193 | Close without merging | `manual-test` has the same fixes through #200. #193's last comment says it adds nothing after a merge, and that its `go('/register')` change would now break a test | Close without merging |
| #204 | Close without merging | #210 brought this work to `manual-test`, finished it and added quantities. `main` does not have the feature yet and gets it from `manual-test` at the sync (IR-01.09) | **Keep open** |

Closing #193 or #188 is a separate action that needs the owner's approval. If #188 is closed, keep its branch until the ports above are done.

## Owner decisions, 24 December 2026

Asked one at a time.

| Question | Answer |
| --- | --- |
| Bring in #188's background-refresh safety fix and its tests? | Bring it in |
| Do not copy #188's rebuilt screens; keep the small fixes and checks? (menu, sign-in, ID check, home, browsing, investing, investments, wallet, inbox, equity, practice calculator, artwork) | Drop, keep small fixes |
| Keep #188's Guide section? | Drop it |
| Keep #188's mint style, reduce-motion switch and hide-identity button? | Drop them |
| Mark #193 to close without merging? | Close it |
| Mark #204 to close without merging? (recommended: close) | Keep it open. It targets `main`, which does not have the feature yet; it would need updating and checking before any merge |

The hide-balances button on the Wallet page, mentioned in the Wallet row, was not asked separately and is not being ported.

## Follow-up work

1. Read safety: clear data when a background reload is refused or invalid; release the stuck paging flag (`read_bloc.dart`, with `ux17_read_safety_test`). **Done** in `97b8cd2f`.
2. Continue or correct button on the verification status page.
3. Equity capital: do not say there are no entries in a way that hides a non-zero balance; add the negative-entry test.
4. Still the loading bar when the device asks for reduced motion.
5. Add the listed checks while doing IR-02.01, IR-08.06, IR-09.06, IR-10.06, IR-11.06 and IR-13.06.
