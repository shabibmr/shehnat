# Backend migration and shared-write reservation ledger

Coordinator: B01. Only B01 may update this file after initial creation. No migration IDs are assigned by this planning commit.

## Known active reservations (refresh before allocation)

| PR | Migration IDs | Status |
|---|---|---|
| #124 | 149, 150, 170 | Active at inspection |
| #121 | 184, 185 | Active at inspection |
| #131 | 198–210 | Merged immutable; not allocatable |

Earlier history and other retained branches are not independently exhausted. Deployed inventory is not verified. Before any new SQL, confirm accepted main, current open PRs, all retained branch paths, operator-provided applied names/checksums/order and dependency order. If unavailable, keep request pending, do not allocate. Do not infer free numbers from gaps.

## Requests and leases

| Request | Stream | PR/branch | Exact new migration path/ID | Exact SQL signatures and affected tables/triggers | Dependencies | Baseline | Status |
|---|---|---|---|---|---|---|---|
| None | — | — | — | — | — | — | No allocation |

| Shared path/signature | Owner / active lease | Status |
|---|---|---|
| app.ts, shared API artifacts, CI, test harness, master tracker | B01; #121/#132/#142/#143 active overlap | Locked pending coordination |
| db.ts | B01; #121/#124 active overlap | Locked |
| expenses.ts, shipment-execution.ts, step-operations.ts and expense evidence | #124 | Locked |
| listings.ts and configuration contracts | #121 | Locked |
| restricted-treasury.test.mjs and 014_treasury_execution_smoke.sql | #122 | Locked |
| restricted-waiver.test.mjs and native policy scripts | #139 | Locked |
| Shared ledger posting, bank claim and global locking primitives | B01 coordination with domain owners | Locked |

Each request must record exact file paths, SQL signature (including arg types), dependent objects and consumers, actor/permissions and test impact. B01 grants one exclusive writer at a time using a reviewed commit to this ledger; release only after integration or explicit cancellation. Revalidate on head changes. Existing PR owners are not displaced by this plan. Unlisted files/signatures default to locked. No live migrations, renumbering merged/applied identities or financial activation.

## B01 coordination decision — 2026-12-14, first reviewed lease set

Accepted source baseline: `a9b768bd3acb35f2553dc9e1a5be38d0cefd53eb`. Reviewed planning baseline: `64440d27c6225617c1b2d2457e4f400132d408c4`; current #147 head `dc123604959fc50a2cacac37933fe82c21689b1f` is 29 ahead / 0 behind and its cumulative diff is only 15 planning/tracker files. Original planning ledger blob `036004ff3938e031f96cfff7deb0cc5fb9d5a593` had no grants. This B01 branch starts from accepted main, imports only B01.md and this ledger, and does not inherit A05's unaccepted work. The original ledger text above is historical; the decisions below supersede its "None" row for exact source/test leases only.

B01 coordinator review performed under owner instruction to grant non-overlapping leases. This is the published working reservation record on integration/backend-b01-acceptance, not merged main, not independent PR review or engineering acceptance. Each granted path has one writer; before editing, revalidate latest main, all active PR changed-file lists, this ledger head and current workstream head. Leases remain active until integration or explicit cancellation by B01, with no silent transfer. New conflicts fail closed and require B01 reconciliation. File ownership does not approve API shape, financial policy, migration, SQL DDL, live data changes or merge. Shared paths remain locked. No direct role grants or relaxed authorization.

### Active ownership evidence

Refreshed 17 active PRs and all their changed-file lists: #151 (1), #150 (1), #149 (4), #148 (1), #147 (15), #146 (2), #144 (20), #143 (2), #142 (2), #139 (36), #135 (44), #132 (4), #126 (1), #124 (38), #122 (25), #121 (50), #118 (46). Counts are file counts, not completed tasks. #149 is the only A01–A04 PR with domain source changes at inspection (three A02 modules). #147 has no domain source delta at this HEAD. Existing #121/#124 db.ts overlap and #142/#143 admin integration workflow overlap remain unresolved; #139 owns restricted-waiver.test.mjs and native scripts; #132 native workflows; #122 restricted Treasury test and 014 smoke. No granted path overlaps these changed paths; #149's three own changed paths remain exclusively with #149. No A06–A10 dedicated branch/PR found in the complete 171-name pre-B01 branch listing; no speculative grants to them. A05 is #147, not another A05 branch. All A01–A10 ownership definitions remain in planning master.

### Granted exclusive paths (34)

