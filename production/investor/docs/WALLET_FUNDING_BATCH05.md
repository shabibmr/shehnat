# Investor Batch 05 — wallet funding and payment integration (Issue #93)

Baseline main `7fef865d08f60ff7fd244d9ac3b8d2e34c18ddde`, merged PR #109. Existing top-up history, payment verifier/lookup port, diagnostic ingestion and internal lifecycle reconciliation are retained. Retained top-up, BE-09, BE-25 and BE-30 heads are ancestors of main (zero ahead), not merged wholesale. No approved real provider or new financial policy inferred.

| Task | Status | Evidence / remaining dependency |
|---|---|---|
| B05-01 | Blocked | POL-04 provider/bank operating model. |
| B05-02 | Partial existing | Provider-independent verify and lookup ports; approved provider adapter absent. |
| B05-03 | Blocked | Approved intent and idempotent creation; no POST route. |
| B05-04 | Blocked | Approved checkout or bank instructions. |
| B05-05 | Candidate partial | Existing owned history plus explicit recorded status guidance, session/access fencing and manual refresh; live provider pending status absent. |
| B05-06 | Blocked | Provider-bound authenticated webhook transport. |
| B05-07 | Partial existing | Raw-byte verification boundary and diagnostic conflict/replay tests, real signature attestation absent. |
| B05-08 | Partial existing | Bounded provider lookup port; actual authenticated provider absent. |
| B05-09 | Blocked | Approved bank evidence and verification workflow. |
| B05-10 | Blocked | Independent verified payment confirmation. |
| B05-11 | Blocked | Approved atomic credit command and journal reconciliation; existing ledger preserved. |
| B05-12 | Partial existing | Diagnostic identity/replay protections; approved execution-level references and idempotency pending. |
| B05-13 | Partial existing | Diagnostic mismatch/replay/outcome classification; real event ordering and finality pending. |
| B05-14 | Candidate partial | Recorded failure/expiry explanations; no cancellation or external recovery transitions inferred. |
| B05-15 | Blocked | POL-05 partial/excess/mismatch rules. |
| B05-16 | Blocked | POL-05 refund/chargeback policy. |
| B05-17 | Partial existing | Operator-only internal reconciliation diagnostics; approved provider/journal reconciliation report pending. |
| B05-18 | Candidate partial | Existing keyset history; refresh independently reloads instantiated authoritative wallet reads, return refreshes wallet. No synthetic receipt or payment-to-journal linkage inferred. |
| B05-19 | Partial existing | Bounded lookup timeout and unknown outcomes; approved initiation recovery absent. |
| B05-20 | Partial existing | Disabled initiation and no payment posting route; actual provider release controls pending. |

Tests authored for pagination and status transitions, wallet refresh, unexpected enabled flag remaining non-executing, pending deep link denial and status parsing. Exact-head CI pending. No new migration, API contract, provider, webhook route, posting capability, payment gate, financial activation or live operation. Preserve POL-01–06 and all unresolved policies, 134 audit findings, 25 backend residuals, original branches, mandatory consolidated browser acceptance and staging UAT. Audit GAP-040–048 and DEP-09 remain retained. No claim of payment finality from request status, expiry, or reported credit.


Merged PR #110 at `4f00eea5f43c0df02da52133934a47e3d6ebdd0c`; exact head `e07f567c10c1be6e0d83647436beb2987d038dea` passed Investor 49022306465 and native 49022306466. This accepts the scoped read-only changes, not full B05-05/14/18 or any provider or financial execution. Staging UAT remains pending.

## A02 integrated B05 reconciliation — 14 December 2026

Current overlay supersedes the historical table only for manual engineering scope. All 20 IDs remain; no full parent checkbox or release gate closed. ADR 0025, merged #133/#137 and draft [#138](https://github.com/shabibmr/shehnat/pull/138) supply evidence. #135 funding notice selectively reconciled, not merged wholesale.

