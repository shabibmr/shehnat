# A05 SHS-05 design: dedicated shareholder settlement executor

Draft 16 December 2026. Design and reservation request only. No SQL, source or gate changes beyond the 221 fix below. The migration number is not assumed.

## Goal
SHS-05 in `workstreams/A05.md`: a gated, atomic executor that posts an approved shareholder settlement (SHS-04, migration 221) in one transaction: allocations, distributions, one journal, an immutable receipt, audit, outbox, and listing completion. Replay returns the same receipt. It changes no gate; every gate stays false outside disposable CI transactions.

## Finding fixed first (221)
`v11_shareholder_settlement_distribution_plan` labelled the Reserve line `reserve`, but `settlement_distributions.distribution_kind` (007) only accepts `reserve_share`. Any shareholder deal with a positive Reserve amount would have failed at the first distribution insert in SHS-05. 221 is unmerged and unapplied outside this branch, so it is corrected in place: the plan now emits `reserve_share`. The 221 test now asserts a positive Reserve line and that every plan kind is one the table accepts. No other 221 object changes.

## What exists
- 209 `execute_v11_general_settlement` is the pattern: permission, READ COMMITTED, replay by diagnostic, gates, `lock_v11_general_settlement_sources()`, re-check under locks, listing and ledger-account locks, post-lock revalidation, version and allocation and distribution inserts, `ledger_post`, escrow-closure check, receipt, settlement posted, listing completed, stage 6, audit, outbox.
- 221 `settlement_v11_shareholder_decisions` (plan, plan hash, source digest, owner exception digest) and `assert_v11_shareholder_decision_current(uuid)`, which re-runs prepare and compares plan hashes. It says `postingAuthorized=false`, `executionEnabled=false`.
- 007 allows `shareholder_share_cents` and `reserve_share_cents` on `settlement_versions`, and the distribution kinds `shareholder_share` and `reserve_share`, with `shareholder+reserve <= treasury_profit`. The distribution trigger already handles those kinds.

## Why 209 cannot be reused as is
1. `execute_v11_general_settlement` reads `settlement_v11_financial_decisions`; shareholder decisions live in their own table, so it finds nothing.
2. `assert_v11_execution_records` hard-codes `shareholder_share_cents=0` and `reserve_share_cents=0`, and reads the general decision.
3. `v11_specialized_decision` recognises only the shortfall scope, so a shareholder receipt would be treated as general.
4. `settlement_guard_state`, `guard_v11_execution_receipt`, `check_v11_execution_commit` and the composed `trade_guard_listing` branch all test the general or shortfall gates only.
5. The calculation carries `shareholder`, `reserve` and `treasuryProfit`; the 209 version insert writes 0 for both shares.

## Proposed objects (one new additive migration, number to be granted)
1. `v11_shareholder_settlement_execution_enabled()`: gate, default false, not editable, same shape as 208 and 221.
2. `execute_v11_shareholder_settlement(actor, diagnostic, candidate_hash, plan_hash)`: copy of the 209 flow with these differences. It reads `settlement_v11_shareholder_decisions`; it requires the 221 approval gate, the new execution gate and `internal_funding_enabled()`; after taking the locks it calls `assert_v11_shareholder_decision_current` and also compares the fresh plan to the stored plan and hash; it writes `shareholder_share_cents` and `reserve_share_cents` from the candidate calculation; it takes the same ledger-account and listing locks and the same advisory key (`settlement-v11:<diagnostic>`), so a general and a shareholder execution of one diagnostic cannot both run. Executor must differ from the candidate maker and the approver, and must hold the Treasury permission.
3. `assert_v11_shareholder_execution_records(receipt)`: the 209 record assertion with shareholder and Reserve shares, the shareholder decision table, and the typed plan. Compares allocations, distributions, journal lines and amounts to the stored plan exactly.
4. `v11_specialized_decision` extended (create or replace, same signature) so the receipt guards route shareholder diagnostics to the shareholder gates. The shortfall branch stays as it is.
5. Receipt guards: composed copies of `guard_v11_execution_receipt`, `settlement_guard_state` and `check_v11_execution_commit` that add a shareholder branch and leave the general and shortfall branches untouched. The listing guard patch is composed the same way, with the check that the listing becomes `completed` only with a shareholder receipt.
6. Exclusivity: a diagnostic with a shareholder decision cannot have a general or shortfall decision, and the reverse (221 already blocks the first direction; this adds the second at receipt insert).
7. Outbox event `settlement.posted` with `settlementScope` in the payload, and audit action `settlement.v11.shareholder_execute`, in the same transaction.