| Exact repository path | Sole writer | Inspected workstream HEAD | State | Scope note |
|---|---|---|---|---|
| `production/backend/src/auth.ts` | A01 #148 | 860e44186c7bda25963922ebb789da90600b0091 | Granted — source/test only | Existing exact path |
| `production/backend/src/kyc-routes.ts` | A01 #148 | 860e44186c7bda25963922ebb789da90600b0091 | Granted — source/test only | Existing exact path |
| `production/backend/src/kyc-admin.ts` | A01 #148 | 860e44186c7bda25963922ebb789da90600b0091 | Granted — source/test only | Existing exact path |
| `production/backend/src/manager.ts` | A01 #148 | 860e44186c7bda25963922ebb789da90600b0091 | Granted — source/test only | Existing exact path |
| `production/backend/src/admin-iam.ts` | A01 #148 | 860e44186c7bda25963922ebb789da90600b0091 | Granted — source/test only | Existing exact path |
| `production/backend/src/admin-deal-brokers.ts` | A01 #148 | 860e44186c7bda25963922ebb789da90600b0091 | Granted — source/test only | Existing exact path |
| `production/backend/tests/auth-session.test.mjs` | A01 #148 | 860e44186c7bda25963922ebb789da90600b0091 | Granted — source/test only | Existing exact path |
| `production/backend/tests/kyc-admin.test.mjs` | A01 #148 | 860e44186c7bda25963922ebb789da90600b0091 | Granted — source/test only | Existing exact path |
| `production/backend/tests/staff-iam.test.mjs` | A01 #148 | 860e44186c7bda25963922ebb789da90600b0091 | Granted — source/test only | Existing exact path |
| `production/backend/tests/staff-mfa.test.mjs` | A01 #148 | 860e44186c7bda25963922ebb789da90600b0091 | Granted — source/test only | Existing exact path |
| `production/backend/tests/scanner-security.test.mjs` | A01 #148 | 860e44186c7bda25963922ebb789da90600b0091 | Granted — source/test only | Existing exact path |
| `production/backend/src/legal-consent.ts` | A02 #149 | 4cc9f44dcaeff31978d80907e400bb9c1ec7bd2b | Granted — source/test only | Existing exact path |
| `production/backend/src/application-comments.ts` | A02 #149 | 4cc9f44dcaeff31978d80907e400bb9c1ec7bd2b | Granted — source/test only | Existing exact path |
| `production/backend/src/staff-application-comments.ts` | A02 #149 | 4cc9f44dcaeff31978d80907e400bb9c1ec7bd2b | Granted — source/test only | Existing exact path |
| `production/backend/tests/legal-consent-receipt.test.mjs` | A02 #149 | 4cc9f44dcaeff31978d80907e400bb9c1ec7bd2b | Granted — source/test only | Existing exact path |
| `production/backend/tests/application-comment-page.test.mjs` | A02 #149 | 4cc9f44dcaeff31978d80907e400bb9c1ec7bd2b | Granted — source/test only | Existing exact path |
| `production/backend/tests/staff-comment-page.test.mjs` | A02 #149 | 4cc9f44dcaeff31978d80907e400bb9c1ec7bd2b | Granted — source/test only | Existing exact path |
| `production/backend/tests/restricted-staff-comments.test.mjs` | A02 #149 | 4cc9f44dcaeff31978d80907e400bb9c1ec7bd2b | Granted — source/test only | Existing exact path |
| `production/backend/src/wallet.ts` | A03 #150 | 2fd9126553db53dfe4476c216c0cc3be20cd5ce3 | Granted — source/test only | Existing exact path |
| `production/backend/src/bank-accounts.ts` | A03 #150 | 2fd9126553db53dfe4476c216c0cc3be20cd5ce3 | Granted — source/test only | Existing exact path |
| `production/backend/src/manual-topups.ts` | A03 #150 | 2fd9126553db53dfe4476c216c0cc3be20cd5ce3 | Granted — source/test only | Existing exact path |
| `production/backend/src/manual-payouts.ts` | A03 #150 | 2fd9126553db53dfe4476c216c0cc3be20cd5ce3 | Granted — source/test only | Existing exact path |
| `production/backend/tests/bank-accounts.test.mjs` | A03 #150 | 2fd9126553db53dfe4476c216c0cc3be20cd5ce3 | Granted — source/test only | Existing exact path |
| `production/backend/tests/manual-bank-acceptance.test.mjs` | A03 #150 | 2fd9126553db53dfe4476c216c0cc3be20cd5ce3 | Granted — source/test only | Existing exact path |
| `production/backend/tests/manual-payouts.test.mjs` | A03 #150 | 2fd9126553db53dfe4476c216c0cc3be20cd5ce3 | Granted — source/test only | Existing exact path |
| `production/backend/src/financial-lifecycle-reconciliation.ts` | A03 #150 | 2fd9126553db53dfe4476c216c0cc3be20cd5ce3 | Granted — source/test only | Existing exact path |
| `production/backend/tests/payment-reconciliation-contract.test.mjs` | A03 #150 | 2fd9126553db53dfe4476c216c0cc3be20cd5ce3 | Granted — source/test only | Existing exact path |
| `database/tests/070_investor_withdrawal_review_smoke.sql` | A03 #150 | 2fd9126553db53dfe4476c216c0cc3be20cd5ce3 | Granted — source/test only | Existing exact path |
| `production/backend/src/investor-read.ts` | A04 #151 | b91d9162ca3ebb57eaa38576e0a6732f13e9758f | Granted — source/test only | Existing exact path |
| `production/backend/tests/investor-read.postgres.test.mjs` | A04 #151 | b91d9162ca3ebb57eaa38576e0a6732f13e9758f | Granted — source/test only | Existing exact path |
| `production/backend/tests/a04-investor-posted-returns.test.mjs` | A04 #151 | b91d9162ca3ebb57eaa38576e0a6732f13e9758f | Granted — source/test only | New dedicated file; no shared harness edit |
| `production/backend/tests/settlement-v11-general-financial-approval.test.mjs` | A05 #147 | dc123604959fc50a2cacac37933fe82c21689b1f | Granted — source/test only | Existing exact path |
| `production/backend/src/financial-command-outcome-routes.ts` | A05 #147 | dc123604959fc50a2cacac37933fe82c21689b1f | Granted — source/test only | Existing exact path |
| `production/backend/tests/restricted-financial-command-outcomes.test.mjs` | A05 #147 | dc123604959fc50a2cacac37933fe82c21689b1f | Granted — source/test only | Existing exact path |

