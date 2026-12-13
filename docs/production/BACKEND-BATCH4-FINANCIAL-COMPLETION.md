# Backend Batch 4 — financial completion, cycle 1 (2026-12-14)
Baseline: `174b49daf43d644f2f591adf1506d5f930677170`. Branch: `feat/backend-batch4-financial-completion`. Draft development only; no acceptance or closure inferred.

## Evidence and scope
Read AGENTS.md, CI_POLICY_V2.md, root TASKS.md, Batch 1/2/3 PR metadata (#86/#88/#90), financial rules candidate, ADR 0023, settlement posting and preparation contracts, current settlement and source reconciliation implementation, Admin #122 description/comments and scoped Treasury tracker. Main includes #129. Open #118/#121/#122/#124/#126/#130. Relevant retained branches feat/be-21-settlement-engine, feat/be-22-settlement-distribution and feat/be-30-financial-reconciliation each have zero commits ahead of baseline. Full retained-branch and application contract audit is not complete.

## Residual register — all 25 remain open
| ID | Initial classification and next step |
|---|---|
| BE-20-R1 | Policy + engineering: replacement buyer, prior invoice/receipt/refund/market-price evidence; gated resale execution. |
| BE-20-R2 | Policy + engineering: prospective/retrospective shareholder reclassification and consent. |
| BE-20-R3 | Policy + engineering: verified insurance recovery and partial/excess/combined allocation. |
| BE-20-R4 | Policy + engineering: verified salvage recovery and combined allocation. |
| BE-20-R5 | Policy + engineering: pre/post-settlement late recovery and correction. |
| BE-21-R1 | Partial: preparation and operator diagnostic reviews exist; trusted immutable proposal/typed review missing. 007 guard retained. |
| BE-21-R2 | Partial: aggregate diagnostics exist; amendment-aware source closure and anonymized participant breakdown missing. Cycle 1 checks draft allocation coverage, not authoritative preparation. |
| BE-22-R1 | Partial: exact-cent structural preview exists; approved atomic posting, completion/stage 6, execution receipt, audit/outbox missing. |
| BE-22-R2 | Policy + engineering: zero escrow, compliance-hold adapter and post-settlement corrections explicitly deferred in POSTING_APPROVAL.md. |
| BE-23-R1 | Partial per Batch 3 tracker; audit event producer coverage, rollback and concurrency. |
| BE-23-R2 | Partial/external/operator: consent, provider selection, restricted worker supervision and lifecycle. |
| BE-24-R1 | Partial: reporting and restricted export processor foundation; full amendment-aware coverage and acceptance to reconcile. |
| BE-24-R2 | Partial/operator: scheduling, retention, performance, operational acceptance. |
| BE-30-R1 | Partial: unified diagnostics, immutable report history. Cycle 1 adds draft source coverage and structural posted journal comparison. No certification. |
| BE-30-R2 | Partial/external/operator: provider finality, external reconciliation and release validation. |
| BE-25-R1 | Partial/external: provider selection, configuration and signed event acceptance. |
| BE-25-R2 | Policy + engineering: wallet credit, payout, fees, chargeback/reversal and exact reconciliation. |
| BE-26-R1 | Partial/operator: cross-cluster restore, role recovery and domain/security acceptance. |
| BE-26-R2 | Operator: verified deployed migration inventory; no live migration. |
| BE-27-R1 | Partial/operator: installed artifact/OS evidence, reproducibility and provenance; Batch 3 foundations retained. |
| BE-28-R1 | Partial: queue backlog/age/dead-letter metrics; full acceptance to reconcile. |
| BE-28-R2 | Partial/operator: exporter, alert delivery, worker supervision. |
| BE-CS-R1 | Policy + engineering: legal administration HTTP lifecycle and approved publication authority/content. |
| BE-CS-R2 | Partial: staff comments/audit/notice integration, remaining scope and concurrency acceptance. |
| BE-CS-R3 | Policy + engineering: approved mandatory consent, revocation and financial consent. |

Classifications are provisional except verified source boundaries; do not interpret a tracker entry as proof that all subsequent work is absent.

## Cycle 1 implementation and acceptance
Extend existing operator-only settlement diagnostic query (BE-21-R2/BE-30-R1): current draft missing unrefunded contribution, contradictory/refunded allocation source, posted allocation/category totals, escrow identity, journal state/reversal and exact signed account-level distribution comparison using numeric arithmetic. Retain unconditional posting_requires_separate_acceptance and existing partial coverage marker. No API, migration, role, financial gate or posting command changes. Synthetic PostgreSQL temporary-relation regression exercises same query and high precision wrong-destination case; no guard bypass and no actual posted settlement fixture. Unit cursor/bound tests authored. Exact-head CI pending. No application dependency fully resolved.

## Application dependency matrix (initial)
| Application | Requirements | Backend dependency / boundary |
|---|---|---|
| Admin Group 07 | TRS-01/02, ADM-076/077 | Existing overdue/treasury commands; durable actor-bound outcome lookup and acceptance remain. |
| Admin Group 07 | TRS-03/04/05, ADM-079 | Operator diagnostics and certified balance, reserve and posted allocation evidence; cycle 1 internal structural checks only. |
| Admin Group 07 | TRS-06/07, ADM-080 | Existing withdrawals/refunds and threshold controls; recovery, external payout and end-to-end evidence remain. |
| Admin Group 07 | TRS-08/09, ADM-081 | Typed version-bound settlement proposal/review, authorized read contracts, financial policy and atomic posting. |
| Admin Group 07 | TRS-10 | Durable command identity/receipt, actor/request/version binding, concurrent and ambiguous commit recovery. |
| Admin Groups 06/08 | configuration and shipment operations | Pinned approved rule/term/amendment and cost/receipt/evidence dependencies; coordinate active PR #121/#124. |
| Investor | portfolio, returns, wallet, equity, notifications/statements | Posted allocation, authorized own-participant reads, exact ledger, approved deposit/payout and distribution, outbox. Preserve 134 findings and 18 parent IDs. |
| Deal Broker | expenses, sales, receipts, settlement | Authoritative verified source closure, amendment-aware preparation and scoped settlement status; coordinate #118. |
Existing endpoints must be enumerated and generated schemas reviewed before adding or changing routes; no schema fabricated here.

## Specific unresolved decisions and independent work
Financial rules candidate and ADR 0023 are not release approval. Fee rounding (floor proposal), exceptional loss beyond capital, shareholder split/odd-cent allocation, Reserve Fund, compliance hold, zero escrow and post-settlement correction require approved versioned policy. Alternatives include explicitly approved deterministic rounding versus alternate allocation, separately approved nonposting zero-escrow completion versus no completion, and a reviewed direct escrow-to-hold adapter versus a validated multi-step transfer. Keep execution disabled until approved; no recommended commercial rule asserted without source authority. Independent source validation, durable versioned evidence, diagnostics, constrained discovery and test fixtures can proceed.
Next: trusted proposal design with deterministic writer locking, immutable source identities and amendment overlays; independent review lifecycle and restricted read contracts; posted allocation and journal diagnostics with actual disposable schema coverage; durable command receipt coverage inventory; full residual and branch audit. Reserve migrations only after active/retained branches and applied history are reconciled. Preserve 25 residuals, original branches/migrations, restricted runtime, consolidated browser acceptance and staging UAT. No merge, deployment, live migration or financial activation.

## Cycle 2 — 2026-12-14
Cycle 1 exact HEAD f0ca5ebb7388eab6404f14cfe209f4f671dfdeb4: nine workflows successful; both Investor final gates explicitly DEFERRED (151211961675/151212913997). All 16 database jobs passed (49155477939); backend 49155477959/151211891239 and PG18 49155477976/151211891693 both executed both new diagnostics regressions successfully. API 49155477928 passed. Browser jobs skipped, not acceptance. Main unchanged. Enumerated 154 branch names; compared 12 more priority backend retained branches against main (BE-15–20, common services, five Batch 3 feature branches); zero commits ahead for each. Full retained-tree and application contract audit still open. Admin #122 now 7bfaa2acdf5e2bc748048d644a28d1c0b4575cf6, draft; continued refund recovery; no changes to it. Migration 137 provides actor/operation/key/payload-bound legal/comment receipt infrastructure, not a general financial outcome read API. Retain financial command recovery work.
BE-21-R1/R2: extend existing operator read-only settlement snapshot to bind current approved term/rule hashes, contribution identities, receipt/payment source identities, shipment plan/execution revisions, bounded amendment before/after hashes, evidence identities and latest decision, actual effective step view. Detect pending amendments/incidents/incoming proceeds, revision gaps, contradictory reviewer/finance/evidence, duplicate or missing effective step identity. Fresh digest comparison rejects changed evidence even at unchanged cash. No actual proposal persistence, durable freeze, writer lock protocol or approval; migration 007 and collection guard unchanged. Added mock tests and a real-schema regression using the existing disposable amendment race fixture; acceptance pending. No API/migration/grant/gate change. Next reconcile writer lock ordering and typed immutable proposal/review design; complete full amendment overlay validation and command recovery. All 25 residuals retained; no completion claims.

## Cycle 3 — 2026-12-14
Cycle 2 HEAD 30afa1dd205235c6db6eeb1d82a51444dd2bbbb5: 9/11 workflows success; all 16 database jobs passed; PG17 151215546821 and PG18 151215546839 each 248/248 tests, zero skips, actual amendment race snapshot passed. Web final gate 151216287292 DEFERRED; Android 151215597939 Maven HTTP 429 Kotlin BOM, iOS skipped, native gate failed. No dependency change or rerun. Main unchanged; #122 read-only inspected at 7bfaa2ac.
Writer-lock inventory: 014/066 investor funding locks party/user then listing then actor/key advisory lock then ledger accounts; 052 Treasury execution locks funding request then 015 validates/locks listing; 026/052/063 approval paths lock approval/request before listing in some paths; 054 cancellation locks listing then cancellation row then refund journals; 057/060/064/065 shipment expenses/sales/overrun/amendment context locks listing then domain rows, while 061 proceeds context also locks receipt; 067/068 command execution locks durable intent before underlying domain locks; 055/070 withdrawal locks party/bank or withdrawal/hold then ledger; 004 ledger_post takes key advisory then ordered account locks. 125 preparation uses listing SHARE; 007 guard unchanged. Do not add listing-first lock of all child rows until reverse orders and triggers are reconciled. Candidate design: separate immutable preparation evidence from settlement row until collection closure is approved; lock relevant writers consistently, re-read source/effective revisions under lock, persist versioned input and approval subject, then revalidate in posting transaction. No full writer-lock implementation claimed.
Command recovery: existing 067/068 durable journals have actor/key/kind/target/payload and immutable terminal outcome. Add internal operator exact lookup with current sales access or overrun role/independent target checks, SQL canonical payload comparison, explicit unresolved/prepared/recorded/abandoned outcomes, no replay or write. Treasury overdue execution recovery binds original executor, pinned listing/version/amount, contribution, ledger identity/lines and audit action. Historical approval version not captured by 052 execution; no approval version proof, no current exposure certification. No endpoint, raw runtime grant, migration or policy change. Unit cases and real disposable sales receipt race recovery/denial authored, fresh acceptance pending. Existing Admin #122 cannot consume operator functions directly; restricted application contract and comprehensive mutation receipt coverage remain. All 25 residuals retained; no requirement closed.
