# Backend reconciliation — 2026-12-14 (partial evidence checkpoint)

Pinned main: 67b95b1614e17571d1515af1156a52a76ef47afa. Root TASKS.md blob: b2e6e7b6556ded5812acb75f8fa54940fa1cd7ae. Documentation only; not full source certification or release acceptance. No historical checklist item newly checked. Branch ancestry is not feature equivalence.

## Coverage

{"inventory only":80,"diverged (previous comparison)":30,"ancestor (previous comparison)":52,"ahead (previous comparison; head refresh needed)":2,"baseline":1}; 165 existing branch inventory entries and 12 open PRs. Earlier comparisons used pinned main but exact head not captured for every branch; inventory-only rows and all unverified source/test differences remain open. 32 parents mapped, 25 residuals retained open; not every historical subtask independently verified. Manual bank 23/26 checked in source; MB-02/03/46 remain open.

## Parent requirements
| ID | Requirement | Reconciled evidence |
|---|---|---|
| BE-01 | Staging security and authentication | TLS and restricted startup present; MFA/staging acceptance remains |
| BE-02 | IAM and user administration | 041 SQL identical to main 047; provisioning acceptance remains |
| BE-03 | Approval engine completion | 041/042/043/049 lifecycle/history slices; full legacy equivalence pending |
| BE-04 | Investor registration and KYC | 043 SQL identical to main 048; KYC policy and staging acceptance remain |
| BE-05 | Deal Broker registration | 044 function inventory matches; body differences pending review |
| BE-06 | Master data and configuration | 045 SQL identical; #121 configuration candidate unmerged |
| BE-07 | Listing lifecycle completion | 046 and 042/052/059 SQL identical; policy and cross-domain acceptance remain |
| BE-08 | Investor read API completion | Read APIs integrated in slices; #138 merged; client dependencies remain |
| BE-09 | Wallet and investment validation | Manual bank and #136 fix ancestors of main; gated and operational acceptance remains |
| BE-10 | Staging integration and regression testing | Staging UAT remains |
| BE-11 | Treasury funding completion | Treasury funding integrated gated; #122/#131 overlap |
| BE-12 | Shareholder management and deposit waivers | 059 SQL identical; shareholder settlement/classification incomplete |
| BE-13 | Listing cancellation and refunds | Cancellation/refund integrated gated; edge cases and UAT remain |
| BE-14 | Withdrawal and approval engine | Manual payout integrated gated; MB-02/03/46 and external provider remain |
| BE-15 | Shipment execution and step management | Shipment execution integrated; #124 149/150/170 unmerged |
| BE-16 | Expense management and approvals | Expense approvals integrated; #124 evidence and #131 liability overlap |
| BE-17 | Sales invoices and receipt management | Sales/receipt integrated; actual bank acceptance remains |
| BE-18 | Escrow and proceeds utilization | Proceeds integrated; combined reconciliation remains |
| BE-19 | Live shipment plan amendments | Overrun #57 and amendment #58 integrated; retain historical numbering alias |
| BE-20 | Incident, loss and write-off management | Amendments integrated; BE-20-R1–R5 remain; #131 recovery slices unmerged |
| BE-21 | Settlement calculation and approval | Settlement diagnostics integrated; #131 approval and preparation unmerged |
| BE-22 | Profit distribution and ledger posting | Distribution previews integrated; #131 gated atomic execution/recovery unmerged |
| BE-23 | Notifications and background workers | Worker foundations integrated; remaining event/provider/supervision scope open |
| BE-24 | Dashboards and reporting APIs | Reporting foundations integrated; retention/workload/amendment coverage open |
| BE-25 | External payment integration adapters | Manual bank integrated; external provider/webhook/fee/reversal acceptance open |
| BE-26 | Database backup, restore and migration management | Upgrade foundations; deployed inventory and operator restore acceptance open |
| BE-27 | Dependency security and reproducible builds | Dependency evidence integrated; final provenance/acceptance open |
| BE-28 | Monitoring, logging and alerting | Metrics foundations; production alerts/supervision open |
| BE-29 | Performance, concurrency and security testing | Concurrency slices; integrated security and workload acceptance open |
| BE-30 | Financial reconciliation and release validation | Diagnostics integrated; #131 financial reconciliation candidate unmerged |
| BE-31 | Production infrastructure and deployment | Production infrastructure and authorization remain |
| BE-32 | Final UAT and release acceptance | Consolidated browser, staging UAT and release authorization remain |

## Canonical residuals — all open

- [ ] BE-20-R1 — Financial resale execution: approve replacement buyer identity evidence, treatment of previous invoices/receipts/refunds/allocations, market-price proof and versioned owner approval; implement gated independently authorized execution with rechecked compliance, evidence, immutable history and reconciliation.

