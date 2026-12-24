# SHEHNAT — Finalized Owner Decisions Register (2026-12-16)

- **Decided by:** Shabib (Owner)
- **Baseline reviewed commit:** `9a471f7e` (`main`)
- **Recorded on:** 2026-12-16 (last questionnaire sync: `2026-12-16T03:58:03+04:00`)
- **Total dockets resolved:** **59 / 59** (`0` pending)
- **Governance rule:** This register records policy, scope, operational, and PR-sequencing approvals by the project owner. Policy approval does **not** mark unimplemented or untested engineering tasks in `TASKS.md` as built or production-ready; every code change must still pass its required automated checks and staging verification before live money movement.

---

## Executive Summary — Launch Baseline & Key Non-Default Rulings

1. **V1 Launch Scope (`POL-18`, `#24`, `#25`, `#44`):**
   - **In v1:** Full Investor App + Admin + Split Deal Broker v1 scope, including Shareholder shipment settlement (`#147`), PDF receipts, Email & Push notifications, and Manual Bank Top-up / Withdrawal (`ADR 0025`).
   - **Read-only / Deferred:** Investor **Equity tab stays read-only for v1** (`#24`, `#25`); automated Payment Gateway is deferred to Phase 2 (`ADR 0025`); Deal Broker app handles **Onboarding, Listing Submission, Counter-Offers, and Deposit/Wallet** in v1 while Admin Ops logs shipment execution, expenses, and sales (`DBR-050–085` moves to Phase 2, `#44`).
2. **Financial Rules, Sharia & Bank Accounts (`#10`–`#24`):**
   - **FBR v1.1 (`#10` `A05-D11`):** 19 rules + `D1–D18` stand as complete for v1.1 build (`no hidden extra rules`); formal signed PDF follows before live launch.
   - **Loss Recovery (`#11` `A05-D6-CAP`):** Direct uncapped Treasury loss absorption with explicit Owner + Finance approval; Reserve Fund stays untouched.
   - **Emergency Cancellation (`#13` `A05-D15-LEGAL`):** Keep Migration `054` 2-person (Finance + Owner) emergency cancellation/refund rule.
   - **Sharia Mandate (`#14` `A05-D12`) & Legal Client-Funds Confirmation (`#19` `MB-02`):** Explicitly handled outside the software system — do not block engineering or staging.
   - **Company Receiving USD Bank Account (`#20` `MB-03`):** Keep configurable as needed (do not mandate upfront); seed a synthetic test account on staging.
   - **Deposit Limits & Reversed References (`#21` `IBD-M2-REVERSAL-REF`):** **No minimum or maximum deposit limit**; exact `bank_reference` may be reused after reversal.
   - **Buyer-Default Resale (`#22` `BE-20-R1-RESALE`):** Handled manually outside the app in v1 (keep shipment frozen in incident state).
3. **Auth, KYC, Admin & UX Standards (`#26`–`#43`):**
   - **Sign-in (`#27` `POL-01`):** Google Sign-In + Email/Password (with forgot-password) at launch; Phone OTP, PIN, and Biometrics deferred.
   - **Demo Mode (`#26` `POL-16`):** Instant Demo Mode after authenticated sign-in/sign-up, with a first-use Home invitation and Profile switch; pretend money only, no real financial effects; resets only by the Reset demo button; works on phone and web (amended 2026-12-16), while removing standalone `production/investor_demo/` (`#01` `PR-163`).
   - **Compliance & Terms (`#30` `ADM-037-038`, `#32` `ADM-058`):** 7-day compliance check validity window with manual sanctions lookup + required reference note; Admin reviewers can directly edit shipment steps, goods, and costs inside Revised Terms.
   - **Localization & Design System (`#43` `POL-17-STACK`):** English-only at v1 launch (Arabic RTL in Phase 2); keep React Admin web portal; commit official brand design tokens in `docs/design-system/`.
4. **CI, Infra, Staging & Release Controls (`#01`–`#09`, `#45`–`#54`):**
   - **PR Consolidation & Merges:** Proceed with cleanup/merge sequence (`#163` closing `#135/#139/#144`; `#156`; `#142` closing `#143`; `#132`; `#154`; `#126`; `#166`; `#152` wave; `#153`) with **manual `main` merge control** (`#48` `GH-BRANCH-PROT`).
   - **Staging & Firebase (`#49`–`#54`):** Keep temporary staging MFA bypass during development and enable Identity Platform TOTP at final pre-launch freeze (`#49`); clean rebuild of staging DB (`#50`); authorize staging Nginx CSP & Node 22+ prep (`#51`); finish Web staging before native signing (`#52`); add supervised `worker` / `report-exporter` (`#53`); unlock selected safety switches on staging only after DB `219+` (`#54`).

---

## Crosswalk to Existing Specifications & Trackers

