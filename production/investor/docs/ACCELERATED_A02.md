# Accelerated Investor Cycle A02 — Banking, funding and withdrawals

Baseline: `10363c478b0dd785a2b9127741aeb5f219bfac00` (PR #137 merged). Independent of A01 / draft #135. Source: Issue #93 and the completion plan (B04-01–14, B05-01–20, B08-01–16), ADR 0025, MANUAL_BANK_TASKS.md, migration 152–161, and existing wallet and withdrawal contracts.

## Scope reconciliation (initial, not acceptance)

| Scope | Evidence / disposition |
|---|---|
| B04-01–07, B04-09–12, B04-14 | Main has party bank list/add/remove and staff verify/reject endpoints and Investor screens from #133; bank proof, encrypted identifiers and version checks exist. Country-specific validation beyond existing country controls, default mutation, full history, return workflow and onboarding integration require contract/policy reconciliation. |
| B04-08, B04-13 | Default flag and paginated verified options from #109; distinguish full account register from eligible options; no new default mutation inferred. |
| B05-01, B05-09–12, B05-17–20 | ADR 0025 approves interim manual USD bank operating model; #133 and #137 provide independent staff recording/approval, ledger credit/reversal, outbox, history overlay and reconciliation. No real-money authorization or payment initiation from Investor. |
| B05-02–08, B05-13–16, B05-19 | External gateway remains unselected; preserve existing verifier/lookup diagnostics and unresolved provider-specific policy. Manual history is not external finality evidence. |
| B08-01–16 | Existing reviewed version-pinned withdrawal, durable same-key recovery, holds and staff manual claim/send/confirmation/failure in #133/#137. External payout provider, fee and cancellation rules, definitive uncertain-result recovery and investor receipt/status completeness require further reconciliation. No client payout or hold release added. |
| INV-11/12/13; DEF-11, GAP-040–059, DEP-09 | Preserve all source IDs and outstanding UAT; statement and wallet refresh must remain authoritative. |

## First non-overlapping implementation

Migration 156 orders owned top-up history by descending created_at and UUID. The client previously checked cursor identity and duplicates but could accept a newer, non-overlapping continuation or an unordered page. Validate date parsing, chronological order, exact timestamp ties and the cross-page boundary while retaining legacy bounded history, terminal empty pages, exact cents, reversal status and read-only behavior. Regression tests authored in top_up_history_test.dart. On web, do not infer UUID tie order from equal truncated DateTime values where raw timestamps differ.

PR #135 at inspection head ac39facefc0d91b9adea51658392c4374c10d0cd already modifies the bank/withdrawal UI, models, tests and top-up page, and canonical trackers. This candidate intentionally changes only the top-up history model, its dedicated tests and this separate scoped record. Coordinate overlapping files and canonical tracker updates before final acceptance; do not duplicate or overwrite #135. PR #131 financial outcome work stays separate.

## Acceptance / remaining

No tests or CI passes claimed yet. Draft development under CI Policy V2; exact-head selected build, mandatory checks and final synchronized all-platform acceptance required. MB-02 legal confirmation, MB-03 receiving account/operator assignment, MB-46 staging UAT, unresolved POL decisions, all 25 backend residuals, consolidated browser acceptance and closed financial gates preserved. No migration, deployment, merge or financial activation.