| Task | Disposition | Evidence / outstanding requirement |
|---|---|---|
| B05-01 | Manual model decided | ADR 0025 interim manual USD route; gateway selection remains POL-04/BE-25-R1. |
| B05-02 | Partial | Existing verify/lookup ports and evidence snapshot; approved adapter absent. |
| B05-03 | Partial | Exact-cent staff manual record and idempotency; customer intent/gateway initiation absent. |
| B05-04 | Partial | Manual-bank context and bank navigation; MB-03 instructions and checkout blocked. |
| B05-05 | Partial | Owned history, status, refresh and no-resend guidance; pending/rejected staff projection unapproved. |
| B05-06 | Blocked | Provider-bound signed webhook transport and attestation require gateway. |
| B05-07 | Partial | Raw-byte verification/replay diagnostics and original evidence snapshot verified; real signature acceptance absent. |
| B05-08 | Partial | Bounded lookup and identity/amount/fee comparison; authoritative gateway absent. |
| B05-09 | Manual scope implemented | Staff scanned proof merged; investor upload only if approved. |
| B05-10 | Manual scope implemented | Independent approval, payer confirmation and exact owner threshold verified PG17/18. |
| B05-11 | Manual scope implemented | Atomic ledger credit/payment/audit/outbox merged; gateway posting not approved. |
| B05-12 | Manual scope implemented | Shared claim/recredit registry and idempotency verified; gateway identity pending. |
| B05-13 | Partial | Manual concurrent replay and diagnostic conflicts verified; real event ordering pending. |
| B05-14 | Partial | Failure/expiry/reversal guidance; customer pending/rejected projection and gateway cancellation blocked. |
| B05-15 | Partial | Actual USD received, own-name rule and charges approved; gateway mismatch rules unresolved. |
| B05-16 | Partial | Independent manual reversals and exact threshold; gateway refund/chargeback policies unresolved. |
| B05-17 | Candidate partial | Daily runbook and negative PostgreSQL fixtures verified; operator report command candidate; bank statement and staging pending. |
| B05-18 | Candidate partial | Owned credit/reversal links, duplicate rejection, refresh, receipt UI; fresh CI, external receipt policy/UAT pending. |
| B05-19 | Partial | Manual committed readback verified; bounded provider lookup; real initiation recovery blocked. |
| B05-20 | Manual scope implemented | Default-off manual gate and disabled customer initiation; operational/legal/UAT retained. |

Prior exact HEAD `9bd2d4e8b4ea922efd09782e626b4d1e24524608`: PG17 151337008392 and PG18 151337009100 each 249/249, including independent approval threshold/audit, receipt/recredit and negative reconciliation. New operator command and receipt screen tests await CI. MB-02/03/46, BE-25-R1, POL-04/05, remaining policies, browser acceptance and staging UAT retained.


## Latest merged manual-bank overlay — 14 December 2026

ADR 0025 approves the interim manual USD bank model; PR #133 implements bank proof, staff-recorded top-ups, independent approval, atomic wallet credit, bank reference uniqueness, reversal, audit and history. B05-01 manual model decided, external provider selection remains open. B05-03/04 staff initiation exists, customer instructions/checkout remain incomplete. B05-09/10/11/12 have merged manual foundation; B05-14/16 reversal and status partial, external chargebacks not implemented. B05-17 daily procedure documented, operator tooling and reconciliation acceptance open. B05-18 history/refresh merged; authoritative receipts remain separate. B05-20 manual money switches disabled. B05-02/06/07/08/13/15/19 external provider/recovery and applicable policy requirements remain. All 20 IDs retained; this overlay supersedes stale blocked descriptions only for the specific manual scope. MB-02/03/46 remain open; #134 Admin claim fix merged. No financial activation or staging acceptance.

### Cycle 2 candidate

B05-04/09/18 funding screen explicitly distinguishes authorized staff-recorded and independently verified manual bank top-ups from unavailable payment initiation. No bank coordinates or unsupported instructions, no gate change. Existing recorded status and ledger distinction preserved. Widget assertions added; CI pending. MB-02/03/46 and provider dependencies remain.
## Customer transfer request — 16 December 2026

An investor can ask for an exact-cent USD transfer reference and upload one proof when `finance.manual_bank_enabled` is on and an owner has published exactly one active company receiving account. The screen shows the published beneficiary, bank, account number, and SWIFT. It does not show the internal account label, and no account is seeded.

The wallet does not move when the reference is created or when the proof is uploaded. Staff record that proof, and a different person approves. Approval posts a bank receipt and then a wallet top-up in the same transaction. The company bank ledger balance is zero afterwards. A reversal posts the two opposite journals. Older approved rows stay on the single external-to-wallet journal.

The switch remains off by default. No card gateway, webhook, fee, refund, or chargeback was added. Parent B05 checkboxes, POL-04, POL-05, MB-02, MB-03, MB-46, and DEP-09 stay open.

Checked on a disposable PostgreSQL 18: smokes 153, 155, 158, and 220; both manual-topup HTTP scenarios; the payment reconciliation contract, including the negative fixture. Investor tests passed: Add funds, the transfer cubit, and the router (18). Admin typecheck passed. The admin queue and the investor screen were not clicked in a browser. Nothing was committed or pushed.