- [ ] BE-20-R2 — Shareholder reclassification: approve prospective/retrospective treatment, pinned terms, consent and existing treasury economics before implementation; preserve owner approval and market-price review.

- [ ] BE-20-R3 — Insurance recovery: approve claim/payer/bank proof, verified receipt allocation, partial/excess/combined recovery and closure/reconciliation; implement only after policy approval.

- [ ] BE-20-R4 — Salvage recovery: approve verified proceeds evidence, payer/bank proof, allocation and closure including combined recovery and original receipt reconciliation; implement only after policy approval.

- [ ] BE-20-R5 — Late recovery disposition: approve pre-/post-settlement allocation, refund, correction journals, beneficiary and paid-distribution adjustments; implement only after policy approval.

- [ ] BE-21-R1 — Trusted settlement proposal, immutable inputs and independent financial approval.

- [ ] BE-21-R2 — Amendment-aware settlement preparation and anonymized participant breakdown.

- [ ] BE-22-R1 — Atomic distribution posting, listing completion, stage 6, audit and outbox; exact replay and rollback.

- [ ] BE-22-R2 — Compliance hold accounting, zero-escrow completion and correction handling.

- [ ] BE-23-R1 — Remaining domain notification integration, rollback and concurrency acceptance.

- [ ] BE-23-R2 — External providers, consent, restricted worker lifecycle and supervision.

- [ ] BE-24-R1 — Amendment-aware reporting and restricted export processor acceptance (including real restricted login/HTTP lifecycle).

- [ ] BE-24-R2 — Reporting retention, scheduling and performance acceptance.

- [ ] BE-30-R1 — Comprehensive source, settlement and journal reconciliation.

- [ ] BE-30-R2 — External payment reconciliation and financial release validation.

- [ ] BE-25-R1 — Real payment provider selection/configuration, provider-bound signed webhook attestation, durable event ingestion and replay/recovery acceptance.

- [ ] BE-25-R2 — Approved wallet credit, external payout, fees, reversals/chargebacks, recovery and exact journal reconciliation; no invented policy or activation.

- [ ] BE-26-R1 — Cross-cluster backup/restore, role recovery and approved operator procedures with domain/security acceptance.

- [ ] BE-26-R2 — Operator-verified deployed migration history/inventory before any separately authorized live migration.

- [ ] BE-27-R1 — Installed artifact/OS package security inventory, reproducibility and provenance; action modernization and supply-chain certification remain separate.

- [ ] BE-28-R1 — Queue backlog, age and dead-letter metrics and acceptance.

- [ ] BE-28-R2 — Production exporter, alert delivery, restricted worker supervision and operational acceptance; no launch authorization.

- [ ] BE-CS-R1 — Legal administration HTTP endpoints and lifecycle acceptance under approved publication authority and content policy.

- [ ] BE-CS-R2 — Staff comments, audit and notification integration with scoped authorization and concurrency acceptance.

- [ ] BE-CS-R3 — Approved mandatory consent enforcement, revocation and applicable financial consent rules.

## Manual-bank source entries

- [x] MB-01 — Owner threshold, bank charges, third-party payers, currency and spent credits decided (2026-12-14).

- [ ] MB-02 — Legal confirmation on holding client funds. *Blocks real money, not engineering.*

- [ ] MB-03 — Name the company receiving account(s) and the staff who record and approve.

- [x] MB-04 — Update the Top-up and Withdrawal entries in `GLOSSARY.md`.

- [x] MB-10 — Party adds a bank account; numbers stored encrypted, only last four shown. Done when a duplicate or restricted-country account is refused.

- [x] MB-11 — Finance verifies or rejects it with proof. Done when only verified accounts can be used and any change clears verification.

- [x] MB-12 — Audited operator script to register a company receiving account.

- [x] MB-13 — Screens: add and view in Investor and Deal Broker apps; verification queue in Admin.

- [x] MB-20 — Migration: manual entry table, setting `finance.manual_bank_enabled` (false), proof document type, restricted grants.

- [x] MB-21 — Record, approve and reject a Top-up. Approval posts `external` → Wallet, writes the payment records (`manual_bank`), claims the bank reference, audits and notifies, all in one transaction.

- [x] MB-22 — Migration and commands for Withdrawals: `approved` → `processing` (claimed, then sent recorded) → `paid` or `failed`. Replaces the guard that blocks these states. Holds become `consumed` or `released`; reject is blocked once claimed.

- [x] MB-23 — Reversal of a posted Top-up, two-person.

- [x] MB-24 — Staff queue and detail endpoints; regenerate Admin API types.

- [x] MB-25 — Confirm Top-up and Withdrawal history reads correctly for both Investors and Deal Brokers, including `paid` and `failed`. Checked through the API for both roles and in the Investor app.

- [x] MB-36 — Deal Broker app: Wallet history and Withdrawal request screens.

