# SHEHNAT-FBR-001 v1.1 — implementation register (14 December 2026)
Owner-confirmed policy items as supplied in current development instruction. This is an implementation reconciliation, not a substitute for the complete signed 22-decision specification. 19 consolidated items available; other three not inferred. No activation, publication, or live execution. Preserve v1.0 historical calculator, pinned terms and rules. Source: business requirements §§5.4,6.3,11, ADRs 0001–0004/0023, v1.0 candidate and explicit owner decisions.

| Owner item | This cycle | Remaining production implementation |
|---|---|---|
| 1 Half-up fee, capped | Versioned pure calculation | Bind to trusted immutable rule and source records |
| 2 Largest remainder all contributors | Existing signed exact allocator reused | Complete source/beneficiary validation |
| 3 Loss beyond capital | Exceptional review required, no distribution | Typed individual approval/exception lifecycle |
| 4 Zero distribution | Nonposting plan, separate independent approval required | Durable approval and completion without artificial journal |
| 5 Suspended participant wallet credit | Wallet destination, restriction remains explicit | Verify existing wallet/withdrawal compliance at posting |
| 6 Shareholder aggregate floor, remainder reserve | Pure calculation on pinned share bps | Trusted shareholder classification and distribution ledger |
| 7 Odd cent buyer | Pure split, same beneficiary once | Source-bound buyer/manager identities |
| 8 Reserve to Treasury | Independent owner-approved transfer plan, balance bound | Actual owner authorization, durable command and journal |
| 9 Late recovery | Original contributor exact allocation, no fee or manager share | BE-20-R5 trusted source, approval, immutable posting |
| 10 Treasury late recovery | Verified principal/profit evidence required; split profit only | Accounting classification and receipt evidence |
| 11 Correction | Version-bound reference adjustment and hash, historical rows unchanged | Immutable adjustment tables, real authorization and atomic journal |
| 12 Unrecovered overpayment | Recoverable plan, no automatic debit or negative wallet | Receivable ledger, audited recovery workflow; no offsets inferred |
| 13 Approved unpaid expense | Outstanding recognized as cost, listing-specific retention | Liability records, escrow protection and independent approval |
| 14 Expense payment | Protected balance and liability decrement, no second cost deduction | Actual payable settlement and reconciliation |
| 15 Unused retention | Independently reviewed release limit; allocation/fee policy unresolved | Adjustment posting after policy and allocation validation |
| 16 Excess retained expense | Case-specific review required | Typed case approval and funding treatment |
| 17 Investor completion separate from closure | Distinct closure candidate, no authority | Persist separate lifecycle, integration and stage semantics |
| 18 Related-party comparison | Required documented comparison, review separation, no tolerance | Actual document validation and independent reviewer access |
| 19 Sharia approval | Owner confirmation recorded; documentary verification pending | Compliance evidence verification before release |

Explicit unresolved: expense-adjustment fee treatment, recovery offsets, active-listing transition, provider-specific policies, additional decisions not supplied. All plans are non-executable; actor IDs, approval IDs, evidence flags and classifications are inputs, not verified authority. No changes to migration 007, existing versions, or financial gates. Need authoritative database-backed source validation, exact locked proposal/approval, atomic journals, idempotency/receipts, application contracts and PG17/18/browser/staging acceptance. No residual closed.

## Cycle 7 database evidence foundation
Candidate migration 154 derives approved and closed expenses from the existing domain approval records, verifies payment journal identity and exact account movement, and stores paid and outstanding amounts separately with the existing immutable preparation revision. Pinned financial rule identity, calculation version, parameters and terms digest are evidence, not proof that v1.1 is activated. Candidate retention and insufficient-cash diagnostics do not restrict or move actual escrow. No payment adapter, fee treatment, active-listing transition, adjustment or offset rule inferred. Actual liability lifecycle and retention enforcement require consistent writer locks and independently authorized execution. All 19 owner items remain tracked.

## Cycle 8 database arithmetic and typed candidate
Candidate 155 independently calculates exact-cent v1.1 amounts in PostgreSQL using integer quotient/remainder arithmetic; binds the calculation to the persisted source and liability evidence hashes, pinned original rule/terms, and existing shareholder approval identity. Versioned candidate review records arithmetic examination or return for correction, not actual financial approval. Re-read source under listing lock, no universal writer freeze or retention protection. Old rules are neither repinned nor published. Actual payment, settlement, adjustment, recovery, Reserve and listing lifecycle changes remain gated. Parity with BigInt and actual disposable overrun fixture regressions authored; fresh CI pending.

## Cycle 9 gated retention enforcement
156 implements an actual protected escrow floor based on immutable original approved liability evidence, an independently authorized exact candidate, and an explicitly pinned approved v1.1 rule. Creation gate defaults false; existing commitments are protected independently of that gate. Ledger constraint checks remaining cash under existing account locks; original expense payment only discharges an amount when the exact closed expense and matching unreversed journal are present. Recognized cost is unchanged. No existing listing rule changed, no new rule published. Marker calculation_version/parameters.policy is a proposed technical binding convention for future separately approved rule publication, not an activated business rule. No release, adjustment, post-settlement supplier adapter or overall settlement approval. Actual disposable tests pending.

