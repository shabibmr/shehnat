# Shipment milestones tracker (PR #211)

Stopped after Group B by owner instruction, 23 December 2026. No CI has run on any commit of this branch. Nothing here is acceptance evidence.

| IDs | Group | Status |
| --- | --- | --- |
| SM-01–02 | A: baseline | Done. Baseline was failing (2 analysis issues, 2 of 6 tests); fixed in `df6b64b7`. |
| SM-03, 07, 08, 13, 14 | B: contracts and correctness | Done. Contract findings in the architecture document; last matching event is current; a current stage with no event is stated separately. 25 tests passed locally (milestones, contract, collection, hardcoded strings); analysis clean. |
| SM-04–06, 12 | C: Demo parity and screens | Committed as `cc82736c` on `sm/group-c`, **not integrated or reviewed**. Its agent reports 676 tests passed and clean analysis on that branch, which predates the Group B commits. Demo has one shipment and one revision per deal. |
| SM-09–11, 15 | D: presentation | Partly done: both strings localized and duplicate announcement fixed (`df6b64b7`). Connector layout and its tests are on `sm/group-d-wip` (`898e6bc4`), analysis clean, **tests not run**. RTL, dark theme and text scaling not verified. PR #212 coordination not done. |
| SM-16 | E: acceptance | Not started. |

## Open dependencies and decisions

- Product wording: a written-off shipment reports stage 5 and is labelled "Goods sold".
- `homeStage` says "Loaded" and "Settled"; the database seeds say "Loaded at port" and "Profit paid out".
- Stage 6 has no API caller.
- The opportunity plan view (`_CurrentOpportunityPlan` in `pages.dart`) still shows raw stage numbers.
- Response lacks actual event time, reasons, delayed/blocked/skipped status, expected dates and milestone or shipment IDs.
- `AGENTS.md` says "No skip CI"; the owner's saved preference is `[skip ci]` for intermediate commits. An acceptance candidate must run CI.
