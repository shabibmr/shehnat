# Investor Batch 04 — Bank accounts (Issue #93)

Candidate baseline: `e3997b74bbb9464411ece968c0472f677f21222c` (merged PR #104). The table in this section is that earlier read-only candidate. Current evidence is under [Current engineering evidence](#current-engineering-evidence).

## Reconciliation

Migration 070 and `wallet.ts` expose owned, active, verified, country-eligible bank options with masked suffix, version and default flag; the reviewed request rechecks bank ownership, version and eligibility, and preserves the independent withdrawal gate and replay contract. The legacy options endpoint remains capped at 100; additive migration 148 and GET /api/v1/me/withdrawals/options/page provide stable UUID-keyset pages of up to 100 eligible accounts. No cross-page snapshot is promised; refresh to see changed eligibility. Both bank discovery and withdrawal selection use this contract. No bank write or complete register contract is provided by this endpoint. Retained `codex/inv-13-withdrawal-requests`, `codex/investor-registration`, `integration/investor-reconciliation` and `codex/be-14-withdrawal-management` are ancestors of the baseline; no wholesale branch merge. Admin #100 remains separate.

| Task | Candidate status | Evidence / remaining requirement |
|---|---|---|
| B04-01 | Candidate partial | Profile navigation and read-only eligible bank screen, approved investor access only. Full register still needed. |
| B04-02 | Blocked | Authorized creation contract, sensitive data policy and POL-06. |
| B04-03 | Blocked | Approved capture fields and storage contract. |
| B04-04 | Blocked | Approved account/IBAN/SWIFT fields and protection. |
| B04-05 | Blocked | Country-specific rules under POL-06; existing withdrawal country restrictions retained. |
| B04-06 | Blocked | Approved ownership verification method and evidence. |
| B04-07 | Blocked | Bank-specific authorized upload, scanning, retention and evidence policy. |
| B04-08 | Partial | Existing default flag displayed, no default mutation or policy inferred. |
| B04-09 | Blocked | Versioned controlled replacement/deactivation and invalidation policy. |
| B04-10 | Blocked | Approved independent bank review and actor authorization. |
| B04-11 | Partial | Eligible verified read only; full status and review history absent. |
| B04-12 | Blocked | Approved rejection, return and correction transitions. |
| B04-13 | Candidate | Restricted read-only keyset pages in both UI paths; >100-record HTTP regression and later-bank reviewed submission regression. Exact-head CI pending. |
| B04-14 | Partial | Existing version-pinned withdrawal selection preserved; registration and funding dependencies remain. |

Audit IDs DEF-11, GAP-015 and GAP-052–056 are retained; B03-13 remains blocked. No new financial commands, raw beneficiary fields, policy or legacy migration changes. Additive migration 148 reserved after scanning 132 retained heads (two contain no migrations); 146/147 preserved. API declarations require exact generator/drift verification. POL-01–03, POL-06 and all unresolved policies retained, as are 134 findings and 25 backend residuals. Candidate tests cover masked/default presentation with disabled withdrawal gate, failure clearing, pending-access denial and navigation. Exact-head CI, mandatory consolidated browser acceptance and staging UAT remain required.


Merged PR #109 at `7fef865d08f60ff7fd244d9ac3b8d2e34c18ddde`; exact head `3235193fefc1d04d6ceff13dcaf609c6fb1fe61b` passed all 11 workflows, including Investor 49020743511, native 49020743517, restricted backend 49020743526, database 49020743498, API drift 49020743558 and PG18 49020743509. B04-13 is engineering verified; all blocked or partial lifecycle items and staging UAT remain.

## Latest merged manual-bank overlay — 14 December 2026

PR #133 supersedes the read-only baseline for B04-01/02/03/04/06/07/09/10/11/12: Investor add/view, country, bank/holder, IBAN or account number, SWIFT, bank proof, remove and status/rejection reason are present; staff verifies/rejects. Retain historical #109 pagination acceptance B04-13. B04-05 country-specific validation remains partial (country eligibility exists; full format policy to reconcile). B04-08 default mutation, B04-09 controlled edit/replacement, B04-11 complete review history, B04-12 return/correction and B04-14 registration integration require further verification. All 14 IDs remain; no complete lifecycle or staging acceptance asserted. See [ADR 0025](../../../docs/adr/0025-manual-bank-money-movement.md), [manual bank tasks](../../../docs/production/financial-engine/MANUAL_BANK_TASKS.md) and [PR #133](https://github.com/shabibmr/shehnat/pull/133). MB-02/03/46 open. POL-06 remaining decisions retained.

### Cycle 2 candidate

Verified migration 152 pending/rejected/verified states, same fingerprint rejected/removed resubmission and versioned remove. Add form captures immutable input before proof read and validates bounded proof; serializes async preparation. Cubit serializes commands and refresh, validates projection/continuation and mutation receipts, fences access and stale removals. Five new tests authored; exact-head CI pending. B04-02/07/09/11/13 partial; no new endpoint or country rule. No UAT closure.

### Cycle 3 candidate

B04-04/05/07/12: client mirrors existing server IBAN checksum, account-number and SWIFT format checks before uploading proof; no country rules invented. Rejection guidance points to existing rejected/removed resubmission semantics in 152. Full verification history, default mutation, edit policy and staged acceptance remain open. Regression authored; CI pending.

### Cycle 10 candidate — ambiguous bank submission

B04-02/03/07/11/12 and WAL-11: reject empty or oversized bank/holder names before proof upload using the merged HTTP limits. If the dispatched add request has an uncertain outcome (including a contradictory receipt), prohibit a second proof upload/submission in the current Cubit until a successful owned-list refresh; a failed refresh retains the fence. Known explicit validation/duplicate refusals remain retryable. This is in-memory protection and does not prove the previous command outcome or guarantee full-list reconciliation; no persistence of identifiers or evidence, automatic replay, or new API. Durable cross-session recovery remains dependent on an approved actor-bound outcome contract. One new regression plus expanded receipt regression authored, fresh CI required.
Merged PR #109 at `7fef865d08f60ff7fd244d9ac3b8d2e34c18ddde`; exact head `3235193fefc1d04d6ceff13dcaf609c6fb1fe61b` passed all 11 workflows, including Investor 49020743511, native 49020743517, restricted backend 49020743526, database 49020743498, API drift 49020743558 and PG18 49020743509. B04-13 is engineering verified; staging UAT remains.

## Current engineering evidence

Reviewed against main `bea207d6f8e057f06605b162dadb7805115da8eb`. The owned add, branch, masked last-four, default preference, staff decision, return, and history commands were already on that main. This pull request makes the Investor client reject the same maintained national IBAN formats as `validIban` before it uploads proof. Exact-head CI is pending. No deployment, no new migration, and no financial gate change.

| Task | Status | Evidence / remaining requirement |
|---|---|---|
| B04-01 | Engineering, UAT open | Profile, KYC status, and the wallet-command guard. Browser UAT pending. |
| B04-02 | Engineering, UAT open | Proof upload then owned submission. Browser UAT pending. |
| B04-03 | Engineering, UAT open | Country, bank, holder, and optional branch. Browser UAT pending. |
| B04-04 | Engineering, UAT open | IBAN, account number, and SWIFT/BIC. Customer list exposes the last four. Browser UAT pending. |
| B04-05 | Engineering, UAT open | AE, GB, DE, SA, BH, QA, KW, and OM formats match the server. Unlisted countries stay generic. No new eligibility policy. |
| B04-06 | Blocked | POL-06 ownership method. Staff proof review is not that method. |
| B04-07 | Engineering, acceptance open | Owned clean `bank_proof` is required. Configured scanner, encryption, and storage acceptance remain open. |
| B04-08 | Engineering, UAT open | Default preference only, for a verified account that is not already preferred. No withdrawal is submitted. |
| B04-09 | Engineering, UAT open | Versioned removal. Resubmission clears verification. A verified active account cannot be edited in place. |
| B04-10 | Engineering, UAT open | Staff with `bank.verify` decide. The customer cannot. No second-person rule is added. |
| B04-11 | Engineering, UAT open | Latest account events and the inactive-account archive. Browser UAT pending. |
| B04-12 | Engineering, UAT open | Return and rejection stay distinct. A rejected account asks for a new submission. |
| B04-13 | Engineering verified | PR #109. Staging UAT pending. |
| B04-14 | Engineering, UAT open | Links from KYC status, wallet funding, and withdrawals. Bank capture before identity approval remains GAP-015. |

A changed beneficiary does not keep a previous verification: an active verified account cannot be rewritten, and a returned, rejected, or removed identity comes back as pending with verification cleared. POL-06, GAP-015, browser UAT, and staging UAT remain open.
