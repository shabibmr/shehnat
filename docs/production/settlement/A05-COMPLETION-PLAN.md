# A-05 completion plan

Written 15 December 2026 from PR #147 (`feat/backend-batch4b-financial-completion`) and `production/backend/workstreams/A05.md` on that branch. The checkout this file sits in is main at `a9b768bd`, without #147.

Nothing is deferred, so every pending item below is in scope. The order follows dependencies, not priority. The gates stay closed throughout, and every migration is additive: nothing changes in 198–210, and 212 and 217 stay as they are.

## Step 0: unblock before writing SQL
Work in this step is mostly coordination and decisions.

1. **Owner decisions (SHS-01, Group 05).** Recorded in `A05-OWNER-DECISIONS.md` (D1 to D20, owner, 15 to 16 December 2026). The code follows that log and must not invent anything beyond it.
   - Decided: D1 to D20. This includes the 2026-12-16 questionnaire (PR #168): D6 loss beyond capital is paid by Treasury with no cap, per-case Owner and Finance approval, Reserve untouched; D11 the 19 rules plus D1 to D18 are complete for the v1.1 build, with the signed specification handled outside the system; D12 Sharia and D13 related-party documents and reviewer are handled outside the system (D13 relaxes #168 `#15`); D15 keeps the migration 054 two-person emergency cancellation and refund, only before any shipment work starts (no new SQL); D19 frozen investors are credited at payout with withdrawals held, and $0 deals close with a $0 receipt; D20 insurance and salvage are split pro-rata through escrow (fee only on overall profit) and Shareholder status changes apply to future deals only.
   - Nothing is open. The signed specification, Sharia verification and related-party documents are owner-handled outside the system and block no code.
   - Each decision gets a short signed note in `docs/production/settlement/`.
2. **Documentary items (D11, D12, D13).** Handled by the owner outside the system. They do not gate migration 201 or any code step.
3. **B01 requests.** Chase 7715891014 (SQL reservation), 7715777073 (HTTP handoff), 7716405997, 7716448753 and 7718390913/7718391745 (migration 218 shared review).
4. **Migration numbering.** Confirm the applied inventory before allocating. Gaps are not free numbers. Take one exclusive reservation per migration (218 onward) in the B01 ledger.
5. **Shared file locks.** Request leases on `app.ts`, `db.ts` and the shared API artifacts. #121 and #124 hold locks on shared files, so rebase or close them first, per Phase 0 of `BACKEND-COMPLETION-GUIDE.md`.
6. **Working rules.** Rebase #147 on main, keep it draft, and push with `[skip ci]` except for the exact-head acceptance runs.

**Done when:** every decision has an owner and a written answer (none open), and every needed lease and migration ID is granted.

## Step 1: shareholder settlement core (SHS-01 to 05)
1. **SHS-01.** A source validator for the pinned classification, eligibility and terms, with independent approval. Reuse migration 217's validator and add negative cases.
2. **SHS-02.** Real Treasury funding approval and a journal with original contribution weights. Extend the waiver fixture to fully cover funding and overdue cases. Mark this part done only when the overrun and refund-specific fixtures also pass.
3. **SHS-03.** Add a typed distribution and persisted destination verification, using the exact split and the buyer odd cent. Assert that the total is conserved.
4. **SHS-04.** An immutable typed approval bound to the source, candidate and plan digest. It must authorize again after the lock is taken.
5. **SHS-05.** A dedicated gated atomic executor in a new additive migration, using the 209 and 210 pattern. Per D19 it credits a frozen or suspended beneficiary's wallet while keeping their withdrawal hold, and a $0 distribution closes with a $0 receipt and no ledger transfer.
   - It writes allocations, journal, receipt, audit and outbox in one transaction.
   - Replay returns the same receipt.
   - Closure checks run in the same transaction.
   - Test positive, loss and zero cases, rollback, replay, actor revocation and restricted-runtime denial.

**Done when:** a shareholder listing runs from approval to a posted immutable receipt on PG17 and PG18 with the gates open only inside disposable CI transactions.

## Step 2: shareholder edge cases (SHS-06 to 09, RDC-07)
1. **SHS-06.** A real posted shareholder shortfall through approved domain workflows, not a fixture insert.
2. **SHS-07.** Receipt-bound recovery that classifies principal and profit against the original weights, with the bank claim identity verified.
3. **SHS-08 and RDC-07.** Genuine Treasury profit classification and Reserve income, tested against concurrent authorized transfers. The opening balance never counts as income. Test contention, rollback and replay.
4. **SHS-09.** Direct generic reversal is denied and the original record is untouched. Add a shareholder-specific test, because the existing Reserve test doesn't prove it.

## Step 3: Groups 03 to 05 (corrections, late recovery, expenses)
These can run in parallel once Step 1's executor exists.

- **Group 03, corrections.** Real approved adjustments, additional credit, and recovery or discharge, reconciled to the original source. Spendable balance never goes negative, and nothing is offset or debited automatically. Suspended wallets are handled, and a zero-distribution case completes. Original settlement, audit and outbox rows never change.
- **Group 04, late recovery.**
  - Extend first recovery to shareholder principal and profit.
  - Cover pre-settlement, cumulative, partial, excess and post-settlement cases only where the policy allows.
  - No new fee or manager share.
  - Test duplicate bank references across modules and exact balances.
  - Fix the existing SQL replay and trigger gaps through additive SQL.
- **Group 05, expenses and retention.**
  - Pay approved unpaid expenses once, with no double deduction and an independently approved unused-retention adjustment.
  - Cover the insufficient and excess retention cases.
  - Add the shareholder floor, buyer odd cent and Reserve remainder.
  - Add related-party market comparison, exceptional loss and the active-listing transition, which stay blocked on the Step 0 decisions.

## Step 4: lifecycle and reconciliation (Group 06)
1. Reconcile source, amendment, allocation, journal, subledger, escrow, bank claims and protected balances. Report discrepancies read-only and immutably. Include the same-wrong-beneficiary check against the approved plan.
2. Finish outcome discovery for every command kind, bound to actor, request, version and payload, with no cross-party reads.
3. Add the HTTP enum extension and API composition with B01, A01 and A04.
4. Separate investor completion from listing closure, and add the participant projection and pagination.
5. Prove real posted fixtures for original-source refunds and corrections.

Coordinate with A03 (bank facts), A04 (read contract), A06 (outbox) and A07 (statements).

## Step 5: acceptance (SHS-10, RDC-08)
1. Run the exact HEAD on PG17 and PG18 with all migrations, upgrades and restore jobs.
2. Reconcile the 56 barriers and 112 triggers, and keep the global fallback until safe equivalent behavior is proven and authorized.
3. Record the head SHA, PR, job IDs, changed files and handoffs in A05.md. Tick boxes only with evidence.
4. Close the register: the four remaining parents, 19 policy items and 25 residuals.
5. Ready-for-review needs explicit authorization, and so do merge, deployment, live migration and switching finance on.

## Outside A-05 but needed for the phase to finish
Phase 2 of `BACKEND-COMPLETION-GUIDE.md` also needs the Treasury cancel and re-propose test, suspended-party handling at settlement, A07 statements and A06 notifications. Their owners are A07, A06 and B01.

## Risks
- **Policy gaps:** if Step 0 decisions don't arrive, Groups 04 and 05 stall. Those items would move to "out of version 1" only if the owner decides that.
- **Lock contention:** shared files are held by #121 and #124, so late rebases are likely.
- **Migration clashes:** ID gaps between 212 and 217 may be taken by other branches.
- **Draft CI:** the investor web and native gates keep failing until those gates are enabled.