- [x] MB-30 — Record a Top-up: find party, enter details, upload proof.

- [x] MB-31 — Approval queue; approve is unavailable to the person who recorded it.

- [x] MB-32 — On an approved Withdrawal: claim, record sent or failed, and confirm.

- [x] MB-33 — History with reversal request and approval.

- [x] MB-40 — The recorder cannot approve or confirm, tested against the database directly.

- [x] MB-41 — Same bank reference twice is refused, including against a Shipment receipt.

- [x] MB-42 — Concurrent approvals and replayed requests post once.

- [x] MB-43 — Restricted, unapproved or blocked-country party is refused at record and at approval.

- [x] MB-44 — Switch off means every write is refused.

- [x] MB-45 — Ledger sums to zero and no Wallet goes negative after every scenario, including reversal and failed payout.

- [ ] MB-46 — Staging run with synthetic money and two staff accounts, plus a daily bank-to-ledger reconciliation procedure written down. The procedure is written: [MANUAL_BANK_RECONCILIATION.md](MANUAL_BANK_RECONCILIATION.md). The staging run is outstanding. The Admin flows were rehearsed in a browser on the disposable local stack (`production/local`), which is not the staging run.

## Legacy source checks

Identical SQL: BE-02 old 041 to main 047; BE-04 old 043 to 048; BE-06 045; BE-07 046. Identical corresponding main migrations on registration-lifecycle 041, listing-return-lifecycle 042, approval-client-contracts 043, secure-listing-evidence 052, shareholder-review-controls 059. Nine migration equivalence checks, not complete source/test equivalence. BE-03 original 042 differs from 049; main 041/042 contain lifecycle functions. BE-05 044 same four function names but different content. Main config/server/db verify deployed TLS, certificate validation, restricted startup and LISTEN_HOST. Remaining legacy code/test/compose/provisioning/MFA/scanner differences require review.

## Active development

PR #131 fa8b531d3ff18f1391ac4873c9a4b5537f7a869c: 71 ahead / 42 behind main, merge base 0cd687f1e208ac2073fa34d87d0adced5993f2a3, migrations 171–183. Prior exact-head workflow snapshot 8 passed, 3 running, 1 native failure 49207121313; refresh and inspect jobs before acceptance. Main 11 push workflows previously passed. #124 migrations 149/150/170; #121 184/185; #122/#118 comparisons no backend source/migration files. Preserve reservations. Cycle 18 recorded LRC 30/30, LRA 7/7, RDC 6/8 (43/45 scoped). RDC 2def4978127a205e021c0d3db5bedc8ffa560967: 49206729478/49206729492 recorded 280/280 PG17/18 and 49206729463 16/16 DB jobs. Four parents open: Reserve domain contention (qualifying income/direct reversal gap), global fallback, final engineering, register closure. Do not infer shareholder income from synthetic balance. Preserve 19 policies, 25 residuals and disabled gates.

## Remaining groups (planning aliases)

- 05 — #131 cycles 18–22 settlement, locking, correction, retention and closure

- 06 — Cycle 25A/20 resale, reclassification, insurance, salvage and recovery

- 07 — Cycle 21 shareholder settlement, Reserve income, Treasury classification; #122

- 08 — Manual bank operational acceptance and external payment provider

- 09 — Manual payout operational acceptance and external payout provider

- 10 — KYC, legal consent and configuration; #121

- 11 — Notifications, reporting, workers; #144

- 12 — Cycle 24 application contracts; #118/#122/#124/#131

- 13 — Cycle 23/26 restricted-runtime and security acceptance

- 14 — Cycle 25E/26 performance, observability, restore, worker reliability

- 15 — Cycle 26–27 integrated engineering and browser acceptance

- 16 — Cycle 28 staging UAT and deployed inventory

- 17 — Production readiness and explicit financial activation authorization

## Open PR snapshot
| PR | Branch | SHA | Draft |
|---|---|---|---|
| #144 | feat/investor-a06-communications-statements | 2dc7e830cf623ddcd35364a5ebf22bca9cdd5193 | true |
| #143 | fix/browser-playwright-apt | 375bad5cd4f23fef0280a8a839679be987a5353f | true |
| #142 | fix/ci-playwright-apt-feed | 5e9b866c462651a9d8f177782be80c37f35a6916 | false |
| #139 | feat/investor-accelerated-a03 | 243c07335bb103b6d9ae4dd965c49d25ce5bde61 | true |
| #135 | feat/investor-continuation-reconciliation | 123a10a3597ed1dc9864354073323cb7302f8b7d | true |
| #132 | ci/trusted-mac-mini-policy-v3 | 004dd4e429bcb66aa17851ca04f6e0659bec0c51 | true |
| #131 | feat/backend-batch4-financial-completion | fa8b531d3ff18f1391ac4873c9a4b5537f7a869c | true |
| #126 | integration/admin-release-acceptance | 2f4ad8c5e6cfed04e94585f4555bf6bc4862b938 | true |
| #124 | feat/admin-operations-completion | 4857c38eea294171cce600090c6bd8d57cc4c0ed | false |
| #122 | feat/admin-treasury-completion | 36c444a60fe61353cc547b018d66294d2db37969 | true |
| #121 | feat/admin-configuration-completion | 43b8941c8dab4c2bc57460956f6303e8f0714cbe | true |
| #118 | integration/deal-broker-batch4 | da0dd1d4d5b51181a695cb6de6f64f72cca3bfb0 | true |

