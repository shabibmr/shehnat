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

## Cycle 2 — wallet and receipt transport integrity

At prior exact HEAD fa77455360a488d520475660a9cc7e77d046fd77, native workflow 49179592293 gate job 151289125251 explicitly reported final acceptance DEFERRED in iteration mode (Web selected, Android/iOS skipped); no native compile failure and no rerun. Deal Broker 49179592318 passed not-applicable gate only. Investor 49179592311 was still running when inspected. Main unchanged, PR #135 head ded42856c788446510f3ef177a84a0ea74780859 now independently implements bank form validation, uncertain bank submission recovery, manual funding copy, payout/hold status presentation and retry guidance. Do not duplicate those changes.

A02 now rejects non-USD or negative spendable/withdrawal/compliance wallet projections at JSON parsing, following migration 004 account invariants, preserving large exact cent strings and signed journal rows. Both existing reviewed and legacy withdrawal POST handlers now set no-store before authorization/command execution; restricted HTTP regressions assert closed-gate responses and create/replay receipt headers while existing one-hold/balance assertions remain. No new endpoint, schema, permissions, gate or migration. Fresh applicable CI required.

Manual funding pending/rejected staff rows are not payment_requests until approval (153/158); migration 156 exposes posted request and reversal history only. Do not invent unverified external payment status or expose staff evidence; determine approved customer-visible pending/rejection projection and stable cursor identity before extension. Definitive outcome discovery remains coordinated with #131. No requirement closed on the basis of authored tests.