## What must stay true
- One journal, kind `settlement_v11_distribution`, idempotency key `settlement-v11:<diagnostic>`, balanced, escrow closes to exactly zero.
- Allocations, distributions and journal lines equal the approved plan, line for line. Buyer odd cent, shareholder shares and Reserve remainder come from the approved plan, not recomputed differently.
- Zero distribution completes with no journal.
- A direct generic reversal of the journal is still denied (`check_v11_settlement_journal`); correction stays with the approved correction adapter.
- No HTTP route is added. The function is operator-only through the restricted runtime until A01, A04 and B01 settle the entry point.

## Not changed
Migrations 198 to 217, the 208 table and guard, the general and shortfall executors and gates, the ledger primitives, and every gate default.

## Tests (dedicated A05 file, disposable transactions, gates closed before commit)
- Positive on the genuine fixtures (waiver, distinct buyer, overdue, overrun): approve, execute, receipt, journal equals plan, escrow zero, listing completed, stage 6, audit and outbox once, exact replay returns the same receipt, conflicting replay is 40001.
- Positive Reserve line, positive Treasury profit with buyer odd cent, loss case, zero case, and a case where the owner exception was signed by a different owner than the approver.
- Negatives: gate off (each of the three); executor equal to maker or approver; executor without Treasury permission or revoked mid-way; stale source; changed wallet or platform account; changed listing; tampered decision between approval and execution; second execution under a general decision; general receipt under a shareholder decision; direct insert of a receipt, version, allocation or distribution; update, delete, truncate of any child; direct reversal; restricted-runtime denial; READ COMMITTED required; rollback leaves no partial rows; concurrency with a Treasury funding command and a second executor.
- Runs on PG17 and PG18, plus the restricted onboarding login.

## Impact and locks
- One new migration file: one exclusive reservation from B01 (222 or the next free number after B01 refreshes the applied inventory; main now holds 211, 213, 216, 218 and 219).
- No shared source files. New tests in one new A05 test file.
- Consumers: A04 and A07 outcome and statement reads (later), B01 and A01 for the HTTP entry point (later).

## Open questions
1. **Owner exception at execution.** Confirm execution re-checks only that the exception digest in the plan is unchanged, not that the signer still holds the owner role (B01 ruled the signer is the immutable historical actor).
2. **Gate name.** `finance.v11_shareholder_settlement_execution_enabled`, following 208 and 221. B01 to confirm.
3. **Closure.** Confirm a shareholder deal completes the listing and moves to stage 6 exactly as the general path does, since D3 and D6 leave excess and loss cases to per-case approval.

## Draft request to B01 (not posted)
> A05 #147 SHS-05: request one exclusive new additive migration filename and ID after your current inventory. Contents per `docs/production/settlement/A05-SHS-05-DESIGN.md`: gate `v11_shareholder_settlement_execution_enabled()`; `execute_v11_shareholder_settlement(uuid,uuid,text,text)`; `assert_v11_shareholder_execution_records(public.settlement_v11_execution_receipts)`; create-or-replace of `v11_specialized_decision(uuid)`, `guard_v11_execution_receipt()`, `settlement_guard_state()`, `check_v11_execution_commit()` and the `trade_guard_listing()` completion branch, composed so the general and shortfall branches are unchanged. Depends on 201, 208, 209, 217, 221. No shared source files. Gates stay false. Please confirm the number, the gate name, and that composing these installed guards is inside the lease.
