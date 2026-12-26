---
name: declutter-page
description: Restyle one Shehnat Investor app page to the owner's airy, little-to-read pattern, on its own branch, with a text sketch approved first. Use when the owner gives a branch and a page to declutter, tidy, restyle or "do like Home/Wallet", including "apply the same pattern to <page>". Investor app only.
argument-hint: <branch> <page>
---

# Declutter a page

The owner's words: "It is not to have much to read. The UI should have enough free area. It shouldn't be congested. Unlike a war planes cockpit console." Making cards shorter is not the goal; less to read is.

Needs a **branch** and a **page**. Ask for whichever is missing.

Do not assume. For any doubt, ask with AskUserQuestion, one question at a time, in plain words with a recommended option (use the `mattpocock-skills:grilling` skill if the open points depend on each other). Follow `andrej-karpathy-skills:karpathy-guidelines` when changing code: only what the approved sketch needs.

## 1. Branch

- Find where `<branch>` is checked out (`git worktree list`). If it has uncommitted or unpushed changes, list them and ask: they would not be in the new branch, or would be pushed by the merge.
- `git worktree add <scratch-dir>/declutter-<page> -b declutter/<page> <branch>`. Work only there. If the name exists, ask.

## 2. Sketch, then wait

Read the page, the widgets it uses, and where else each of them is used. Reply with a text drawing of the phone screen, before and after, and a short list: **stays / goes / moves**.

Ask about every one of these, even if the pattern suggests an answer:

- **Warnings and money terms** (capital at risk, fees, minimums, holds, restrictions, KYC notices): each stays unless the owner says otherwise. Investors act on them.
- **Explanations** (help text, hints, captions that teach): for each, ask: behind a `?` icon, delete, or keep.
- A change to a shared widget that would also alter another page.

Change no code until the owner approves the sketch. If it changes, show it again.

## 3. The pattern

| Do | Seen as |
| --- | --- |
| Show nothing for nothing | zero amounts, zero profit/loss and empty sections are hidden; a failed or partial read still shows |
| Say it once | repeated figures, buttons and summaries go |
| Drop labels the content already gives | "Available · USD", "Balance hidden.", "Posted:" |
| Drop fields an investor cannot use | free-text ledger code filter, details dropdown repeating the row |
| Few sections | one to three per page: e.g. money, current shipments, opportunities |
| One thing leads | a large balance or investor profit %; the rest small |
| Open space | rows with thin dividers, not boxes inside boxes; wider gaps between sections |
| Icons over words | eye and `?` in a corner; pull to refresh instead of a refresh button |
| Short headings | "History", "Filters" |
| Reuse | the component that already shows this elsewhere (the wallet card on Home and Wallet), not a copy |
| Money in columns | e.g. Credits and Debits |
| Dates | dd-mm-yyyy, via `lib/l10n/instant_format.dart` |
| Show progress as a picture | a bar with the ship at its end rather than a sentence; art not repeated within a card |

This describes what the owner has asked for so far. It is not permission to remove something the sketch did not list.

Keep accessibility: tooltips on icon buttons, semantics labels where a visible label goes, and a layout that still works with large text on a narrow screen.

## 4. Check

In `production/investor` of the new worktree:

- Update tests to check the same facts in their new form. Do not delete a check about money or a warning to get green.
- Run the whole suite with the Very Good CLI MCP `test` tool (a hook blocks `flutter test` in the shell), and `dart analyze lib test`. No new warnings.
- A change in `production/packages/shehnat_ui` also affects Deal Broker: make it an option that is off by default, and say Deal Broker tests were not run.

## 5. Commit, push, preview

1. Commit on `declutter/<page>` with `[skip ci]` and push it. No pull request unless asked.
2. Build (needs a clean checkout). `<main>` is the first entry of `git worktree list`; the config files exist only there:
   ```bash
   python3 scripts/build_investor.py staging web --options <main>/production/investor/config/web.local.json --targets <main>/production/investor/config/targets.local.json
   ```
3. Make an empty scratch folder, copy this skill's `assets/firebase.json` into it and `build/web` to `public/investor`, then from that folder:
   ```bash
   firebase hosting:channel:deploy <channel> --project shehnat-staging --config firebase.json --expires 14d
   ```
   Channel: `ui-pr229` for `ui-by-claude`. For any other branch, ask.
4. Check the link answers 200 and its `main.dart.js` matches the build. Give the link, and say what was not checked (you do not sign in; the staging server may be older than the app).

## 6. Merge only on yes

Ask: merge `declutter/<page>` into `<branch>`? On yes, merge where `<branch>` is checked out and push it. If that checkout has uncommitted changes, the merge conflicts, or tests fail on the merged result, stop and report. Keep `declutter/<page>`; remove only the temporary worktree.

End with a few short lines: what left the screen, what stayed, test result, link.
