# A05 SHS-04 design: dedicated shareholder settlement approval

Draft 16 December 2026. Design and reservation request only. No SQL, source or gate changes. Names are provisional and no migration number is assumed.

## Goal
SHS-04 in `workstreams/A05.md`: an immutable, typed, independent approval of a shareholder settlement, bound to the source, candidate and plan digest, and re-authorized after the writer locks are taken. It authorizes nothing by itself. Posting is SHS-05.

## What exists (read from `a632afb0`..`7bf18fe5`)
- 208 `settlement_v11_financial_decisions` (one row per diagnostic, immutable, plan and plan hash) with `prepare_v11_general_settlement_decision` and `decide_v11_general_settlement`. These refuse shareholder listings ("specialized case pending").
- 208 shortfall path shows the specialized pattern: capture and review a source, preview, prepare, approve. It reuses the same table through `plan->>'settlementScope'` and a replaced shared guard trigger.
- 208 `v11_general_settlement_distribution_plan(jsonb,uuid,uuid)` resolves destination accounts and journal lines, but rejects any non-zero shareholder or Reserve amount.
- 217 `v11_shareholder_settlement_source(uuid)`: operator-only read-only source validator returning `sourceDigest`.
- SHS-03 `shareholder-distribution-destinations.ts`: read-only destination checker in application code.

## Finding that shapes the design
The SHS-03 destination checker runs in application code, so a database approval cannot trust its digest. The approval must compute the typed distribution and destinations itself, in SQL, at approval time and again at execution. So SHS-04 needs a SQL distribution-plan function for shareholder cases. The TypeScript checker stays as an operator cross-check.

## Proposed objects (one new additive migration, number to be granted)
1. `v11_shareholder_settlement_approval_enabled()`: gate, default false, not editable, same shape as 208 gates.
2. `v11_shareholder_settlement_distribution_plan(p_calc jsonb, p_manager uuid, p_escrow uuid)`: like the 208 function but allows the shareholder and Reserve lines. Lines: participant payout, manager share, Treasury payout, shareholder share (buyer then manager, odd cent to buyer), Reserve, platform fee. Resolves one wallet per party, exact `platform:treasury`, `platform:reserve`, `platform:revenue`, USD only. Rejects missing destinations, duplicate beneficiaries, anything outside the pinned buyer and manager, and unbalanced totals. Output includes `journalLines` and `postingAuthorized=false`.
3. `settlement_v11_shareholder_decisions`: a dedicated table, not the shared 208 table, so the shared guard trigger is not replaced. One row per diagnostic. Columns: diagnostic, candidate hash, listing, listing version, `source_digest` (from 217), `plan` and `plan_hash` (typed plan with `settlementScope='shareholder_treasury_profit'`), `decided_by`, `decision` (`approve_settlement` or `return_for_correction`), `reason`, `decided_at`. Row security on, privileges revoked, update, delete and truncate rejected by the existing `common_reject_mutation`.
4. `prepare_v11_shareholder_settlement_decision(actor, diagnostic, candidate_hash, source_digest, decision)`: builds the typed plan from live state. Checks: current Treasury permission; maker, capturer, source reviewer and calculation reviewer all differ from the approver; the pinned shareholder rule and terms hashes; `v11_shareholder_settlement_source` recomputed and equal to the supplied digest; candidate recomputed and equal; listing live and unchanged; blockers other than the documentary ones empty (see open question 1); distribution plan from item 2.
5. Insert guard trigger on the new table that re-runs the prepare function and rejects any plan or plan hash that differs (same idea as 208).
6. `decide_v11_shareholder_settlement(actor, diagnostic, candidate_hash, source_digest, decision, reason)`: gate check, repeatable-read or serializable only, listing row lock, exact replay returns the stored row, any differing replay is a 40001 conflict, audit row `settlement.v11.shareholder_financial_decision`. Returns `postingAuthorized=false`.
7. `assert_v11_shareholder_decision_current(decision_id or diagnostic)`: read helper for SHS-05 that re-runs prepare under the execution locks and compares plan hashes. This is the "post-lock authorization".

Exclusivity: the new insert guard also refuses a diagnostic that already has a row in `settlement_v11_financial_decisions`. The general path already refuses shareholder listings, so the two cannot both approve one diagnostic.

## What the approval digest binds
`plan` contains diagnostic id, candidate hash, source digest (217), terms hash, rule parameters hash, rule version, listing and version ids, the full typed distribution with account ids, journal lines, escrow account, distributable amount, approver, and the independent reviewers. `plan_hash` is the sha256 of the plan text, as in 208.

## Not changed
Migrations 198 to 217, gates (all stay false), the shared 208 guard and table, ledger posting, the general approval path, and the TypeScript destination checker.

## Tests (dedicated A05 file, disposable transactions, gates closed before commit)
- Positive on the three genuine fixtures (waiver, distinct buyer, overdue) and the overrun fixture: approve, replay returns the same plan hash.
- Negatives: maker, capturer or either reviewer as approver; approver without current Treasury permission; stale candidate; stale source digest; changed wallet or platform account; changed listing; wrong decision; duplicate or conflicting replay; update or delete or truncate of a decision; direct insert with a forged plan; restricted runtime denied; gate off; non-serializable isolation.
- Exclusivity: a general decision exists first, or a shareholder decision exists first.
- Post-lock helper: passes unchanged, fails after a tamper made between approval and the helper call.

