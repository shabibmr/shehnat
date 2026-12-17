# A-05 owner decision requests

Drafted 15 December 2026 for Step 0 of `A05-COMPLETION-PLAN.md`. Decisions D1 to D20 are recorded below with who decided and when. The 2026-12-16 owner questionnaire (PR #168, `docs/production/OWNER_DECISIONS_20261216.md`) updated D6 and superseded D11, D12 and D15; where this log and that register differ, the register is newer. D11 and D13 were then recorded as handled outside the software system (this log, 2026-12-16); the D13 decision relaxes #168 `#15`. On 2026-12-16 the owner also confirmed D15's scope as migration 054's (before any shipment work starts), D13 as handled outside the system, and added D19 (#168 `#17`) and D20 (#168 `#23`). Until a row is decided the code keeps the behavior in **Current default**, and no rule is inferred.

Sources: `docs/production/financial-rules/SHEHNAT-FBR-001-v1.1-IMPLEMENTATION.md` (19 confirmed items, explicit unresolved list) and `production/backend/workstreams/A05.md`. The recommendations are mine, chosen to match decisions already recorded there. They are not policy.

## What is already decided (no action)
Items 1, 2, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 17, 18 and 19 of the v1.1 register have an owner-confirmed rule. Items 18 and 19 still need documentary evidence, covered in section C.

## A. Policy decisions that block code

| # | Decision needed | Blocks | Current default | Options | Recommendation |
|---|---|---|---|---|---|
| D1 | **Fee treatment on expense adjustments and unused-retention release** (register: "expense-adjustment fee treatment") | Group 05 | No fee inferred; adjustment posting not built | (a) no fee on adjustments; (b) re-run the profit fee on the adjusted profit; (c) fee only on a release that raises profit | (a), because late recovery already carries no new fee or manager share (item 9) |
| D2 | **Destination of unused retention** (item 15: "allocation policy unresolved") | Group 05, SHS | Independent review limits the release; nothing is allocated | (a) pro-rata to original contributors by original weights; (b) same split as the settlement it adjusts (investors, manager, Reserve); (c) Treasury | (a), consistent with the late-recovery rule that returns go to original contributors by original weights |
| D3 | **Excess retained expense** (item 16: "case-specific review") | Group 05 | Review required; no funding treatment | (a) a per-case approval names the funding source; (b) charge to manager; (c) charge to Reserve | (a), since the register already says case-specific |
| D4 | **Recovery offsets** (register: unresolved) | Group 03, 04 | No automatic debit, offset or negative wallet (item 12) | (a) keep offsets prohibited; recover only through an approved workflow; (b) allow offset against future credits with approval | (a), the existing rule extended to cover all cases |
| D5 | **Active-listing transition** | Group 05, release | Not inferred | (a) v1.1 applies only to listings created after activation; existing listings keep their pinned rule; (b) migrate live listings with owner approval each | (a), consistent with "preserve v1.0 pinned terms and rules" |
| D6 | **Loss beyond capital** (item 3) | Group 05 | Exceptional review required; no distribution | Who approves, whether Reserve or Treasury can absorb it, and the reporting treatment | Owner must define. I have no basis for a recommendation. |
| D7 | **Shareholder and Reserve remainder confirmation** (completion guide: "confirm before finishing #147") | SHS-05 to 08, RDC-07 | Item 6 confirmed: aggregate floor, remainder to Reserve | Confirm the floor basis (pinned share bps), that Reserve income counts only from genuine qualifying Treasury profit, and that the opening balance never counts | Confirm as written. These match items 6 and 8. |
| D8 | **Late-recovery cases** beyond first recovery: pre-settlement, cumulative, partial, excess, post-settlement | Group 04 | Only first nonshareholder post-settlement recovery | Define each case's destination and what happens to an excess | Owner must define. Items 9 and 10 cover only principal and profit identification. |
| D9 | **Refund-specific policy** (original-source refunds in Group 06) | Group 06 | No unsupported allocation or refund policy | Define when a refund returns to the original source and who approves it | Owner must define. |
| D10 | **Provider-specific policies** (register: unresolved) | Not A-05 code; needed before money moves | Manual bank is the only route | Not required for A-05 if launch stays on manual bank | Record "out of A-05, launch on manual bank" |

## B. Missing from the signed specification
The register says the full signed 22-decision specification was not retrieved, only 19 consolidated items, and "other three not inferred".

| # | Needed | Who |
|---|---|---|
| D11 | Supply the signed 22-decision specification, or name the three missing decisions | Owner |

Answered 2026-12-16: the signed specification is handled outside the system (see D11 below), so this no longer blocks closing the register (SHS-10 and RDC-08).

## C. Documentary evidence (external, long lead time)

Both items below are now handled by the owner outside the software system (D12 and D13 in the recorded decisions) and block no code.

| # | Needed | Blocks | Who |
|---|---|---|---|
| D12 | Sharia documentary verification (item 19: owner confirmation recorded, documents pending) | Release; migration 201 blocker | Owner, with the Sharia reviewer |
| D13 | Related-party market-comparison documents and an independent reviewer (item 18) | Group 05; migration 201 blocker | Owner, with an independent reviewer |

## D. Engineering coordination (not owner decisions)
These are for B01 and the other workstream owners, listed here so Step 0 has one place to track them.

| # | Item | Owner |
|---|---|---|
| E1 | Answer B01 requests 7715891014, 7715777073, 7716405997, 7716448753 | B01 |
| E2 | Shared review for migration 218: 7718390913 and 7718391745 | B01, A01 |
| E3 | Confirm the applied-migration inventory before any ID allocation | B01 |
| E4 | Lease or rebase decisions for the shared files held by #121 and #124 | B01 |

## How to record a decision
Fill the table row, then add a line to `A05.md` under the execution ledger pointing at this file with the decision ID and date. Do not edit migrations 198–210 or change any gate because of a decision. Code changes follow only after a decision is recorded.

## Decision log
Recorded 15 December 2026 from the owner's answers in the Claude Code session. "Owner (session)" means the person running the session answered; a signed note is still needed if the register requires one.

| # | Decision | Decided by | Date |
|---|---|---|---|
| D1 | No fee on expense adjustments or unused-retention release | Owner (session) | 2026-12-15 |
| D2 | Unused retention goes pro-rata to original contributors by original weights | Owner (session) | 2026-12-15 |
| D3 | Excess retained expense: per-case approval that names the funding source | Owner (session) | 2026-12-15 |
| D4 | Recovery offsets stay prohibited; recover only through an approved workflow | Owner (session) | 2026-12-15 |
| D5 | v1.1 applies to listings created after activation only; existing listings keep their pinned rule | Owner (session) | 2026-12-15 |
| D6 | Loss beyond capital is absorbed by Treasury. The typed individual approval in item 3 still applies. **Updated 2026-12-16 (#168 `A05-D6-CAP`):** no automatic cap; every case needs explicit Owner and Finance approval; the Reserve Fund stays untouched | Owner (session) | 2026-12-15, updated 2026-12-16 |
| D7 | Shareholder floor and Reserve income rules confirmed as written (items 6 and 8) | Owner (session) | 2026-12-15 |
| D8 | Late-recovery cases beyond the first recovery need a per-case approval that states the destination | Owner (session) | 2026-12-15 |
| D9 | Original-source refunds need a per-case approval that states amount and destination | Owner (session) | 2026-12-15 |
| D10 | Provider-specific policies are out of A-05; launch on manual bank | Owner (session) | 2026-12-15 |
| D11 | **Superseded 2026-12-16 (#168 `A05-D11`), then 2026-12-16 (session):** the 19 rules plus D1 to D18 are complete for the v1.1 build. The formal signed 22-decision specification is handled outside the software system by the owner; it is not a build, staging or release blocker for the code and nothing is tracked here for it | Owner (session) | 2026-12-15, superseded 2026-12-16 |
| D12 | Sharia documentary verification: not started. **Superseded 2026-12-16 (#168 `A05-D12`):** the Sharia mandate is handled outside the software system and no in-system Sharia gate blocks engineering, staging or PR #147 | Owner (session) | 2026-12-15, superseded 2026-12-16 |
| D13 | Related-party market-comparison documents and independent reviewer: **handled outside the software system by the owner**, replacing the in-system proof rule in #168 `#15` (uploaded quote PDF, independent staff reviewer, Owner or Finance sign-off). Not a build or staging blocker and no in-system gate or evidence store is required. The "paperwork not yet verified" warning on a shareholder settlement stays, covered by the D16 exception. Earlier status "not started, open blocker" is withdrawn. Confirmed again by the owner 2026-12-16 after comparing with #168 `#15` | Owner (session) | 2026-12-16 |
| D14 | Waiver (Treasury stand-in) payment keeps one approval: the existing listing approval plus the independent waiver authorizer already required by migration 063. No second Treasury approval is added | Owner (session) | 2026-12-16 |
| D15 | **Superseded 2026-12-16 (#168 `A05-D15-LEGAL`):** keep the migration 054 rule. Finance proposes and an independent Owner approves an emergency cancellation of an approved or live deal, refunding every contribution to its original source. **Scope confirmed 2026-12-16 (owner):** only while 054's preflight passes: no shipment step started, no expense beyond planned, no sale, no settlement, no open funding request, no earlier refund and no restricted contributor. After that the deal is settled, not cancelled (matches `GLOSSARY.md`). The #168 wording "any pre-completion deal" is read with this scope. No new cancellation SQL is needed. Earlier ruling, now withdrawn: a live deal of any kind cannot be cancelled or refunded until it finishes | Owner (session) | 2026-12-16 (twice) |
| D16 | Related-party and Sharia documentary blocker on a shareholder settlement: the owner may approve with a signed, permanently recorded exception that accepts the unverified paperwork. D12 and D13 are handled outside the software system (#168 `#14`, D13); the exception only records in the system that the paperwork was not checked there. Needs a design for how the exception is stored and who counts as "owner" before it is built | Owner (session) | 2026-12-16 |
| D17 | The owner's documentary exception (D16) is given by a typed in-system confirmation while logged in as the owner, not by an uploaded signed document. The record stores the exact wording, who confirmed, the database clock time and the exact settlement it covers. Weaker than a signed document because proof rests on the login; staff MFA (A01) is unfinished. B01 must confirm this intake before SQL is written (221 reservation) | Owner (session) | 2026-12-16 |
| D18 | The owner's exception confirmation (D17) accepts today's staff login check: server-verified login (with the staff second step where enabled), no fresh re-login and no provider session revocation check. A01 reviewed this on #152 (comment 7750951172); B01 keeps the final ruling. A stronger check would need separate A01 work | Owner (session) | 2026-12-16 |
| D19 | **From #168 `#17` (`BE-22-R2-HOLD-ZERO`):** at payout, an investor whose account is frozen or suspended is credited to their wallet as normal and withdrawals stay held until compliance clears. A deal with $0 to distribute closes with a $0 receipt and no ledger transfer | Owner (register) | 2026-12-16 |
| D20 | **From #168 `#23` (`BE-20-R3-RECOVERY`):** insurance payouts and salvage sales go into the deal's escrow and are split pro-rata; the platform fee applies only if the deal makes a profit overall. A change to a party's Shareholder status applies only to future deals; existing deals keep their pinned status | Owner (register) | 2026-12-16 |