## Cycle 10 correction evidence
Provisional 157 persists immutable original-source correction candidates and independently examined evidence with exact proposed overpayment/recoverable and additional-credit amounts. Source requires an original unreversed posted v1.1 settlement and exact account-level distribution/journal match. Corrected amount and supporting digest remain asserted, not trusted or financially approved; no balances aggregated, no actual receivable recognized, no wallet debit or offset, no fee assumption. 007 stays closed; positive real posted fixture remains unavailable. Tests authored for exact cents, draft denial and restricted runtime, CI pending. #133 collides with 152–156; preserve branch identities and coordinate before integration. All 19 items retained.

## Cycle 11 gated recoverable recognition
158 adds an actual operational recoverable subledger record and explicit typed independent financial approval, distinct from evidence examination. Original posted v1.1 source, exact candidate, current Treasury permission, matching clean listing/shipment-linked document digest and independent attestation are required. One immutable recognition per original version and beneficiary; no duplicate obligations or wallet debit. Gate defaults false. No general-ledger receivable accounting, discharge, offset, fee or additional-credit policy implemented. Positive posted evidence still blocked by 007, fresh CI pending; no release claims. All 19 items retained.

## Cycle 12 late recovery
159 provides exact original-weight database allocation, independently confirmed receipt source/bank claim and immutable receipt-bound candidate. No fee, manager share or offset. Original posted journal and historical contribution identity required; existing receipt adapter and 007 block positive post-settlement execution. Treasury classification attestation and general Treasury-only original source validator remain open. No financial approval or recovery posting. All 19 items retained, fresh CI pending.

## Cycle 13 integration
PR #133 merged into main, owning 152–156. The eight unmerged Batch 4 migrations are moved from provisional 152–159 to 157–164 in the same dependency order, SQL bytes unchanged. Historical evidence above retains original names; see Batch 4 register for exact blob mapping. No policy, financial gate or runtime grant changes. Combined CI and applied-history reconciliation pending; all 19 items retained.

## Cycle 14 gated late recovery financial approval and execution
165 adds immutable independent financial approval with explicit Treasury principal/profit attestation of the exact candidate and journal line digest, and an atomic late-recovery posting command for isolated already verified cash. It uses wallet destinations (restrictions remain), Treasury/Reserve, no fee, manager share or offset. Both creation/approval and execution gates false; existing internal funding gate required. Reject intervening cash movements rather than assume cumulative treatment. Actual post-settlement receipt adapter and positive posted-settlement test still blocked; no modification of 007 or live activation. Fresh CI pending. All 19 items retained.

## Cycle 15 dedicated late recovery receipt
166 adds a separately gated first post-settlement receipt for an approved original shortfall, independent Treasury confirmation, exact incoming journal and global bank reference claim; original invoice collection records are not rewritten. Existing clean scoped evidence required; post-settlement upload and cumulative receipt treatment remain unresolved. Candidate identity registry retains referential integrity for both source types, 164/165 consume the verified source. 007 unchanged, all new gates false, no positive posted fixture or live money movement. Fresh CI pending. All 19 items retained.

## Cycle 16 typed general settlement financial decision
167 stores immutable typed approve/return decisions for exact latest source-bound v1.1 candidates, requiring independent source and calculation review and Treasury authority. Ordinary fully collected, fully paid, non-shareholder source only; exact positive destination plan and zero no-journal plan. Separate disabled approval gate; no settlement status or journal mutation, no writer freeze. Historical rules and specialized cases fail closed. Operator adapter rechecks source, fresh CI pending; all 19 items preserved.

## Cycle 17 prerequisite correction
167 positive independent financial approval regression failed identically on PG17/18 (272/273) due to PL/pgSQL record/SQL alias collision, SQLSTATE 42703. Rename local source-validator record and balance variables to distinct names, preserving exact source predicates and typed approval checks. No new gate or 007 change. Atomic posting remains pending verified approval prerequisite; all 19 items retained.

## Cycle-to-task traceability (2026-12-14)
See [Backend cycle-to-task matrix](../BACKEND-BATCH4-CYCLE-TASK-MATRIX.md) for all 19 confirmed policy items, their delivery and acceptance cycles, all 25 residuals and explicit unresolved policies. No new policy, activation or acceptance; all existing requirements preserved.

## Cycle 17 — approval regression fixture isolation (2026-12-14)
Mapped BE-21-R1 prerequisite for BE-22-R1, supporting BE-30-R1. Exact HEAD 0c9a3fc77f7110486788a953530e992b6b9d4df5: PG17 49168133310/job 151252353162 and PG18 49168133092/job 151252352421 both 272/273, zero skipped; sole failure SQLSTATE 42P01 at test line 87, historical fixture relation ci_sale_race_fixture missing. Both runs reached that line after successful ordinary independent approval, same-actor denial, hash denial, replay/conflict, persisted immutable decision and zero-journal-plan assertions. Entire regression not green. DB 49168133094 16/16, API 49168133002 and six other engineering workflows passed; native gate 151252577361 deliberately deferred; Investor validation running at inspection. Correct test dependency by creating its own independently funded, fully collected historical-rule listing using existing fixture template under a separate table name and exact same collection workflow; assert distinct listing, actual original historical rule and equal distribution arithmetic before existing historical rejection/return assertions. Clean both fixture tables; no production SQL, gate, role, migration or existing assertion weakened. Fresh exact-HEAD CI required before implementing 168 atomic posting. All 25 residuals and 19 policy items open/tracked; no live activation, merge, deployment, manual rerun or bypass.