## Impact and locks
- New migration file: one reservation from B01 (number not assumed; 218 is reserved to A05 for late-recovery integrity and A02 #149 also holds a 218 file, which B01 is resolving).
- No shared source files. New tests in the existing dedicated A05 test files or one new A05 test file.
- Consumers: SHS-05 executor (reads decision and calls the helper), A04 and A07 outcome and statement reads (later), A01 actor authorization (reuses `treasury_require_permission`).

## Open questions
1. **Documentary blockers.** Decided by the owner on 2026-12-16 (D16): the owner may approve with a signed, permanently recorded exception that accepts the unverified related-party and Sharia paperwork. The design therefore adds an `owner_exception` object to the typed plan (exception text, signer, time, the blocker codes it accepts), signed only by a user holding the owner role, and bound into the plan hash. Without the exception the approval is refused while the blocker is present. D12 and D13 are handled outside the system (2026-12-16); the exception only records in the system that the paperwork was not checked there. Still to confirm: whether the owner signer may also be the approver, and whether the exception needs its own audit action. Risk to flag: the platform would settle money on a shareholder deal with the Sharia and related-party documents unchecked, which the owner has accepted but legal and Sharia advisers may not.
2. **Reserve account identity.** One reserve account exists today. Confirm Reserve income in a shareholder deal always goes to that account (RDC-07 is still open).
3. **Gate name.** `finance.v11_shareholder_settlement_approval_enabled` follows the 208 naming. B01 to confirm.

## Draft request to B01 (not posted)
> A05 #147 SHS-04: request one exclusive new additive migration filename and ID, no number assumed, after your current inventory (218 is reserved to A05 for late-recovery integrity and A02 #149 also holds 218). Contents per `docs/production/settlement/A05-SHS-04-DESIGN.md`: gate `v11_shareholder_settlement_approval_enabled()`; `v11_shareholder_settlement_distribution_plan(jsonb,uuid,uuid)`; table `settlement_v11_shareholder_decisions` with immutability triggers; `prepare_v11_shareholder_settlement_decision(uuid,uuid,text,text,text)`; insert guard trigger; `decide_v11_shareholder_settlement(uuid,uuid,text,text,text,text)`; `assert_v11_shareholder_decision_current(uuid)`. All SECURITY INVOKER, fixed search_path, revoked from PUBLIC and `shehnat_api_trade`, no changes to 198 to 217 or to shared triggers, gate default false. Actors: existing Treasury permission, independent of maker, capturer and both reviewers. Dependencies: 201, 208, 217; consumer SHS-05. Test impact: new A05 tests only. No shared file edits. Please also rule on open question 1.

## B01 disposition (16 December 2026) and exception intake (D17)
B01 reserved `database/migrations/221_settlement_v11_shareholder_approval.sql` exclusively for A05 (#152 comment 7750508953, register at B01 `5a9f3e51`). On merge, main already had `221_withdrawal_cancellation_and_audit.sql`, so the applied file is `224_settlement_v11_shareholder_approval.sql`. Dependency order 201, 208, 217, 224. Scope is the seven objects above. Conditions: keep Treasury permission and approver independence; the owner exception is immutable inside the plan and the plan hash; owner status uses `public.common_is_owner`; the exception satisfies no other blocker; dedicated audit action `settlement.v11.shareholder_documentary_exception_accepted` in the same transaction, none on exact replay; PG17 and PG18 exact-head acceptance. B01 requires the signature or evidence intake to be confirmed before SQL is written.

Proposed intake for B01 to confirm (D17, typed in-system confirmation). This is an adjustment to the reserved scope, so it is a request, not an assumption:
- New immutable table `settlement_v11_shareholder_exceptions` (update, delete and truncate rejected, row security on). Columns: id, diagnostic, listing, listing version, candidate hash, source digest, blocker code (must be exactly `related_party_and_sharia_documentary_verification_pending`), canonical exception text (1 to 2000 characters), `signed_by`, `signed_at` (database `clock_timestamp()`), `exception_digest` (sha256 over the canonical text and all identifiers).
- New function `sign_v11_shareholder_documentary_exception(actor, diagnostic, candidate_hash, source_digest, blocker, text)`: `common_is_owner(actor)` required, gate on, source digest and candidate recomputed and equal, exact replay returns the stored row, any differing replay is a 40001 conflict, writes the dedicated audit action in the same transaction.
- `prepare` and `decide` take the exception digest, check the stored row against the live source, and place an `owner_exception` object (digest, signer, signed time, blocker code) in the plan so it is bound into the plan hash. A decision without an exception is refused while the blocker is present.
- Signer and approver may be the same owner only if that owner also passes Treasury permission and is distinct from the maker, capturer and both reviewers.
- Known weakness: proof rests on the authenticated login. Staff MFA is still open in A01, so until it lands the confirmation is only as strong as the session.

## A01 review and D18 (16 December 2026)
A01 reviewed the D17 intake on #152 (comment 7750951172) and concurs with a session-bound typed confirmation on these conditions, all adopted here:
- The signer is the server-resolved actor from the verified token; the request body cannot supply it. A test must show that a different owner ID in request inputs cannot change attribution. This needs a trusted HTTP entry point, which touches shared routing files outside reservation 221, so it needs separate B01 coordination.
- `sign_v11_shareholder_documentary_exception` must serialize with concurrent suspension, owner revocation and role deactivation: lock the user and role rows before the check and insert, as 063 does with `FOR SHARE NOWAIT`.
- When the signer also approves, the current Treasury permission and all four independence checks remain.
- `signed_at` records when the database recorded the confirmation, not when the owner authenticated or typed it. Document this, keep the first timestamp on exact replay, and commit the row and its audit event in one transaction.
Owner decision D18: accept today's staff login check. No fresh re-login and no provider revocation check; either would need separate A01 work. B01 retains the final intake ruling.