### Scope limits, request evidence and consumers

- **A01 #148** — IBD-27; existing actor/eligibility/assignment and restricted runtime; no shared config, scanner infrastructure, new KYC policy, role widening or SQL migration. Request comment 7688411093.
- **A02 #149** — IBD-28; legal/comment owner-local source and regression only; preserve actor/assignment/revision, receipts, transactional outbox, role and policy boundaries. Existing changed files recognized as reserved from this checkpoint, not retroactive engineering acceptance. Request comment 7688420405.
- **A03 #150** — IBD-22/IBD-M1–M3, BE-30-R2. Assign sole editor of financial-lifecycle-reconciliation.ts and payment-reconciliation-contract.test.mjs to A03 for manual topup/claim identity and exact USD legs only. No change to Treasury, settlement, proceeds, refund or other domain diagnostic semantics, pagination or partial coverage; A05/A07 may request handoff, not concurrent writes. Operator diagnostic stays read-only; no new runtime grants. Wallet refusal semantics require A01/A05 and app consumer agreement; absence remains unresolved. Request comment 7688402267.
- **A04 #151** — P0 IBD-10/12, then IBD-11/20/26 within owned read scope; new unique test path absent on main and covered by existing tests/*.test.mjs glob. Own active-customer contribution only; receipt-bound zero distribution and journal-backed history, full-account exact cents and snapshot. No direct grants, estimated fee, invented date, cross-party rows or draft entitlement. Shared response declaration or new route contract requires B01/consumer agreement. A05 retains exclusive producer fixture; use separate A04 test file or request producer handoff. Request comment 7688393068.
- **A05 #147** — Ordinary producer regression and read-only command outcome work. Sole editor of existing settlement fixture (A04 request for same file denied; separate consumer test granted). Preserve real positive/loss/zero posting, receipt, journal, audit/outbox, replay, gate defaults. Staff settlement outcome contract changes conditional on A01 authorization and B01 consumer/generated schema agreement; no new execution behavior. No SQL until allocation. Request comment 7688456241.

Requests #147 comments 7688388329 and 7688393068 are duplicate A04 scope; processed together. #148 request comment 7688411093 and #149 comment 7688420405 are on their own PRs; #147 comments 7688402267 and 7688456241 are A03/A05. No user/role changes, deploy, live migration or financial execution allowed by these grants.

### Exact SQL signature ownership reservations — no SQL write or migration allocation