| Reference Group | Mapped Docket IDs | Where Also Reflected |
| --- | --- | --- |
| PR Merges & CI Unblocking (`#121`, `#122`, `#124`, `#126`, `#132`, `#135`, `#136`, `#139`, `#142`–`#144`, `#147`, `#150`, `#152`–`#156`, `#159`–`#160`, `#163`, `#165`–`#167`) | `#01`–`#09`, `#46` | PR review / merge wave checklist |
| Financial Business Rules (`SHEHNAT-FBR-001 v1.1`, `A05 D1–D18`, `054`) | `#10`–`#18`, `#55`–`#58` | `docs/production/financial-rules/SHEHNAT-FBR-001-v1.1-IMPLEMENTATION.md`, `A05-OWNER-DECISIONS.md` (PR `#147`) |
| Manual Bank Movement (`ADR 0025`, `MB-02..03`, `IBD-M2`, `BE-20-R1`) | `#19`–`#23`, `#59` | `docs/production/financial-engine/MANUAL_BANK_TASKS.md`, `TASKS.md` |
| Investor Product Policy (`POL-01`–`POL-18`, `COMPLETION_PLAN.md`) | `#10`–`#15`, `#19`–`#27`, `#29`–`#30`, `#34`–`#43`, `#47`, `#55`–`#59` | Detailed `POL-01`–`POL-18` table below |
| Admin Operations & KYC (`ADM-037`, `ADM-038`, `ADM-048`, `ADM-049`, `ADM-058`, `ADM-059`, `ADM-072`, `ADM-073`, `ADM-085`) | `#12`, `#30`–`#34`, `#42`, `#56`, `#59` | Complete docket log below |
| Deal Broker Scope & Tracker Redirect (`DBR-*`) | `#44`–`#47` | `TASKS.md`, `production/deal-broker/TASKS.md` |
| Staging Infra, Signing, Branch Protection & Feature Flags | `#28`, `#48`–`#54` | `TASKS.md` |

### Explicit `POL-01`–`POL-18` Resolution Map (per `production/investor/COMPLETION_PLAN.md`)

| Policy ID | Topic | Owner Decision | Source Docket(s) |
| --- | --- | --- | --- |
| `POL-01` | Authentication methods | Google Sign-In + Email/Password (with forgot-password) for launch; defer Phone OTP, PIN, and Biometrics. | `#27` (`POL-01`) |
| `POL-02` | KYC policy | Add ID expiry date (reject expired IDs), keep configurable blocked countries, defer income/suitability unless UAE regulator requires it; 7-day compliance check validity + manual sanctions lookup with required note. | `#29` (`POL-02`), `#30` (`ADM-037-038`) |
| `POL-03` | Legal agreements | Only Owner publishes legal text; investors accept versioned terms & risk checkboxes in-app (recorded with exact SHA-256 hash); use placeholder text on staging until counsel delivers final copy. | `#35` (`POL-03`) |
| `POL-04` | Deposit provider | Manual USD Bank Wires only for v1 (two-person verified per ADR 0025); gateways move to Phase 2. | `#36` (`POL-04-08`), `#20` (`MB-03`) |
| `POL-05` | Deposit financial policy | **No minimum or maximum deposit limit**; exact `bank_reference` may be reused after reversal; $0 platform fee (actual bank charges only). | `#21` (`IBD-M2-REVERSAL-REF`), `#36` (`POL-04-08`) |
| `POL-06` | Bank verification | 1-staff proof check before withdrawal (match uploaded bank document against KYC legal name); bank account only needed before first withdrawal. | `#37` (`POL-06`) |
| `POL-07` | Withdrawal policy | Two-person verified USD bank wires; `$10,000+` withdrawals need Owner approval; Deal Broker and Investor share the A03 withdrawal safety fence. | `#36` (`POL-04-08`), `#47` (`DBR-DEPOSIT-AND-FENCE`) |
| `POL-08` | Payout provider | Manual USD bank transfer mechanism via ADR 0025; Issue `#136` Gap 6 & PR `#165` IBAN/payout fixes confirmed. | `#36` (`POL-04-08`), `#59` (`PRIOR-ADM073-GAP6-IBAN`) |
| `POL-09` | Settlement rules | 19 FBR items + `D1–D18` complete for v1.1 build (`#10`); Maker-Checker fee/split approval (`#12`); pinned rules for live deals (`#56`); 2-person Finance + Owner emergency cancellation/refund (`#13`); frozen wallet credit with withdrawal hold + `$0` receipt (`#17`). | `#10`, `#12`–`#13`, `#17`, `#55`–`#58` |
| `POL-10` | Loss and recovery | Direct uncapped Treasury loss absorption with Owner + Finance approval (`#11`); manual buyer-default resale outside app in v1 (`#22`); proportional insurance/salvage recovery with fee only on overall profit (`#23`); Ops→Finance→Owner write-off (`#34`); late recoveries included in realized returns (`#39`). | `#11`, `#22`–`#23`, `#34`, `#39` |
| `POL-11` | Equity valuation | **Equity tab stays read-only for v1** (displays Admin-managed balances & history; in-app equity top-ups deferred to Phase 2). | `#24` (`POL-11-13-EQUITY`), `#25` (`POL-18-LAUNCH-SCOPE`) |
| `POL-12` | Treasury profit distribution | 75% Shareholder floor confirmed (`#57`); automated dividend schedules deferred to Phase 2 (`#24`). | `#24` (`POL-11-13-EQUITY`), `#57` (`PRIOR-A05-D7-D9`) |
| `POL-13` | Reserve Fund | D7–D9 Reserve Fund rules stand (`#57`); Reserve Fund stays untouched when Treasury directly absorbs uncapped deal losses (`#11`). | `#11` (`A05-D6-CAP`), `#24`, `#57` (`PRIOR-A05-D7-D9`) |
| `POL-14` | Financial and Sharia approval | Formal Sharia mandate (`#14`) and legal client-funds confirmation (`#19`) are both **handled outside the system**; related-party proof requires uploaded quote PDF + independent Staff Reviewer + Owner/Finance sign-off (`#15`). | `#14` (`A05-D12`), `#15` (`A05-D13`), `#19` (`MB-02`) |
| `POL-15` | Notifications | Approve the 38 notification templates + mark-50-read; use Firebase FCM for push and transactional Email/SMTP in v1. | `#40` (`POL-15-NOTIF`), `#25` |
| `POL-16` | Demo policy | Instant Demo Mode after authenticated sign-in/sign-up, with a first-use Home invitation and Profile switch; pretend money only, no real financial effects; resets only by the Reset demo button; works on phone and web (`#26`, amended 2026-12-16), while removing standalone `production/investor_demo/` (`#01`). | `#26` (`POL-16-DEMO-ACCOUNTS`), `#01` (`PR-163`) |
| `POL-17` | Launch markets and languages | English-only for v1 launch (Arabic RTL in Phase 2); keep React Admin web portal; commit official `docs/design-system/` tokens; configurable blocked countries (`#29`). | `#43` (`POL-17-STACK`), `#29` (`POL-02`) |
| `POL-18` | Production release scope | Full v1 Investor + Admin scope + Split Deal Broker v1 scope (Onboarding, Listing Submission, Counter-Offers, Deposit/Wallet; Admin Ops logs execution/expenses/sales), including Shareholder settlement (`#147`), PDF receipts, and Email/Push — **except** Payment Gateway (manual bank via ADR 0025) and Equity writes (**Equity tab stays read-only for v1**). | `#24`, `#25` (`POL-18-LAUNCH-SCOPE`), `#44` (`DBR-LAUNCH-SCOPE`) |