## Inventory and comparison coverage
| Branch | Inventory HEAD | Disposition |
|---|---|---|
| ci/backend-batches-1-2-acceptance-20261212 | 0d6862155360c213ec0ce4a260d897df3528663d | diverged; 10 ahead / 668 behind; 4 changed files; no backend/db/rules files in returned diff |
| ci/inv09-be20-compatibility | ee90deaa632549f237a9b6a648fa1a9d216988c4 | diverged; 39 ahead / 752 behind; 17 changed files; BE-20 migration 065, amendments/sales/app routes and regression changes require semantic comparison |
| ci/investor-ws01-be20 | da1cbac92ecb9999229508fa866a6fa40630c605 | diverged; 37 ahead / 666 behind; 13 changed files; BE-20 migration 065, amendments/sales/app routes and regression changes require semantic comparison |
| ci/native-acceptance-policy-v2 | 08437c6cd249db66799c54dcc9d398b3c8daebdb | behind; 0 ahead / 146 behind; 0 changed files; no backend/db/rules files in returned diff |
| ci/self-hosted-runner | 7f51d2069522efc3e0e65795429e9b2de5a4e12b | diverged; 2 ahead / 678 behind; 12 changed files; no backend/db/rules files in returned diff |
| ci/trusted-mac-mini-policy-v3 | 004dd4e429bcb66aa17851ca04f6e0659bec0c51 | diverged (previous comparison) |
| claude/project-thread-7miets | 9539e1e70362ddbd5f3e9aaa392866d3f8f8cb2a | diverged; 1 ahead / 1145 behind; 229 changed files; no backend/db/rules files in returned diff |
| claude/project-thread-cb4yu3 | 1e5232e8e4f5ab09b72692b8e5ddaeb60b2f3204 | behind; 0 ahead / 664 behind; 0 changed files; no backend/db/rules files in returned diff |
| codex/backend-acceptance-20261211 | 8735fb5e4cfca8a1dfc6eb9578565292f06dbff7 | diverged (previous comparison) |
| codex/backend-hardening | 1645b007ad3a7e72df93b3f8fbe87fc619c0fe17 | ancestor (previous comparison) |
| codex/backend-integration-be02-be07 | 59df67347c514013e3bdd328beb89da34672b042 | ancestor (previous comparison) |
| codex/be-02-iam-staff-reviewers | 69e46d862ef0bef36b0c97a587c278c98aed1efb | diverged (previous comparison) |
| codex/be-03-approval-lifecycle | a5d70182f5adcf1d44b9cf57771302252d36ddb1 | diverged (previous comparison) |
| codex/be-04-investor-kyc | 8caa98a5ca3c4052fe07460540c61654ab626a4f | diverged (previous comparison) |
| codex/be-05-deal-broker | 969c2a95bde95858f659f9cad7a8a3e35d3db888 | diverged (previous comparison) |
| codex/be-06-master-data | 56f5a3ef00f60b28d1bf80a8bd99c5a572f9e006 | diverged (previous comparison) |
| codex/be-07-listing-lifecycle | 6f3ad89f2e33ddd6d75496d8c9ee284b0f5c313a | diverged (previous comparison) |
| codex/be-08-investor-read | edac30831702eeb9ce4ec654836f6487165604a3 | ancestor (previous comparison) |
| codex/be-09-wallet-funding | 93d4e4dc6fbda33e479a52ce753301c851e7c1c6 | ancestor (previous comparison) |
| codex/be-10-staging-acceptance | 7a64156c19f433b730801d7657af0476380b9478 | ancestor (previous comparison) |
| codex/be-11-treasury-management | 803a24c0406ba7f4e97068fdb5b7cf615c364044 | ancestor (previous comparison) |
| codex/be-12-shareholder-waiver | 36929da05e00bcbebd9cf65805f7ded278bb41d6 | ancestor (previous comparison) |
| codex/be-13-cancellation-refunds | 6477a80021603ada5046eb6406b3d621b7027193 | ancestor (previous comparison) |
| codex/be-14-withdrawal-management | 6cb5fc69ebce5cf0a4a00758a300308eb6cba7d8 | ancestor (previous comparison) |
| codex/be-15-shipment-execution | 1a35e3d71a8b7a916ffbe67d58eae64adefbc0ff | ancestor (previous comparison) |
| codex/be-16-shipment-expenses | 2beaa21625dd3d8de4569db2df9d2390a0c6f3ac | ancestor (previous comparison) |
| codex/be-17-shipment-sales | 8cc47bd6f49a67b345480e2f540d1d7d16ea4d98 | ancestor (previous comparison) |
| codex/be-18-proceeds-utilization | 331fbf173ea1ad4b7e79ad5cacc2520a06639f57 | ancestor (previous comparison) |
| codex/be-19-treasury-overrun | 11408720e61e65ed4f4193d27727b2d31988dd4d | ancestor (previous comparison) |
| codex/be-20-shipment-amendments | 4b569ec75c9b24e97091bd27bd163638004ad6bc | ancestor (previous comparison) |
| codex/inv-11-wallet-statements | 33098e1709dd40eb1950f5999ce531d977cdb803 | behind; 0 ahead / 740 behind; 0 changed files; no backend/db/rules files in returned diff |
| codex/inv-12-top-up-readiness | e21879de6ec0c6c9335d00079fa1fbf1d0d88adc | behind; 0 ahead / 540 behind; 0 changed files; no backend/db/rules files in returned diff |
| codex/inv-13-withdrawal-requests | 06ee135ed1ad2cb4252b4fd4cea80fa11f282f1e | behind; 0 ahead / 468 behind; 0 changed files; no backend/db/rules files in returned diff |
| codex/inv-15-equity-read | 7a3447692c2f2bdde4e58c5b093a2c83f28f840c | behind; 0 ahead / 460 behind; 0 changed files; no backend/db/rules files in returned diff |
| codex/inv-16-isolated-demo | dec3ef314edc0a193a7f92db714b03b5949e4eb4 | behind; 0 ahead / 645 behind; 0 changed files; no backend/db/rules files in returned diff |
| codex/inv-17-accessibility-responsive | 465c72ffee2602c0039f37530e64d38327671561 | inventory only |
| codex/inv-18-release-acceptance | 8be056f5ecd2e5fb4a6be1caab2b5dd0084cfad4 | inventory only |
| codex/investor-auth-acceptance | e5039bd97dc645d03e3c18030439bb668141ac3d | inventory only |
| codex/investor-bloc-foundation | 0f18b3941c4b987e16b599ae5f757e2aff86584a | inventory only |
| codex/investor-dashboard-discovery | 9c518bb48dcbda666bde553d228e1a0081482d9d | inventory only |
| codex/investor-firebase-auth | 56784136f4f79aefb7cb1086ca79aaa1350bdff4 | inventory only |
| codex/investor-kyc-access | c9689bc45e664150ea2fa5b98797fb47e10cd71f | inventory only |
| codex/investor-native-release-readiness | 73ff8f117a53e81b6098293036e492185dc21849 | inventory only |
| codex/investor-participation | 764e5c2605bd463538ceb4950b7aeada79eac221 | inventory only |
| codex/investor-participation-hardening | 42cbc38392779983f3362e9e5357d3b97afa7209 | inventory only |
| codex/investor-portfolio-wallet-integration | 62d3eeb9f6560fe81f50ed77304573a8028d5872 | inventory only |
| codex/investor-profile | e3c0b19b556dbd55c82f5e287b8482f0a20dd8d5 | inventory only |
| codex/investor-registration | 502687d142f7c06732e1059dbd20136dcd2bf5b0 | inventory only |
| docs/backend-task-reconciliation-20261211 | a8d572e6051a032d10e70a575cf2ee15870c8831 | ancestor (previous comparison) |
| feat/admin-audit-notifications-completion | da1d2775e7993d48989e58a8b23907baa0aaa9e8 | ancestor (previous comparison) |
| feat/admin-configuration-completion | 43b8941c8dab4c2bc57460956f6303e8f0714cbe | diverged (previous comparison) |
| feat/admin-iam-compliance-completion | 6c9d382a1432d74e549343f770971bcffd524857 | ancestor (previous comparison) |
| feat/admin-listing-completion | a5955bc8ec6f879fecb117a93c42f5d74f3cd462 | ancestor (previous comparison) |
| feat/admin-operations-completion | 4857c38eea294171cce600090c6bd8d57cc4c0ed | diverged (previous comparison) |
| feat/admin-treasury-completion | 36c444a60fe61353cc547b018d66294d2db37969 | diverged (previous comparison) |
| feat/approval-client-contracts | 20596e8ced6d368458767a9807a8994c2c0dc6b9 | diverged (previous comparison) |
| feat/approval-lifecycle-acceptance | b8f9d8ced116935d87a4a03e8faf2ec9401446d9 | diverged (previous comparison) |
| feat/approval-lifecycle-reconciled | 8bde9ae756c5a7276f4a893d42a0977270864698 | diverged (previous comparison) |
| feat/audited-staff-provisioning | c950b20d7b7f19ec71fafa6d0a65d52eab3f5e08 | diverged (previous comparison) |
| feat/backend-batch3-artifact-security | e82263de9508cab9d3f9ce48ad21a2886ff4d18d | ancestor (previous comparison) |
| feat/backend-batch3-domain-notices | 87484eb8a15bdef901ec94bea57e93dcb7126b21 | ancestor (previous comparison) |
| feat/backend-batch3-queue-observability | 29a3a5b87e9cdb5877dc05dc27ba80290653ea52 | ancestor (previous comparison) |
| feat/backend-batch3-reporting | 5f36ec1598585297b2435c9fcb8486c968487769 | ancestor (previous comparison) |
| feat/backend-batch3-staff-comments | b6239929101479ba133f29b31e91a313840458c7 | ancestor (previous comparison) |
| feat/backend-batch4-financial-completion | fa8b531d3ff18f1391ac4873c9a4b5537f7a869c | diverged (previous comparison) |
| feat/backend-common-services | 42a71a274b365c0548dc049e85aa483e1d48f2a4 | ancestor (previous comparison) |
| feat/be-21-settlement-engine | 793b9594cbabc6feb0cf54a2315d0af9c4fed2ac | ancestor (previous comparison) |
| feat/be-22-settlement-distribution | 2d45cfa2246958f8f0a0d8e6bfdb47ab784b3adc | ancestor (previous comparison) |
| feat/be-23-background-worker | a9eed8fae78fbc60e36d3472a4828b1ffd05b694 | ancestor (previous comparison) |
| feat/be-24-reporting-api | b8d823f0bd51c604d636d1240234bd9fb9c1b00a | ancestor (previous comparison) |
| feat/be-25-payment-adapters | e240fa900d2ccd295b2d945d3a1f895259a47db9 | ancestor (previous comparison) |
| feat/be-26-migration-management | b8d84315654dacbcf26679331f55f8a07e43260c | ancestor (previous comparison) |
| feat/be-27-dependency-security | f343c77e0d21f3c1c5f5b8e2d45ab3460dc74822 | ancestor (previous comparison) |
| feat/be-28-observability | e88b403558a550791aa46e41c7853d099083982c | ancestor (previous comparison) |
| feat/be-30-financial-reconciliation | 3144ed45bfd1a052649a66dd4076c7408ba586d8 | ancestor (previous comparison) |
| feat/dbr-01-auth | e53cde201ae8225471ebb0b01af5938416049703 | inventory only |
| feat/dbr-02-onboarding | 5a94eb3540c2dae4c38c2374ebbccb4a68942c8b | inventory only |
| feat/dbr-03-listings | 71a1c14c0981f37907e439d702a0222247700012 | inventory only |
| feat/dbr-04-planning | ed06f6c4116e90d47d3490b5c7dab8bfac252fd0 | inventory only |
| feat/dbr-05-approvals | d440b0bab2793fe921144297eb473636c122a762 | inventory only |
| feat/dbr-06-funding | ba56f3a73772a1f03166d96d0216defb179e48b5 | inventory only |
| feat/dbr-07-operations | 458d6aad89310be569523addb1a9b857506cfeba | inventory only |
| feat/dbr-08-expenses | 9cfeebbb15ae79699eb2e19300b70d1ffdcaba78 | inventory only |
| feat/dbr-09-sales | a486e9d10cd51d88172e5c43d022fcb86b63d8bf | inventory only |
| feat/dbr-10-settlement | 91bc45ba46c20ecb6aa8684af8dc842bd26296cd | inventory only |
| feat/dbr-11-wallet | 64a5265d44712a59bedaac1ba22bb51605edc9dc | inventory only |
| feat/dbr-12-services | 6f1c5ba55948240a2655ecdc91a5237226c9295a | inventory only |
| feat/dbr-13-testing | 437b2561d5acf215663ec23c9c93717486a422f3 | inventory only |
| feat/deal-broker-app | 09b65f04ed0b1354b8287e58497e940a9a66803c | inventory only |
| feat/deal-broker-auth | 1dd23887acea8aaf77b9ba57940dcbe77d7aacfd | inventory only |
| feat/deal-broker-common-services | 452e7c390904a803bbe4cfadac21ff40b0ea2c4b | inventory only |
| feat/deal-broker-dashboard-listings | bd490cae6ff85d8d0963c32a6129bab577abf3f5 | inventory only |
| feat/deal-broker-expenses | 485fb1d822b2f063b56b954d96f91ff50ec1c370 | inventory only |
| feat/deal-broker-foundation | 9a8470a4acd748ca668494c0335d5bf6e07ee54d | inventory only |
| feat/deal-broker-funding | ca6718a9c81b2ddd47e15ed96275bbb09e32449d | inventory only |
| feat/deal-broker-listing-review | eae6c73f7c6139e2065762998e8c3de7fcafa7bd | inventory only |
| feat/deal-broker-sales-receipts | 31d8b2b84a525d60f2a935e5b5125bea99b20344 | inventory only |
| feat/deal-broker-settlement | 94bbab4bc69c2f69960f5d2ce6b8ac2f666ac51c | inventory only |
| feat/deal-broker-shipment-execution | 1073c52aee9e3332bd4d5d0f3442fe1cf62b8b71 | inventory only |
| feat/deal-broker-shipment-planning | f96b8b97f40c9e0ebf5a46cc9c2dfdd1c69a40a4 | inventory only |
| feat/deal-broker-testing-release | 7ab606af020e8e3c708607651d0a0f517c23e9ca | inventory only |
| feat/deal-broker-wallet | 4fdb6f65f1564954de46815edbb1c34a8b756167 | inventory only |
| feat/investor-a04-01-portfolio | 3e5cd7183ce2d9c1c12428fbb9c925d22d43f862 | ancestor (previous comparison) |
| feat/investor-a05-equity-history | adef1dc542db84180bf0286ec043afee47d70470 | ancestor (previous comparison) |
| feat/investor-a06-communications-statements | 2dc7e830cf623ddcd35364a5ebf22bca9cdd5193 | diverged (previous comparison) |
| feat/investor-accelerated-a02 | 7eb38a1bde153a7cb8e3873af2dd17f757944358 | inventory only |
| feat/investor-accelerated-a03 | 243c07335bb103b6d9ae4dd965c49d25ce5bde61 | ahead (previous comparison; head refresh needed) |
| feat/investor-account-activity | b46f27157dbfd9e37a19a3b559b141ec00f0e696 | inventory only |
| feat/investor-app-scaffold | bafda24ea0c5cd49ff5178496cd3678a95268a8b | inventory only |
| feat/investor-authentication-completion | 4ee5e8b1b4477ecc8c45e6504376b3ea394826c8 | inventory only |
| feat/investor-bank-accounts | 3235193fefc1d04d6ceff13dcaf609c6fb1fe61b | inventory only |
| feat/investor-batch1-core | e60ade6dee1f21947652a942f2cbde14b0352764 | inventory only |
| feat/investor-bloc-foundation | ac3b23d7266c9dedbac9b9a97b31ac21205c7046 | inventory only |
| feat/investor-continuation-reconciliation | 123a10a3597ed1dc9864354073323cb7302f8b7d | ahead (previous comparison; head refresh needed) |
| feat/investor-holding-lifecycle | d1efc842d71a4c7248cefd36c19022323485ddaa | inventory only |
| feat/investor-holding-status-summary | dd3f7fefdcd4efcf01c45174df224fd636f2325b | inventory only |
| feat/investor-inbox-refresh | fb7635a83458be3a2b7d71c388b6917c76b033fc | inventory only |
| feat/investor-kyc-completion | 6672b7738d87c50f8d5384025992d5ddb1a7900f | inventory only |
| feat/investor-models-widgets | 63bc88795c633f8d325cfd639a5dfa5ef8fa3a95 | inventory only |
| feat/investor-opportunities-completion | f576b87a73efa852518369356bec9a404b4681e1 | inventory only |
| feat/investor-payment-integration | e07f567c10c1be6e0d83647436beb2987d038dea | inventory only |
| feat/investor-recent-wallet-activity | 83b482d6112de6e39d08cb9cc9ee6c476a47d8db | inventory only |
| feat/investor-release-foundation | 729714683b506c8c16a9befe620468f7976023a8 | inventory only |
| feat/investor-settlement-completion | 0a874cbc10f07ccabd936c9a5ff9334fdbe170e3 | ancestor (previous comparison) |
| feat/investor-shipment-collection | ea137a4c6ef6c71603a327c741c7df78d645e2ec | inventory only |
| feat/investor-shipment-schedule | cc06cdb298d1ae4c0d2b1a977d917728d5a883bc | inventory only |
| feat/investor-wallet-period-balances | c1b993122b5ceb6a34e3ce18185b299341c245f9 | inventory only |
| feat/listing-return-lifecycle | c1e650e63015b0ec9c335eb413686bfe93971e4b | diverged (previous comparison) |
| feat/manual-bank-accounts | 410485d3ff45353c78e0dd4183276fa5873dcc01 | ancestor (previous comparison) |
| feat/registration-lifecycle | c8f4992e340bcfaeea7c0a6e62126cc05c896472 | diverged (previous comparison) |
| feat/secure-listing-evidence | e4d2dd9d633f2c9ffaa581592f70917859615c5c | diverged (previous comparison) |
| feat/shareholder-review-controls | 083f7ac5864144eace09c52ba65e6986dd8945a4 | diverged (previous comparison) |
| feat/shareholder-waiver-funding | c1bd6370e96933169d84d1aa88a72a1206c89c04 | ancestor (previous comparison) |
| fix/admin-engineering-closure | 5e9b6a8cc46391f79920cf01c20005c84e7c8de7 | ancestor (previous comparison) |
| fix/admin-payout-claim | 76d95f7ec0cc34ff299847d6b902f32a5fd2379c | ancestor (previous comparison) |
| fix/admin-staging-readiness | c1b931efb351a57d4f4debcb94bb5a071b86d506 | ancestor (previous comparison) |
| fix/browser-playwright-apt | 375bad5cd4f23fef0280a8a839679be987a5353f | diverged (previous comparison) |
| fix/ci-playwright-apt-feed | 5e9b866c462651a9d8f177782be80c37f35a6916 | diverged (previous comparison) |
| fix/investor-discovery-search | fe8e3b213f91bcbda8e57f8a4a5d3f58f629c09a | inventory only |
| fix/issue-136-manual-bank | bc205cd87860581fe0cf8b9f97c227e81b62dc9c | ancestor (previous comparison) |
| fix/review-01-db-errors | 01322bf298541458a2eeb01917febce819cb585b | ancestor (previous comparison) |
| fix/review-02-client-errors | ad7da95e6a98c22e2e6e91f2ddd3274eb81ef6fc | ancestor (previous comparison) |
| fix/review-03-rate-limit | f378cfa9a2c71aa8af3082b1eb19ce5eea77858a | ancestor (previous comparison) |
| fix/review-04-definer-search-path | 7a7969006722ce73b4ad6e329d69c6df4991c59f | ancestor (previous comparison) |
| fix/review-05-evidence-errors | 78f481ee1ed0093c5778a08070a50246f5a50b2f | ancestor (previous comparison) |
| fix/review-06-expense-evidence | 23f43890532e69a6053b6a510f867e730bc7d441 | ancestor (previous comparison) |
| fix/runtime-db-tls-security | fcaed1125f89318fa4ff091e1d0e668a9ed27f2a | diverged (previous comparison) |
| fix/staging-security-task-01 | 13f32be4df1aa8b001d5299d4b74d4123567852b | diverged (previous comparison) |
| integration/admin-release-acceptance | 2f4ad8c5e6cfed04e94585f4555bf6bc4862b938 | diverged (previous comparison) |
| integration/backend | baf45280f4876a8350213e52e4eb46896475e995 | ancestor (previous comparison) |
| integration/backend-batch1 | ed9a1c4fea3919b4d66ad3019519f66256bcda0a | ancestor (previous comparison) |
| integration/backend-batch2 | ee95bd1824b2b8acb33c9f557bcde5f3a4ba7ff2 | ancestor (previous comparison) |
| integration/deal-broker-batch2 | 131f2e29e7130c5ec5e7c478fb22c56e3694172b | inventory only |
| integration/deal-broker-batch3 | 6deec749266d0f1b4d0655d39c98513b32de4cb8 | inventory only |
| integration/deal-broker-batch4 | da0dd1d4d5b51181a695cb6de6f64f72cca3bfb0 | diverged (previous comparison) |
| integration/deal-broker-consolidated | 3b03d2051f33ce6f32a3897b23edbc8cc9e6a0b5 | inventory only |
| integration/investor-a01-a11 | 0c70666afea61922875132df81073b0aabc1ad67 | inventory only |
| integration/investor-reconciliation | 19ed1f9675996129abdfd98056366270253af369 | inventory only |
| integration/pr58-pr79-batch1 | 54c5f7cc0e58be57a043ee983e651ef1393aa371 | inventory only |
| main | 67b95b1614e17571d1515af1156a52a76ef47afa | baseline |
| prototype/mockui-v4 | a0cc08a8ea001f4e1d54bedb2c4dcb88e56c0424 | inventory only |
| test/admin-group01-browser-regressions | 392d7339b92028850ec13e2a410fd57291fb140a | inventory only |
| test/auth-session-security | 94765f577c0acb4c73a6aa686a06c1f624d52ede | diverged (previous comparison) |
| test/clamav-evidence-security | d46251522e444fa0e23d9aa0af0dfdb9865b87f8 | diverged (previous comparison) |
| test/staging-security-acceptance | c8a78d927384440e3b7a837e1bc4d9da2e2698fa | diverged (previous comparison) |

## Remaining audit

Compare inventory-only branches in bounded batches; verify divergent source/test differences, exact current PR heads and actual CI jobs, every historical backend subtask. Preserve original IDs, historical evidence, policies, original branches, migration identities, browser acceptance and staging UAT. No implementation changes, merge, deployment, live migration, activation or unnecessary CI reruns.