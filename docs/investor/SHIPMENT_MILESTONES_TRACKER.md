# Shipment milestones tracker (PR #211)

Updated 23 December 2026. Groups A–D are integrated. Workflow runs for the exact head are recorded in the PR #211 description, not here.

| IDs | Group | Status |
| --- | --- | --- |
| SM-01–02 | A: baseline | Done. Baseline was failing (2 analysis issues, 2 of 6 tests); fixed in `df6b64b7`. |
| SM-03, 07, 08, 13, 14 | B: contracts and correctness | Done. Contract findings in the architecture document. |
| SM-04–06, 12 | C: Demo parity and screens | Done. One revision-scoped timeline per shipment. Demo has one shipment and one revision per deal. |
| SM-09–11, 15 | D: presentation | Done. Connector layout, localized strings, single announcement, RTL, dark `ThemeData`, 200% text, mobile/tablet/desktop. PR #212 has no code overlap. |
| SM-16 | E: acceptance | Local: analysis clean, 696 tests passed, web build of both screens checked in a browser with synthetic data. **Not accepted:** `production-investor.yml` and `investor-native-smoke.yml` reject manual dispatch from any ref but `main` (`native-acceptance.mjs`), and their pull-request triggers target `main` only. Only the supplementary `investor-manual-test-evidence.yml` can run Web, Android and iOS builds on this branch. Policy gates remain unrun. |

## Open dependencies and decisions

- Product wording: a written-off shipment reports stage 5 and is labelled "Goods sold".
- `homeStage` says "Loaded" and "Settled"; the database seeds say "Loaded at port" and "Profit paid out".
- Stage 6 has no API caller.
- The opportunity plan view (`_CurrentOpportunityPlan` in `pages.dart`) still shows raw stage numbers.
- Response lacks actual event time, reasons, delayed/blocked/skipped status, expected dates and milestone or shipment IDs.
- `AGENTS.md` says "No skip CI"; the owner's saved preference is `[skip ci]` for intermediate commits. An acceptance candidate must run CI.