---

## Complete 59-Docket Decision Log

### SEC-01 — Code Merges & Automated Checks (9 dockets)

> Ready-to-merge app updates and automated build fixes waiting for your go-ahead.

| # | Docket ID | Priority | Question / Topic | Decided Answer | Owner Note & Context | Refs |
| --- | --- | --- | --- | --- | --- | --- |
| 01 | `PR-163` | P0 | Combine the new Investor App updates and close the 3 older PRs? | **Yes (Recommended): Fix the 2 doc conflicts, run all checks, merge #163, and close #135, #139, and #144.** | — | [PR #163](https://github.com/shabibmr/shehnat/pull/163), [PR #135](https://github.com/shabibmr/shehnat/pull/135), [PR #139](https://github.com/shabibmr/shehnat/pull/139), [PR #144](https://github.com/shabibmr/shehnat/pull/144) |
| 02 | `PR-156` | P0 | Stop work-in-progress PRs from showing false red errors on final release checks? | **Yes (Recommended): Merge #156 so draft PRs skip final release gates (while still running normal tests).** | — | [PR #156](https://github.com/shabibmr/shehnat/pull/156), [CI Policy](https://github.com/shabibmr/shehnat/blob/main/docs/development/CI_POLICY_V2.md) |
| 03 | `PR-142` | P0 | Fix the automated browser tests that are failing to install Chrome (#142 vs #143)? | **Approve (Recommended): Sync #142 with main (verifying strict feed matching), merge #142, and close duplicate #143.** | — | [PR #142](https://github.com/shabibmr/shehnat/pull/142), [PR #143](https://github.com/shabibmr/shehnat/pull/143) |
| 04 | `PR-132` | P0 | Run mobile app builds on your trusted Mac mini instead of broken GitHub servers (#132)? | **Do both (Recommended): Fix GitHub's Gradle plugin config AND activate #132 Mac mini builds after runner isolation check.** | — | [PR #132](https://github.com/shabibmr/shehnat/pull/132) |
| 05 | `PR-154` | P1 | Remove old 15 Dec / 31 Dec deadlines from project trackers (PR #154)? | **Yes (Recommended): Refresh #154 onto latest main (keeping recent tracker updates & demo removal) and merge.** | — | [PR #154](https://github.com/shabibmr/shehnat/pull/154) |
| 06 | `PR-126` | P1 | Update the Admin testing checklist for Firebase login (PR #126)? | **Yes (Recommended): Sync #126 with main, mark ready, and merge.** | — | [PR #126](https://github.com/shabibmr/shehnat/pull/126), [Issue #125](https://github.com/shabibmr/shehnat/issues/125) |
| 07 | `PR-166` | P0 | Customer 'Add Funds by Bank Transfer' screen (PR #166 — needs 2 quick test fixes)? | **Approve once fixed (Recommended): Have the agent fix the API schema & staff test list, pass all checks, and merge #166 (keep switch OFF).** | — | [PR #166](https://github.com/shabibmr/shehnat/pull/166) |
| 08 | `PR-152-ADMIN` | P0 | How should we merge the big Backend & Admin PRs (#152, #121, #122, #124)? | **Merge via B01 (#152) wave (Recommended): Let B01 finish full checks and land the combined #152/#121/#124 wave, then update #122.** | — | [PR #152 (B01)](https://github.com/shabibmr/shehnat/pull/152), [PR #121 (Cfg)](https://github.com/shabibmr/shehnat/pull/121), [PR #122 (Trs)](https://github.com/shabibmr/shehnat/pull/122), [PR #124 (Ops)](https://github.com/shabibmr/shehnat/pull/124) |
| 09 | `PR-153` | P2 | Save the '1-command local test setup' for developers (PR #153)? | **Yes (Recommended): Refresh #153 with main, run checks, and merge into production/local/.** | — | [PR #153](https://github.com/shabibmr/shehnat/pull/153) |

### SEC-02 — Money Rules, Sharia & Bank Transfers (15 dockets)

> How profits, losses, refunds, Sharia sign-off, and manual bank transfers should work.

| # | Docket ID | Priority | Question / Topic | Decided Answer | Owner Note & Context | Refs |
| --- | --- | --- | --- | --- | --- | --- |
| 10 | `A05-D11` | P0 | Are there 3 missing financial rules, or do your 19 rules + recent answers cover everything (D11)? | **Complete for build: The 19 rules + my D1–D18 answers cover everything for v1.1 (no hidden extra rules); formal signed PDF follows before live launch.** | — | [PR #147 (A05)](https://github.com/shabibmr/shehnat/pull/147) |
| 11 | `A05-D6-CAP` | P0 | If a shipment loses MORE money than all invested capital, is there a cap or do we use the Reserve Fund first? | **Treasury pays directly (no automatic cap; every case needs explicit Owner + Finance approval, Reserve Fund stays untouched).** | — | [PR #147 (A05)](https://github.com/shabibmr/shehnat/pull/147) |
| 12 | `ADM-072-AUTH` | P0 | Who is allowed to approve changes to platform fee & profit-split rules (ADM-072)? | **Maker-Checker (Recommended): Finance staff proposes a rule change, and the Owner approves/publishes (or if Owner proposes, a separate Finance reviewer must check first).** | — | [PR #121](https://github.com/shabibmr/shehnat/pull/121) |
| 13 | `A05-D15-LEGAL` | P0 | Confirm your rule: Can a deal EVER be cancelled once live, or only after shipment starts? | **Keep current rule: Finance + Owner (2-person approval) can cancel & refund any pre-completion deal in emergencies.** | — | [PR #147 (A05)](https://github.com/shabibmr/shehnat/pull/147) |
| 14 | `A05-D12` | P0 | How should we handle formal Sharia adviser sign-off for staging vs. launch (D12)? | **Sharia adviser is already reviewing / documents ready (add details in Notes).** | Skip The Manadate. Will be handled outside the system | [PR #147 (A05)](https://github.com/shabibmr/shehnat/pull/147) |
| 15 | `A05-D13` | P0 | What proof is needed when a Shareholder is also the Buyer or Deal Broker (D13)? | **Staff Check (Recommended): Require an uploaded third-party market quote PDF checked by an independent Staff Reviewer + Owner/Finance sign-off.** | — | [PR #147 (A05)](https://github.com/shabibmr/shehnat/pull/147) |
| 16 | `BE-MGR-ROUND-SELF` | P0 | Round Deal Broker deposits UP to nearest cent, and ban Brokers from investing in their own deals? | **Confirm both (Recommended): Round Broker deposit UP to nearest cent, and forbid Brokers from investing in their own listings.** | — | [TASKS.md](https://github.com/shabibmr/shehnat/blob/main/TASKS.md) |
| 17 | `BE-22-R2-HOLD-ZERO` | P0 | What happens at payout if an investor's account is frozen/suspended, or if $0 is left to distribute? | **Recommended: Credit their wallet as normal while keeping withdrawals frozen until compliance clears; close $0-escrow deals with a $0 receipt (no fake ledger transfer).** | — | [PR #147](https://github.com/shabibmr/shehnat/pull/147) |
| 18 | `BE-TREASURY-STALE` | P0 | Allow cancelling an approved Treasury funding request if investors already covered part of it? | **Recommended: Let Finance or Owner cancel an unexecuted stale Treasury request (with a reason) so a new exact-amount request can be made.** | — | [TASKS.md](https://github.com/shabibmr/shehnat/blob/main/TASKS.md), [PR #122](https://github.com/shabibmr/shehnat/pull/122) |
| 19 | `MB-02` | P0 | Legal sign-off to hold client money in our bank account for manual USD deposits (MB-02)? | **Legal approval is already complete (record entity/lawyer details in Notes).** | Is handled Outside the system | [Issue #136](https://github.com/shabibmr/shehnat/issues/136), [ADR 0025](https://github.com/shabibmr/shehnat/blob/main/docs/adr/0025-manual-bank-money-movement.md) |
| 20 | `MB-03` | P0 | Which company USD bank account and staff members handle manual bank transfers (MB-03)? | **Fake account for staging (Recommended): Seed a dummy test bank account + test Finance/Owner logins on staging; add real corporate bank at production cutover.** | The Bank Account will be added as needed. Do not mandate the account now. Keep it configurable. | [PR #166](https://github.com/shabibmr/shehnat/pull/166) |
| 21 | `IBD-M2-REVERSAL-REF` | P1 | Manual bank rules: reusing a reversed bank reference & min/max deposit limits | **Allow reusing the exact same bank reference after reversal; set limits in Notes.** | No minimum & maximum deposit limit | [Issue #136](https://github.com/shabibmr/shehnat/issues/136), [PR #166](https://github.com/shabibmr/shehnat/pull/166) |
| 22 | `BE-20-R1-RESALE` | P1 | If the original buyer defaults and we resell the shipment to a new buyer, what rules apply (BE-20-R1)? | **Handle buyer-default resales manually outside the app for v1 launch (keep shipment frozen in incident state).** | — | [PR #160 (A08)](https://github.com/shabibmr/shehnat/pull/160) |
| 23 | `BE-20-R3-RECOVERY` | P1 | How should insurance payouts, salvage sales, and mid-deal Shareholder status changes work? | **Recommended: Insurance/salvage goes into deal escrow split proportionally (fee only if overall deal makes a profit); Shareholder changes apply ONLY to future deals (existing deals stay unchanged).** | — | [PR #147](https://github.com/shabibmr/shehnat/pull/147) |
| 24 | `POL-11-13-EQUITY` | P1 | How should Equity Shareholders see their stake and receive their 75% profit share (POL-11–13)? | **Read-only for v1 (Recommended): Equity screen displays balances & history managed by Admin; defer in-app equity top-ups and automated dividend schedules to Phase 2.** | — | [Issue #93](https://github.com/shabibmr/shehnat/issues/93) |

### SEC-03 — App Features, Login, KYC & Launch Rules (19 dockets)

> What investors and admins see at launch, login/ID rules, notifications, and app stack.

| # | Docket ID | Priority | Question / Topic | Decided Answer | Owner Note & Context | Refs |
| --- | --- | --- | --- | --- | --- | --- |
| 25 | `POL-18-LAUNCH-SCOPE` | P0 | Which features MUST be in v1 Launch vs. saved for Phase 2 (POL-18 / DEP-20)? | **Full Scope in v1: Include Shareholder settlement, Equity writes, PDF receipts, and Email/Push in v1 (only Payment Gateway deferred via manual bank).** | Confirmed: Equity tab stays read-only for v1 (per #24); Shareholder shipment settlement, PDF receipts, and Email/Push stay in v1; Payment Gateway deferred via manual bank. | [Issue #93](https://github.com/shabibmr/shehnat/issues/93) |
| 26 | `POL-16-DEMO-ACCOUNTS` | P1 | Do we still need 'Demo Accounts' inside the main app (POL-16)? | **Instant Demo Mode after authenticated sign-in/sign-up, with a first-use Home invitation and Profile switch; pretend money only, no real financial effects; resets only by the Reset demo button; works on phone and web.** *(Amended 2026-12-16: supersedes the earlier staff-issued, daily-reset and signed-out entry proposals; the owner approved post-login entry and the illustrated Home card on 2026-12-16.)* | — | [PR #163](https://github.com/shabibmr/shehnat/pull/163), [PR #154](https://github.com/shabibmr/shehnat/pull/154) |
| 27 | `POL-01` | P0 | How will Investors & Deal Brokers log in at launch: Google only or Email/Phone/PIN/FaceID too (POL-01)? | **Google Sign-In + Email/Password (with forgot-password) for launch; defer Phone OTP, PIN, and Biometrics.** | — | [Issue #93](https://github.com/shabibmr/shehnat/issues/93) |
| 28 | `STG-08` | P0 | Security: Keep 15-minute login token window & current registration check (STG-08, A01 #167)? | **Keep current setup (Recommended): Instant DB block on every request + 15-min token cap, and keep existing `/me` registration recovery.** | — | [PR #167 (A01)](https://github.com/shabibmr/shehnat/pull/167) |
| 29 | `POL-02` | P0 | What extra ID & income questions do Investors need to answer during KYC (POL-02)? | **Recommended: Add ID expiry date (reject expired IDs), keep configurable blocked countries, and defer income/suitability questionnaire unless UAE regulator requires it.** | — | [PR #167](https://github.com/shabibmr/shehnat/pull/167) |
| 30 | `ADM-037-038` | P0 | KYC Review rules: how long do compliance checks stay valid (24h vs 7d) & how do we screen sanctions? | **7-day validity (better over weekends) + manual sanctions lookup with required reference note.** | — | [Issue #12](https://github.com/shabibmr/shehnat/issues/12) |
| 31 | `ADM-048-DB010` | P0 | Who can sign up as a Deal Broker (Companies & Individuals?) and who approves them? | **Both Companies & Individuals (Recommended): Support Company (trade license + signatory + trading proof) and Individual Traders; any assigned reviewer approves at default limit, Owner required to override limit.** | — | [PR #118](https://github.com/shabibmr/shehnat/pull/118) |
| 32 | `ADM-058-REVISED-TERMS` | P1 | When Admin proposes 'Revised Terms' on a listing, can they edit only the 3 money terms or the whole shipment plan? | **Allow Admin reviewers to directly edit shipment steps, goods, and costs inside Revised Terms.** | — | [Issue #12](https://github.com/shabibmr/shehnat/issues/12) |
| 33 | `ADM-059-COUNTERPARTY` | P1 | How do Admin staff verify the Buyer and Supplier on a shipment (ADM-059)? | **Staff document verification (Recommended): Staff inspect uploaded PO/SO/trade license + country check and mark Verified/Rejected with a logged note.** | — | [Issue #12](https://github.com/shabibmr/shehnat/issues/12) |
| 34 | `ADM-085-WRITEOFF` | P1 | Who approves a total-loss Shipment Write-Off, plus Prohibited Goods & Staff Creation rules? | **Recommended: Ops proposes write-off → Finance checks + Owner gives final approval; Owner manages Prohibited Goods in Admin Settings; create staff via audited CLI for v1.** | — | [Issue #125](https://github.com/shabibmr/shehnat/issues/125) |
| 35 | `POL-03` | P0 | How should Investors sign legal terms & investment risk agreements (POL-03)? | **In-app checkbox + Owner publishes text (Recommended): Only Owner publishes legal text; investors accept versioned terms & risk checkboxes in-app (recorded with exact SHA-256 hash). Use placeholder text on staging until counsel delivers final copy.** | — | [PR #139](https://github.com/shabibmr/shehnat/pull/139) |
| 36 | `POL-04-08` | P0 | Confirm launch money flow: Manual USD Bank Wires only (no card/payment gateway in v1)? | **Confirm Manual Bank only for v1 (Recommended): Two-person verified USD bank wires in & out; $10,000+ withdrawals need Owner approval; $0 platform fee (actual bank charges only); gateways move to Phase 2.** | — | [ADR 0025](https://github.com/shabibmr/shehnat/blob/main/docs/adr/0025-manual-bank-money-movement.md) |
| 37 | `POL-06` | P0 | How do we verify an investor's personal bank account before they withdraw (POL-06)? | **1-staff proof check before withdrawal (Recommended): Staff match uploaded bank document against KYC legal name; bank account only needed before first withdrawal.** | — | [PR #165](https://github.com/shabibmr/shehnat/pull/165) |
| 38 | `ADR-0004-VIS` | P1 | Keep Buyer, Supplier, Broker & trade documents hidden from Investors (ADR 0004)? | **Keep strict privacy (Recommended): Show all financial numbers & milestone updates, keep counterparties/other investors anonymous, and keep uploaded trade docs staff-only.** | — | [Issue #1](https://github.com/shabibmr/shehnat/issues/1), [PR #139](https://github.com/shabibmr/shehnat/pull/139) |
| 39 | `IBD-11-12-RETURNS` | P1 | Investor Portfolio: Show an estimated payout date & include late recoveries in total returns? | **Recommended: Show target date clearly labeled 'Estimated cycle end (not guaranteed)', and include corrections & late recoveries in realized return totals.** | — | [Issue #93](https://github.com/shabibmr/shehnat/issues/93) |
| 40 | `POL-15-NOTIF` | P1 | Approve the 38 notification templates, 'Mark up to 50 read', and Email/Push providers? | **Approve all (Recommended): Accept the 38 templates + mark-50-read; use Firebase FCM for push and transactional Email/SMTP (name email service like Postmark/SES in Notes if ready).** | — | [PR #155 (A06)](https://github.com/shabibmr/shehnat/pull/155), [PR #144](https://github.com/shabibmr/shehnat/pull/144) |
| 41 | `BATCH3-OPS` | P2 | Approve default limits for CSV exports (24h), Admin audit downloads (31 days), and server speed? | **Approve all defaults (Recommended): 24h CSV retention, 31-day/1,000-row audit cap, 500ms/1s speed targets, pinned slim server images, and append-only staff notes.** | — | [PR #159 (A09)](https://github.com/shabibmr/shehnat/pull/159) |
| 42 | `ADM-049-14D` | P1 | If we suspend a Deal Broker who has active shipments, freeze new deals or block suspension? (+14-day timeouts) | **Recommended: Suspending a Broker immediately blocks new listings & withdrawals while Ops finishes existing live shipments; confirm 14-day offer/deposit timeouts.** | — | [TASKS.md](https://github.com/shabibmr/shehnat/blob/main/TASKS.md) |
| 43 | `POL-17-STACK` | P1 | Launch in English only first (Arabic later), keep React Admin, and lock official brand colors? | **Recommended: English-only for v1 launch (Arabic in Phase 2); keep React Admin web portal; commit official brand design tokens.** | — | [Issue #93](https://github.com/shabibmr/shehnat/issues/93) |

### SEC-04 — Deal Broker App Scope & Workflow (4 dockets)

> What shipment owners (Deal Brokers) can do in their app at launch vs. later.

| # | Docket ID | Priority | Question / Topic | Decided Answer | Owner Note & Context | Refs |
| --- | --- | --- | --- | --- | --- | --- |
| 44 | `DBR-LAUNCH-SCOPE` | P0 | What should Deal Brokers be able to do in their app at v1 Launch (PR #118, DBR-001–111)? | **Split v1 Scope (Recommended): Deal Broker app handles Onboarding, Listing Submission, Counter-Offers & Deposit/Wallet; Admin Ops records shipment progress, expenses & sales for v1 (Broker views progress read-only). Self-service ops moves to Phase 2.** | — | [PR #118](https://github.com/shabibmr/shehnat/pull/118) |
| 45 | `DBR-ROLE-STUB-CLEANUP` | P1 | Confirm 'Deal Broker' maps to `manager` in code & clean up the old `deal-broker/` folder? | **Yes (Recommended): Confirm 'Deal Broker' = `manager`/`company` in API/DB, and update/clean up the stale `production/deal-broker/` redirect.** | — | [TASKS.md](https://github.com/shabibmr/shehnat/blob/main/TASKS.md) |
| 46 | `DBR-DRAFT-DELETE-WITHDRAW` | P0 | Can a Deal Broker delete their own draft or withdraw a listing before investors fund it? | **Yes (Recommended): Let Brokers delete unsubmitted drafts and withdraw pending/unfunded listings BEFORE `live` / any contribution; add pagination for >100 listings.** | — | [PR #118](https://github.com/shabibmr/shehnat/pull/118) |
| 47 | `DBR-DEPOSIT-AND-FENCE` | P0 | Do Deal Brokers fund their listing deposit via the same manual bank transfer + wallet, and accept the #150 withdrawal fix? | **Approve both (Recommended): Brokers use the same party wallet + manual bank wire for deposits (with version check), and Deal Broker adopts A03's withdrawal safety fence.** | — | [PR #118](https://github.com/shabibmr/shehnat/pull/118), [PR #150 (A03)](https://github.com/shabibmr/shehnat/pull/150) |

### SEC-05 — Servers, Test Site & Go-Live Switches (7 dockets)

> Setting up test accounts, fixing the staging database, mobile signing, and turning features on.

| # | Docket ID | Priority | Question / Topic | Decided Answer | Owner Note & Context | Refs |
| --- | --- | --- | --- | --- | --- | --- |
| 48 | `GH-BRANCH-PROT` | P0 | Lock GitHub `main` branch so nobody can merge without green checks? | **Keep manual for now (only I click Merge after checking runs).** | — | [CI Policy](https://github.com/shabibmr/shehnat/blob/main/docs/development/CI_POLICY_V2.md) |
| 49 | `STG-06-MFA` | P0 | Upgrade Firebase staging to Blaze plan so Staff 2-Step MFA (Authenticator app) can turn on? | **Keep the staging MFA bypass during development; turn on Identity Platform TOTP at final pre-launch freeze.** | — | [Staging Rollout](https://github.com/shabibmr/shehnat/blob/main/production/staging/STAGING_ROLLOUT.md) |
| 50 | `STG-02-DB` | P0 | Fix the Staging Database (currently stuck way behind at migration 039 vs. 219 on main)? | **Clean rebuild (Recommended — test data only): Confirm Supabase Data API is OFF, reset staging `public` schema, and run exact Git migrations `000`–`219` + test seeds so staging matches CI 100%.** | — | [Migration Audit](https://github.com/shabibmr/shehnat/blob/main/production/admin/docs/GROUP-02-MIGRATION-HISTORY.md) |
| 51 | `STG-HOST-CSP` | P1 | Update staging server: verify Node 22+, tighten Nginx security headers & add GitHub deploy secrets? | **Authorize staging server prep (check Node 22+ & RAM, tighten Nginx CSP, and set GitHub `staging` secrets).** | — | [Security Gate](https://github.com/shabibmr/shehnat/blob/main/production/staging/SECURITY_ACCEPTANCE.md) |
| 52 | `NATIVE-SIGN` | P1 | Mobile app store signing: finish Web staging first, or set up Apple & Android certificates now? | **Web staging first (Recommended): Finish Web staging testing across Admin, Investor & Deal Broker first, then I will share Apple/Android signing credentials.** | — | [Firebase Setup](https://github.com/shabibmr/shehnat/blob/main/production/investor/docs/FIREBASE_CONFIGURATION.md) |
| 53 | `WORKER-AUTH` | P1 | Allow background workers (sending notifications & generating CSV reports) to run on staging? | **Yes (Recommended): Add supervised `worker` and `report-exporter` Docker services using restricted DB logins (`shehnat_worker`, `shehnat_exporter`).** | — | [PR #155](https://github.com/shabibmr/shehnat/pull/155), [PR #159](https://github.com/shabibmr/shehnat/pull/159) |
| 54 | `FIN-GATES-24` | P0 | How should we unlock the 24 safety switches that currently block all money & shipment actions? | **Unlock on Staging after DB upgrade (Recommended): Keep defaults `false` in Git; once staging DB reaches `219+`, enable selected switches on STAGING ONLY for testing; keep PRODUCTION locked `false` until final go-live sign-off.** | — | [Gates List](https://github.com/shabibmr/shehnat/blob/main/production/admin/docs/ADM-006-ACCEPTANCE.md) |

### SEC-06 — Decisions You Already Made (14–16 Dec) (5 dockets)

> Already saved in answers.json from your earlier chats — shown here so you can confirm or change them.

| # | Docket ID | Priority | Question / Topic | Decided Answer | Owner Note & Context | Refs |
| --- | --- | --- | --- | --- | --- | --- |
| 55 | `PRIOR-A05-D1-D4` | P0 | Expense Adjustments, Unused Retention & No Automatic Wallet Debits (15 Dec ruling) | **Confirmed as recorded (D1–D4 stand).** | Pre-populated from docs/production/settlement/A05-OWNER-DECISIONS.md (2026-12-15 session). | [PR #147](https://github.com/shabibmr/shehnat/pull/147) |
| 56 | `PRIOR-A05-D5-ADM072` | P0 | Existing Live Deals Keep Their Original Rules When Fee/Split Rules Change (15 Dec ruling) | **Confirmed as recorded (original pinned rules, terms & deadlines preserved).** | Pre-populated from PR #121 comment (ADM-072, 2026-12-15) & A05 D5. | [PR #121](https://github.com/shabibmr/shehnat/pull/121) |
| 57 | `PRIOR-A05-D7-D9` | P0 | 75% Shareholder Floor, Reserve Fund Income, Late Recoveries & Refunds (15 Dec ruling) | **Confirmed as recorded (D7–D9 stand).** | Pre-populated from docs/production/settlement/A05-OWNER-DECISIONS.md (2026-12-15 session). | [PR #147](https://github.com/shabibmr/shehnat/pull/147) |
| 58 | `PRIOR-A05-D14-D18` | P0 | Waiver Single Approval & In-App Owner Override for Staging Shareholder Settlement (16 Dec ruling) | **Confirmed as recorded (D14 and D16–D18 stand).** | Pre-populated from PR #147 / #152 D14 & D16–D18 records (2026-12-16). | [PR #147](https://github.com/shabibmr/shehnat/pull/147), [PR #152](https://github.com/shabibmr/shehnat/pull/152) |
| 59 | `PRIOR-ADM073-GAP6-IBAN` | P1 | Template Publishing, Payout Failure Fix & IBAN Checks (14–15 Dec rulings) | **Confirmed as recorded (all three rulings stand).** | Pre-populated from PR #121 (ADM-073), Issue #136 (Gap 6), and merged PR #165. | [PR #121](https://github.com/shabibmr/shehnat/pull/121), [Issue #136](https://github.com/shabibmr/shehnat/issues/136), [PR #165](https://github.com/shabibmr/shehnat/pull/165) |

---

## Clarification Notes Captured Directly From Owner

- **`#14` (`A05-D12` Sharia Mandate):** *"Skip The Manadate. Will be handled outside the system"* — no in-app Sharia gate blocks settlement or engineering.
- **`#19` (`MB-02` Legal Confirmation on Holding Client Funds):** *"Is handled Outside the system"* — tracked outside code; does not block engineering or staging.
- **`#20` (`MB-03` Company USD Bank Account):** *"The Bank Account will be added as needed. Do not mandate the account now. Keep it configurable."* — use a synthetic receiving account on staging.
- **`#21` (`IBD-M2-REVERSAL-REF` Deposit Reference & Limits):** Reusing exact `bank_reference` after reversal is **allowed**, with **"No minimum & maximum deposit limit"**.
- **`#24` & `#25` (`POL-18` Equity Tab & V1 Bundle):** **"No. Equity tab should be read only."** Automated Payment Gateway is deferred (handled via ADR 0025 manual bank); Shareholder shipment settlement (`#147`), PDF receipts, and Email/Push remain in v1.
- **`#48` (`GH-BRANCH-PROT` Main Merge Control):** Keep manual merge control on `main` (owner clicks Merge after checks pass).
- **`#49` (`STG-06-MFA` Staging MFA):** Keep temporary staging MFA bypass during development; enable Identity Platform TOTP at final pre-launch freeze.

---

## Addendum recorded 24 December 2026 — performance

Owner instruction given on 16 December 2026 and, until now, recorded only in the Investor redesign plan: measuring performance and setting performance targets is **Phase 2**, together with Arabic and right-to-left. Do not build or measure targets before then.