| Exact signature | Sole proposed future editor | Evidence / restriction |
|---|---|---|
| public.investor_posted_returns_page(uuid,integer,integer) | A04 #151 — exclusive intent reserved | 143_investor_core_read_models.sql blob 23806ccac834af9b310c755b3d6e06d869638ec2; shehnat_api_trade EXECUTE. Read settlements, settlement_allocations, contributions and settlement_v11_execution_receipts; preserve own actor scope, approved version, receipt and exact journal identity. Null journal only genuine receipt-backed zero_distribution. No DDL or migration yet. |
| public.staff_financial_command_outcome(uuid,text,text,text,uuid,jsonb) | A05 #147 — exclusive intent reserved | 199_financial_command_outcome_discovery.sql blob 4bf8a7003a34716914fcb40dce25afd0d0b610a1; shehnat_api_trade EXECUTE. Existing sales/overrun unchanged; settlement outcome requires approved current Treasury staff authorization, original executor and exact diagnostic/candidate/plan identity. No DDL or migration yet. |

A01 requests for iam_register_customer, iam_create_draft_application, kyc_submit_identity, kyc_submit_complete, kyc_read_own_application, kyc_decide_identity, kyc_record_check, kyc_recover_own_evidence remain pending typed signature/ACL/dependent graph/policy review; no other stream may edit them. A02 legal publication/admin and comment signatures from #149 remain pending equivalent review and A01/A05/A06 contract handoff. A03 investor_withdrawal_outcome(uuid,uuid,integer,bigint,text), investor_withdrawal_reviewed(uuid,uuid,integer,bigint,text), withdrawal_request(uuid,uuid,bigint,text), manual_topup and bank claim SQL requests remain pending; shared claims/ledger primitives are B01 coordination only. No wildcard grants. A05/A04 correction/recovery/fee attribution needs agreed semantic contract; do not infer own fee from listing fee or fold later recovery into original settlement receipt. No SQL writes on the basis of intent reservations.

### Migration inventory disposition — zero new IDs allocated

- Active #124: 149_shipment_step_evidence_and_assignees.sql, 150_shipment_expense_evidence.sql, 170_shipment_operations_read_reconciliation.sql. Active #121: 184_configuration_rule_proposals.sql, 185_configuration_template_drafts.sql. Other 15 inspected open PRs add no migration paths. Retain main 198–210 and 143 byte-identical, plus all historical identities; old 171–183 aliases remain historical, not free numbers.
- Current pre-B01 branch inventory: 171 names (100 + 71, terminal empty page), including main. Historical #146 doc `docs/production/BACKEND-RECONCILIATION-20261214.md` blob 48b506d99a14f0ecde5f07f5f824cf131cfa8a8d at 03756ebd3796c13677a782ad9fa73bb449173e36 covered 165 names, 84 comparisons (52 ancestral, 30 divergent, 2 earlier ahead), 80 inventory only and one baseline; nine legacy equivalence checks. Historical Investor manifest at main describes 117 branch heads and 116 merged SQL files at older ab0c1e1dac05f14e84365b8d284edb6b4ee465ca. Neither is a fresh exhaustive per-head migration path/blob/order inventory. Reconcile all retained branch heads and divergent migration paths before allocating any number.
- Operator documentary evidence recovered: `production/admin/docs/GROUP-02-MIGRATION-HISTORY.json` blob 54cf8e84b92b6cb4a4bca83680c729396400ef7e, observed 2026-12-12 19:30:38 UTC, PostgreSQL 17.12, repo baseline f8440d2727b7d5c5c91d07f505cf2d33914dc37e. 51 receipt records: 39 exact numbered receipts 001–039, 1 bootstrap mismatch (000_uuidv7_compat.sql vs shehnat_staging_pg17_bootstrap), 11 other operator/seed receipts. 76 unmatched repo files after 039 at original baseline; follow-up 118 files with 78 unmatched and live_receipts_requeried=false. Planner expected to reject out-of-order bootstrap. No live receipt requery or present operator verification in this B01 iteration. Existing database/migration_history_evidence.py is offline documentary comparison, not schema verification or bootstrap authorization.
- Thus additive ID/path for A04 and A05 remains PENDING, as do all other migration requests. Require fresh read-only operator-provided ordered names/checksums/evidence, reconcile bootstrap mismatch and all retained paths, verify accepted main + active heads + dependency ordering, then explicitly reserve unique full filename and exact signatures. No guessing gaps, renumbering, altering old migrations or live migrations. B03/A09 coordinate operator evidence; A10 completes retained comparison. Source/test work may proceed without a migration only where the existing accepted contracts support it. Do not claim migration-dependent completion.
