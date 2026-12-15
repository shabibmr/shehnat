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

HEAD column refreshed 2026-12-14 after tracker files were renamed to the current workstream numbers (A01.md, A02.md, A04.md and A05.md now match their IDs). This is a commit reference update, not a new source review; leases are unchanged. A02 also moved for its own test commit `6c1aae0b`. Commit IDs in the dated narrative below remain as recorded at the time.

| Exact repository path | Sole writer | Inspected workstream HEAD | State | Scope note |
|---|---|---|---|---|
| `production/backend/src/auth.ts` | A01 #148 | 6c1d6758cdaa493305cff27eca3580e5ce9eb309 | Granted — source/test only | Existing exact path |
| `production/backend/src/kyc-routes.ts` | A01 #148 | 6c1d6758cdaa493305cff27eca3580e5ce9eb309 | Granted — source/test only | Existing exact path |
| `production/backend/src/kyc-admin.ts` | A01 #148 | 6c1d6758cdaa493305cff27eca3580e5ce9eb309 | Granted — source/test only | Existing exact path |
| `production/backend/src/manager.ts` | A01 #148 | 6c1d6758cdaa493305cff27eca3580e5ce9eb309 | Granted — source/test only | Existing exact path |
| `production/backend/src/admin-iam.ts` | A01 #148 | 6c1d6758cdaa493305cff27eca3580e5ce9eb309 | Granted — source/test only | Existing exact path |
| `production/backend/src/admin-deal-brokers.ts` | A01 #148 | 6c1d6758cdaa493305cff27eca3580e5ce9eb309 | Granted — source/test only | Existing exact path |
| `production/backend/tests/auth-session.test.mjs` | A01 #148 | 6c1d6758cdaa493305cff27eca3580e5ce9eb309 | Granted — source/test only | Existing exact path |
| `production/backend/tests/kyc-admin.test.mjs` | A01 #148 | 6c1d6758cdaa493305cff27eca3580e5ce9eb309 | Granted — source/test only | Existing exact path |
| `production/backend/tests/staff-iam.test.mjs` | A01 #148 | 6c1d6758cdaa493305cff27eca3580e5ce9eb309 | Granted — source/test only | Existing exact path |
| `production/backend/tests/staff-mfa.test.mjs` | A01 #148 | 6c1d6758cdaa493305cff27eca3580e5ce9eb309 | Granted — source/test only | Existing exact path |
| `production/backend/tests/scanner-security.test.mjs` | A01 #148 | 6c1d6758cdaa493305cff27eca3580e5ce9eb309 | Granted — source/test only | Existing exact path |
| `production/backend/src/legal-consent.ts` | A02 #149 | acd2aafcef0f158cc250e433117de908820eb823 | Granted — source/test only | Existing exact path |
| `production/backend/src/application-comments.ts` | A02 #149 | acd2aafcef0f158cc250e433117de908820eb823 | Granted — source/test only | Existing exact path |
| `production/backend/src/staff-application-comments.ts` | A02 #149 | acd2aafcef0f158cc250e433117de908820eb823 | Granted — source/test only | Existing exact path |
| `production/backend/tests/legal-consent-receipt.test.mjs` | A02 #149 | acd2aafcef0f158cc250e433117de908820eb823 | Granted — source/test only | Existing exact path |
| `production/backend/tests/application-comment-page.test.mjs` | A02 #149 | acd2aafcef0f158cc250e433117de908820eb823 | Granted — source/test only | Existing exact path |
| `production/backend/tests/staff-comment-page.test.mjs` | A02 #149 | acd2aafcef0f158cc250e433117de908820eb823 | Granted — source/test only | Existing exact path |
| `production/backend/tests/restricted-staff-comments.test.mjs` | A02 #149 | acd2aafcef0f158cc250e433117de908820eb823 | Granted — source/test only | Existing exact path |
| `production/backend/src/wallet.ts` | A03 #150 | d8280e3498dac71a789e0ad8ba21c7aeda9aacfa | Granted — source/test only | Existing exact path |
| `production/backend/src/bank-accounts.ts` | A03 #150 | d8280e3498dac71a789e0ad8ba21c7aeda9aacfa | Granted — source/test only | Existing exact path |
| `production/backend/src/manual-topups.ts` | A03 #150 | d8280e3498dac71a789e0ad8ba21c7aeda9aacfa | Granted — source/test only | Existing exact path |
| `production/backend/src/manual-payouts.ts` | A03 #150 | d8280e3498dac71a789e0ad8ba21c7aeda9aacfa | Granted — source/test only | Existing exact path |
| `production/backend/tests/bank-accounts.test.mjs` | A03 #150 | d8280e3498dac71a789e0ad8ba21c7aeda9aacfa | Granted — source/test only | Existing exact path |
| `production/backend/tests/manual-bank-acceptance.test.mjs` | A03 #150 | d8280e3498dac71a789e0ad8ba21c7aeda9aacfa | Granted — source/test only | Existing exact path |
| `production/backend/tests/manual-payouts.test.mjs` | A03 #150 | d8280e3498dac71a789e0ad8ba21c7aeda9aacfa | Granted — source/test only | Existing exact path |
| `production/backend/src/financial-lifecycle-reconciliation.ts` | A03 #150 | d8280e3498dac71a789e0ad8ba21c7aeda9aacfa | Granted — source/test only | Existing exact path |
| `production/backend/tests/payment-reconciliation-contract.test.mjs` | A03 #150 | d8280e3498dac71a789e0ad8ba21c7aeda9aacfa | Granted — source/test only | Existing exact path |
| `database/tests/070_investor_withdrawal_review_smoke.sql` | A03 #150 | d8280e3498dac71a789e0ad8ba21c7aeda9aacfa | Granted — source/test only | Existing exact path |
| `production/backend/src/investor-read.ts` | A04 #151 | aca86c8878ea15c3d43e697e9374405d440a65a5 | Granted — source/test only | Existing exact path |
| `production/backend/tests/investor-read.postgres.test.mjs` | A04 #151 | aca86c8878ea15c3d43e697e9374405d440a65a5 | Granted — source/test only | Existing exact path |
| `production/backend/tests/a04-investor-posted-returns.test.mjs` | A04 #151 | aca86c8878ea15c3d43e697e9374405d440a65a5 | Granted — source/test only | New dedicated file; no shared harness edit |
| `production/backend/tests/settlement-v11-general-financial-approval.test.mjs` | A05 #147 | 2b64eb54f13057ed14e0b43aee27a3326ab7549c | Granted — source/test only | Existing exact path |
| `production/backend/src/financial-command-outcome-routes.ts` | A05 #147 | 2b64eb54f13057ed14e0b43aee27a3326ab7549c | Granted — source/test only | Existing exact path |
| `production/backend/tests/restricted-financial-command-outcomes.test.mjs` | A05 #147 | 2b64eb54f13057ed14e0b43aee27a3326ab7549c | Granted — source/test only | Existing exact path |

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


## B01 second reviewed lease set — 2026-12-14

Accepted main `a9b768bd3acb35f2553dc9e1a5be38d0cefd53eb`, previous B01 `0b7bb40e54f181b0af87d27a6c2ea75505ec486b`, #147 `dc123604959fc50a2cacac37933fe82c21689b1f`. Rechecked 18 active PR file inventories (#118, #121, #122, #124, #126, #132, #135, #139, #142, #143, #144, #146, #147, #148, #149, #150, #151, #152). #149 now has eight changed files including all four leased tests. Prior 34 leases preserved. The following existing paths were fetched on accepted main and checked against active write sets; no overlap found. Supersedes prior activation wait for A06–A10. Before first write, revalidate latest main, all active PRs, B01 ledger and branch head; create/reuse designated branch from accepted main, import only respective legacy tracker. A06–A10 branches/PRs not yet verified active. Working reservations only, not independent acceptance.

| Exact path | Sole owner / designated branch | Main blob |
|---|---|---|
| `production/backend/src/notifications.ts` | A06 / `feat/backend-a06-notifications` | `e97aa43cef41415344c8196967bd133479dc0c60` |
| `production/backend/src/admin-audit-inbox.ts` | A06 / `feat/backend-a06-notifications` | `00de04c174dd7d0ddff1194ad439b708b026ada6` |
| `production/backend/src/treasury-export-jobs.ts` | A07 / `feat/backend-a07-reporting` | `b82fdc4bd7c29d84f457a43047b15e3b1d25e340` |
| `production/backend/src/operational-activity-reports.ts` | A07 / `feat/backend-a07-reporting` | `a3df22af02f55ec193728b286f1cc5d348cbb809` |
| `production/backend/src/financial-activity-report.ts` | A07 / `feat/backend-a07-reporting` | `90fbaf930a9bfce1337822b18c25a45ded2de186` |
| `production/backend/src/listing-activity-report.ts` | A07 / `feat/backend-a07-reporting` | `381ba668c220d89072246a02d57bcf19a7e6f08f` |
| `production/backend/src/financial-reporting.ts` | A07 / `feat/backend-a07-reporting` | `b983c3d74afd45725ac1b3f10e2f39c5acdb20ef` |
| `production/backend/src/domain-reporting.ts` | A07 / `feat/backend-a07-reporting` | `b1fd65efdbc928765e4d9a53831e8d11d5c3d7f2` |
| `production/backend/src/management-reporting.ts` | A07 / `feat/backend-a07-reporting` | `c5bc657463cce9c9db43e048f1fca82c79aef42a` |
| `production/backend/src/amendments.ts` | A08 / `feat/backend-a02-incidents` | `5e97658bc93f15c8379b163c7200840dd9d644f0` |
| `production/backend/src/listing-review.ts` | A08 / `feat/backend-a02-incidents` | `0f67dffaec6bd350247d60804044a55d3c08201c` |
| `production/backend/src/readiness-probe.ts` | A09 / `feat/backend-a08-infrastructure` | `0491a288f6fd1923efb4fe5e33c404341e64f077` |
| `production/backend/src/request-telemetry.ts` | A09 / `feat/backend-a08-infrastructure` | `b2c5d5f9c8bd14696bd99c0bc592f77636217830` |
| `database/tests/071_investor_inbox_smoke.sql` | A06 / `feat/backend-a06-notifications` | `b07d9fd8cd207d2a10f9ffbf863e16adc931598c` |
| `database/tests/080_financial_broker_reporting_smoke.sql` | A07 / `feat/backend-a07-reporting` | `7a0b01f43bb52951dc5905d9c4267a67851acc46` |
| `production/backend/tests/restricted-amendments.test.mjs` | A08 / `feat/backend-a02-incidents` | `38ed2e0956930ca1f907988bd7d9d3714ea0f76f` |
| `production/backend/workstreams/A10-RETAINED-EVIDENCE.md` | A10 / `feat/backend-a10-reconciliation` | New evidence only; absent on main and active PR lists |

A06: notification/audit projections, producer code stays domain-owned. A07: report/export projections and existing tests, no invented totals or direct ledger writes. A08: amendment/listing-review, separate regression; listings.ts (#121), shipment-execution.ts, expenses.ts, db.ts and structural smoke (#124) remain locked; A05 owns monetary effects. A09: readiness/telemetry only; shared configuration, CI, deployment, secrets and live probes not authorized. A10: per-head migration path/blob/order and semantic audit in dedicated evidence path; coordinate #146 without editing it. A09/A10 no financial SQL. B01 owns master/ledger and shared artifacts. No wildcard leases; new test paths require exact reservation.

### Additional SQL signature intent reservations (10; no DDL)

| Owner | Exact signature | Definition migration | Dependency/ACL restriction |
|---|---|---|---|
| A01 #148 | `public.iam_register_customer(text,text,text,text,text)` | 020/036 | users, parties, user_roles, audit_logs; onboarding; B01 app.ts handoff |
| A02 #149 | `public.read_effective_legal_document(text,text)` | 132 | legal_documents; onboarding; A01/A05 consumers |
| A02 #149 | `public.accept_effective_legal_document(uuid,uuid,text,text,text)` | 132 | legal_documents, user_consents, idempotency_keys, users, audit_logs; onboarding; receipt/revision/actor |
| A03 #150 | `public.investor_withdrawal_outcome(uuid,uuid,integer,bigint,text)` | 190 | withdrawals, parties, users; trade; own read only, no hold release/retry |
| A06 | `public.investor_inbox(uuid,uuid,boolean)` | 071 | notifications, users, parties; trade; own recipient |
| A06 | `public.investor_notification_read(uuid,uuid)` | 071 | notifications, users, parties; trade; own recipient/read acknowledgement |
| A07 | `public.staff_treasury_overview(uuid)` | 116 | ledger_balances, funding_requests, contributions; trade; Treasury permission |
| A07 | `public.staff_financial_overview(uuid)` | 116 | ledger_balances, withdrawals; trade; scoped read, not reconciliation certification |
| A07 | `public.own_broker_overview(uuid)` | 116 | users, parties, roles, restrictions, listings, shipment_progress; trade; own Broker |
| A08 | `public.amendment_read(uuid,uuid,integer)` | 065 | amendment, plan and change history; existing actor scope; A04/A05 consumers; #124 stays locked |

Definition/ACL evidence: 020 blob 2572a6a5d7a735a89df2ec14999195aabb3bdd41; 036 blob 653352f6931f78450415641392187101759d2769; 132 blob 569d72470976a5ae2cd4d49b741fa24c92fe56f4; 190 blob 0fc54910a87dd03b11d75cfb1fefe833de31cb9e; 071 blob a6b64cbd18fe183e7112073a8c3ae98dfa8ff8ee; 116 blob f68531a8a4a95b703b43f081f25e9fc6f1605023; 065 blob 1a1358e013490932998a9d0221ce506edce7c4a8. These are repository definitions/documented ACL, not proof of effective catalog or live grants. Before DDL review all later overrides, active/retained SQL, actual PG17/18 owner/ACL/SECURITY DEFINER/search_path and lock dependencies; agree consumer handoff and unique additive ID. Other requested signatures remain locked. No SQL write, role widening or migration allocation authorized.

### Producer-consumer sequencing and shared infrastructure

| Producer | Consumer | Handoff |
|---|---|---|
| A01 | All, A02/A03 first | Current actor/party/eligibility/revocation and approved KYC; no invented expiry |
| A02 | A01/A05/A06, Investor | Document identity/digest, exact consent receipt and approved applicability; publication and enforcement policy remains open |
| A03 | A05/A04/A07 | Verified bank claim and beneficiary revision, immutable external identity, uncertain result remains unresolved |
| A05 | A04/A06/A07 | Real receipt-backed positive/loss/zero distribution, exact cents, null journal only for genuine zero distribution; corrections/recovery separate. A05 producer fixture, A04 separate consumer tests |
| A08 | A05/A04 | Versioned incident/classification/evidence/amendment facts; monetary effects stay with A05 |
| A06 | Investor #144, A09 | Authorized recipient, transactional outbox event identity/dedupe, rollback/replay, disabled provider, non-sensitive delivery metrics |
| A07 | A04 and apps | Authoritative scoped totals, export/pagination, accepted producer facts |
| A09/A10 | B01/B03 | Current operator receipt history and retained migration path/blob/order comparison, restore/ACL evidence |
| B01 | All | Compose app.ts, generated declarations, shared harness and CI after domain handoff. Serially reconcile #121/#124 db.ts and #142/#143 admin browser workflow. #132/#139 native ownership preserved. #149 comment 7688572892 reports real Android SDK plugin resolution failure, not draft deferral; coordinate native owner, no bypass/rerun without correction. |

### Planning and migration disposition

B01 imports current #147 master planning text (blob `f756610b1b230a7ee6a42dfac6f4ce2dddbdff9d`) plus coordination overlay only, no financial code or other tracker imported. For #147 add/add on TASKS.md, B01.md and MIGRATION-RESERVATIONS.md, retain B01 working versions and semantically reconcile subsequent unique #147 planning changes before integration. For #148–151 individual tracker add/add preserve owner-local evidence and original planning text; no overwrite or unauthorized merge. Existing migrations 149/150/170 #124, 184/185 #121 and immutable 198–210 #131 preserved. Zero new IDs: fresh applied inventory/order/checksums, bootstrap mismatch and complete retained branch audit remain unresolved. Independent source/test work does not wait for migration gates. All canonical 32 parents, 25 residuals, 35 IBD rows, 134 audit findings, 19 policy items, original branches/migration identities and disabled gates preserved. Exact-head acceptance outstanding.


## B01 third reviewed lease set — 2026-12-14

Exact accepted main `a9b768bd3acb35f2553dc9e1a5be38d0cefd53eb`, prior B01 HEAD `dbfd57e7f5fa80d0f282fa79b82fb7122ef16ac0`. All 18 active PR changed-file inventories refreshed; no new domain paths at inspection. Reviewed all 172 pre-activation retained heads (170 migration directories and two legacy standalone schema branches via untruncated recursive trees; both standalone schema blobs identical, no numbered migration paths). Second full branch-list comparison found no changes. Created A06–A10 designated branches at exact main, no additional code or PRs yet; verified all five exact heads, now 177 total branches. [Full filename/blob/order inventory](evidence/B01-RETAINED-MIGRATION-INVENTORY.json) stores every head and deduplicated numbered migration sets; main has 151 numbered SQL files (including 000), maximum 210 in all scanned heads, 64 unique sets. Historical numeric variants 041/042/043/044/052/065 retained; no renumbering. Current active additions #124 149/150/170, #121 184/185. Main 198–210 immutable. Exact applied inventory: [read-only staging receipt observation](evidence/B01-STAGING-APPLIED-HISTORY.json) at 2026-12-14 05:40:51.800812 UTC, PG17.12; 51 receipts, 39 numbered 001–039 match current main via current stored SHA256/statement count and previous exact receipt-to-blob evidence; 11 operator/seed receipts and one nonnumbered bootstrap mismatch. 112 current main files lack an exact numbered receipt (including bootstrap). No live write, raw statement export or schema change. Bootstrap mismatch classified as historical nonnumbered operator receipt (stored SHA1 c6e83dda6b06fac74d706a5c7ab6a1d4be968236 vs repo 503de67cd9e685a2f91472690bffd337289dad53); it cannot consume an ID above 210. This resolves numeric collision verification, not the bootstrap/upgrade authorization blocker. No inferred deployed schema equivalence.

### Additive migration reservations (two)

| Exact new path | Exclusive owner | Exact SQL signature | Dependencies and conditions |
|---|---|---|---|
| `database/migrations/211_investor_posted_returns_receipt_projection.sql` | A04 #151 | `public.investor_posted_returns_page(uuid,integer,integer)` | Accepted 143 and 209 receipt producer, settlements/settlement_allocations/contributions/settlement_v11_execution_receipts, own active customer, shehnat_api_trade EXECUTE only; genuine zero-distribution receipt, approved version/identity; positive/loss/zero, foreign/draft denial, exact aggregate and snapshot regression. A05 receipt semantics and A07 correction/fee attribution handoff required before contract changes. No estimated data. |
| `database/migrations/212_staff_settlement_command_outcome.sql` | A05 #147 | `public.staff_financial_command_outcome(uuid,text,text,text,uuid,jsonb)` | Accepted 199 and 209; current authorized Treasury staff and original executor, exact diagnostic/candidate/plan identity, immutable receipt; absent/foreign unresolved, owned wrong payload conflict, unchanged sales/overrun. A01 and B01 API handoff required. No execution or posting behavior. |

These are collision-free working filename/ID reservations on draft #152, not SQL files created by B01 or permission to apply any migration. Revalidate current main, all active PR reservations and latest ledger before writing; new future definitions remain additive, exact signature/ACL/lock review and approved producer contract required. IDs 211 and 212 are above every current retained/merged/active numbered file and applied numbered receipt; repository issue/PR searches for 211/212 migration returned no matches. The bootstrap mismatch remains a deployment/upgrade blocker; B03 must obtain approved remediation/restore acceptance before live changes. No other new IDs granted. A03 unspecified manual topup/bank-claim signatures still require exact request and B01/A05 coordination, shared posting/claim primitives locked.

### Remaining requested typed SQL intent reservations (14)

| Sole owner | Exact existing signature | Definition / ACL evidence migration | Protected scope |
|---|---|---|---|
| A01 #148 | `public.iam_create_draft_application(uuid,text)` | 029/036 | applications/parties/users/audit; onboarding |
| A01 #148 | `public.kyc_submit_identity(uuid,uuid,integer,date,uuid,uuid,text,text,uuid[],boolean,bytea,text,text)` | 027/041/036 | applications, versions, approvals, document links, outbox; onboarding; A02 consent |
| A01 #148 | `public.kyc_submit_complete(uuid,uuid,integer,date,uuid,uuid,text,text,uuid[],boolean,bytea,text,text,text,text,text,jsonb,uuid[],text)` | 048 | applications/party/contact/address/legal consent; onboarding; A02 handoff |
| A01 #148 | `public.kyc_read_own_application(uuid,uuid)` | 048 | applications/versions/approvals; onboarding; own actor |
| A01 #148 | `public.kyc_decide_identity(uuid,uuid,integer,text,text,date,uuid,uuid)` | 023/041/037 | approval, assignment, parties, compliance, evidence; staff review |
| A01 #148 | `public.kyc_record_check(uuid,uuid,integer,text,text,text)` | 025/037 | approval assignment, compliance checks, audit; staff review |
| A01 #148 | `public.kyc_recover_own_evidence(uuid)` | 058 | documents/versions, actor/party; onboarding; no cross-party access |
| A02 #149 | `public.create_legal_document_draft(uuid,text,text,text,text,text)` | 136/137 | legal_documents/audit; operator-only; no API grant |
| A02 #149 | `public.publish_legal_document_draft(uuid,uuid,text,text)` | 136/137 | legal_documents/audit; operator-only; publication policy open |
| A02 #149 | `public.legal_admin_command(uuid,text,jsonb,text,text)` | 137 | legal documents/idempotency/actor; operator-only; no grant |
| A02 #149 | `public.add_own_application_comment(uuid,uuid,text,text,text)` | 137 | comments/applications/parties/idempotency/audit; onboarding |
| A02 #149 | `public.add_staff_application_comment(uuid,uuid,integer,text,text,text,text)` | 140 | approval/application/assignment/comments/idempotency/notifications/audit; staff review; A06 recipient handoff |
| A03 #150 | `public.investor_withdrawal_reviewed(uuid,uuid,integer,bigint,text)` | 070 | bank revision, withdrawals, own actor; trade; delegates 055 |
| A03 #150 | `public.withdrawal_request(uuid,uuid,bigint,text)` | 055 | withdrawals, holds, bank/party restrictions, ledger_post; trade; A05/B01 shared ledger handoff |

Definition blobs: 025 987d6c1047253e1505dde2a3a453623d3656f9d9; 027 fc99ecb8628c12b9359720cff4e4c7ece8683835; 029 e6103ad28232e0d62312a70b2d62020a715b980d; 036 653352f6931f78450415641392187101759d2769; 037 2fb46e383380f1be7c112f759b11a00aff97467b; 041 538ff5f734298e2ae72a90bc847641a5a7240911; 048 c4bb98ab28d67c9d91abfc4122d74b841f22c6bd; 055 4c2e34e7af22101e88a80cac2e3ac950bd303f1f; 058 bb8dc1b5e632a9e880df42a59ff2e01a0c351618; 070 5e55664b43801b668d9ad4409261b6f704688cd6; 136 e3a6c64a4b13dcd7f4123e98d020218f96aada01; 137 4652cda0731e7eea44a531612ed2069cb56a77d8; 140 1fef8ab609f30708859088efcfe1ad609601ddcc; 146 1ba7cf8a5ba593381d0a54d7bcf5768832550663 catalog hardening. 26 cumulative typed SQL ownership intents. Existing catalog evidence is definition/recorded grant review only, not effective fresh-catalog certification. No DDL on these fourteen without separately allocated additive path, policy/consumer approval where required and full effective ACL/dependency review. No raw grants, no operator legal API expansion, no financial execution changes.

### Shared-write reconciliation decision

B01 takes exclusive integration writer for `production/backend/src/db.ts` and `production/backend/tests/runtime-privileges.test.mjs` (shared existing paths; no other edits allowed until handoff). #121 adds four configuration protected relations; #124 adds two evidence relations. Actual B01 candidate preserves the accepted main list (including withdrawal_payout_history absent from older #124 base) and unions all six additions. Test checks captured SQL contains every relation and existing unsafe-category tests retained. Missing future tables are ignored by existing pg_class filter; no access grants changed. Both PR owners must reconcile this exact union after synchronization and avoid further shared list divergence; no merge of either PR by B01. This is authored source/test, not accepted yet.

#142 and #143 both replace the same two Playwright install invocations and workflow paths. B01 designates #142 as sole next writer of `.github/workflows/production-admin-integration.yml` and `.github/scripts/install-playwright-ci.sh` for the apt recovery, conditional on owner acknowledging handoff and exact-head CI; #143 stops overlapping workflow edits and supplies stronger exact URL matching and cleanup evidence to #142. Preserve #142 disposable-hosted guard and installed local Playwright binary (no implicit package fetch), #143 strict single-feed URL validation and restore-all behavior. No workflow/script changes in B01, no branch closure/merge; #143 retained until equivalent accepted evidence. #132/#139 native owner remains separate; no changes to browser batch threshold, no bypass. API composition remains B01 exclusive; #121 currently app.ts writer for configuration, not new Investor APIs. A04/A05 communicate exact proposed schemas first; B01 serially regenerates canonical declarations on synchronized integrated candidate; no hand-edits or unaccepted API changes.

### Prior exact-head CI and acceptance

Prior HEAD `dbfd57e7f5fa80d0f282fa79b82fb7122ef16ac0` observed: Financial reference calculator: 49220107914 completed/success; Backend adapter unit tests: 49220107964 completed/success; Backend dependency evidence: 49220107906 completed/success; Admin API contract generation: 49220107933 completed/success; Staging security acceptance tests: 49220108136 completed/success; Production Deal Broker validation: 49220107951 completed/success; Admin local PostgreSQL 18 integration: 49220108037 completed/success; Production backend build and integration: 49220107904 completed/success; Production database validation: 49220108010 completed/success; Production investor validation: 49220107982 completed/failure; Investor native build smoke: 49220107983 completed/failure. PG17 backend job 151419537912 success, PG18 job 151419538002 success, database 16 jobs success, browser jobs 151419670498/151419670853/151419671372 skipped. Investor validation job 151419638067 success; final Web gate 151420684137 log explicitly Final acceptance DEFERRED, Web skipped. Native pending at inspection; no claim of all 11 passes. New B01 commit requires exact-head CI. No final integrated producer/consumer, full ACL, workload/concurrency/rollback/replay or staging UAT acceptance. All canonical scope and disabled gates preserved.


## B01 fourth coordination decision — 2026-12-14 12:35 GST

Owner-directed continuation of draft #152, exact prior HEAD `d6b52f6c4126b9b283bbf43d09c480c749299290`; main unchanged `a9b768bd3acb35f2553dc9e1a5be38d0cefd53eb`. Revalidated 19 open PR file lists (#153, #152, #151, #150, #149, #148, #147, #146, #144, #143, #142, #139, #135, #132, #126, #124, #122, #121, #118). New #153 is limited to six production/local files; no B01/domain reservation collision. All seven changed source/test paths of #149 remain A02-owned. A01 #148 HEAD 6c1d6758cdaa493305cff27eca3580e5ce9eb309 and A03 #150 d8280e3498dac71a789e0ad8ba21c7aeda9aacfa are tracker-only. A06–A10 designated branches all still point to exact main. No further numbered migration additions observed in these active PR lists except A04's already reserved 211. Existing #124 and #121 migrations unchanged by this review. No new migration allocation, no new live receipt query. Prior inventory/upgrade blocker remains.

### Explicit one-writer handoff for the shared settlement test

A04 #151 HEAD `332494ea196d86a94ca29d54285e9b71f06be0d6` now adds reserved 211 and modifies `production/backend/tests/settlement-v11-general-financial-approval.test.mjs`, previously leased exclusively to A05. This is an actual prior lease violation, not a retroactive authorization. Compared exact fixture blobs: accepted main and current A05 #147 HEAD `2b64eb54f13057ed14e0b43aee27a3326ab7549c` both `23d7e3798e7bf1be69ef9ba8617c882ec0b49f8d`; A04 candidate `f4c6e37f494833d769d7bcb2f2dee6bfce9166f9`. A04 adds only consumer assertions inside the existing real zero-distribution fixture (pre-post absence, own exact full-loss payout, snapshot change, first-page consistency, outsider denial); no original lines removed and no competing A05 source delta. PG17 job 151442763861 / PG18 job 151442764155 each 280/280, no skips; both actually applied migration 211 in disposable CI. Nine workflows success, Investor final gates 151443867092 / 151445883558 explicitly DEFERRED, selected Android job 151442990949 passed. This is A04 draft evidence, not full acceptance.

B01 **explicitly cancels A05's prior exclusive lease on that single existing test path and temporarily transfers its sole writer to A04 #151**, limited to the existing real fixture's consumer assertions and confirmed failures; no producer settlement behavior changes. This supersedes earlier rows and restrictions only for that exact test path. A05 must not edit it until A04 integration or explicit B01 hand-back; preserve all original assertions and source fixtures. A04's previously reserved separate consumer path remains available. A05 may continue producer work with new dedicated `production/backend/tests/settlement-v11-a05-producer-receipts.test.mjs` (sole writer A05 #147; absent on main and all 19 active PR changed-file lists, automatically included by existing package.json tests/*.test.mjs glob). Use genuine restricted-runtime persisted receipts, exact positive/loss/zero allocation and journal identity, audit/outbox, rollback and replay; no synthetic posted records or shared harness edits. Other A05 leases and 212 reservation unchanged. Both streams must acknowledge this handoff and revalidate before further edits. No concurrent writer, no implicit transfer of financial policy or SQL ownership. 54 exact reservations total including two B01 shared integration paths and one A10 evidence path, plus two reserved additive migration paths; 26 SQL intents unchanged.

### Planning integration and CI correction

Compared current #147 master at 2b64eb54f13057ed14e0b43aee27a3326ab7549c to B01 master: all #147 master lines present, B01 additionally retains coordination overlays. Current tracker filenames follow new execution numbers A01–A10; historical branches unchanged. At integration retain B01 master/ledger/B01 tracker, reconcile individual A01–A05 tracker additions from respective owners without overwriting unique evidence. No unaccepted financial implementation inherited.

Prior source candidate `c9afc3ff17416dd685cc64600e45762baa740a89`: PG17 49221599018 job 151424256168 and PG18 49221598992 job 151424256324 both 281/281 passed, including new runtime guard protected-relation union regression, zero skipped. Nine workflows passed. Investor Web final gate failed; native 49221598982 cancelled selected iOS job 151424537693 during unsigned compile, native gate 151427227980 explicitly reports iOS expected success, got cancelled. Do not classify native cancellation as intentional DEFERRED. Later d6b52f6c4126b9b283bbf43d09c480c749299290 commit message contains [skip ci], contrary to AGENTS.md/CI V2; zero PR or push workflow runs found. That historical commit is not acceptance and must not be repeated. This substantive ownership reconciliation is committed without skip markers, requiring normal fresh exact-HEAD CI; no dummy commit, no bypass, no manual unnecessary rerun. Preserve existing #121/#124 guard union, #142/#143 browser handoff, all residuals, policy gates, canonical requirements, migration identities and staging UAT. Shared app/API composition, effective catalog ACL, integrated producer-consumer regressions, workload performance and final engineering acceptance remain open. Keep draft; no merge, deployment, live migration or financial activation.


## B01 fifth coordination decision — 2026-12-14, A01 evidence pagination

Owner-directed A01 continuation; exact review request #152 comment 7707735517 and #148 comment 7695794766. Main `a9b768bd3acb35f2553dc9e1a5be38d0cefd53eb`, A01 `fdd5b600bb5d8f6b044c23dbe2b5e1d1a2cdb7a1`, B01 prior `8447346dfb8916fb24937dfbd775fb5d23a4c2dc`. All 20 active PR changed-file inventories inspected; #154 adds planning docs, no competing A01 file writer. 179 current branch heads (100+79+0), 169 unchanged exact heads from published 177-head inventory, eight moved and two new, none removed. Reviewed the ten changed/new migration directories; then re-read the newer A01 head after concurrent continuation (151 SQL files, max 210). Only A04 211 is above 210 (blob 1729d452ea725b4ac75cb9dae090e9d94c1a1e8c); 212 A05 reserved. All other changed heads max 210; all 179 refs revalidated after review. Existing #124 149/150/170 and #121 184/185 unchanged. Search for 213 migration issues/PRs returned no matches. Read-only staging receipt comparison at 2026-12-14 17:23:31.739064 UTC: 51 current and 51 prior, zero differences both directions in version/name/statement_count/SHA256 of joined stored statements. 39 exact numbered 001–039 and historical bootstrap mismatch unchanged. No raw stored SQL exported or live changes. Numeric collision review only, not deployment or schema equivalence.

| Exact new migration path | Exclusive writer | Exact signature |
|---|---|---|
| `database/migrations/213_kyc_evidence_history_page.sql` | A01 #148 | `public.kyc_recover_own_evidence_page(uuid,uuid,integer)` |

B01 grants this additive path and new signature (27 typed intents, three additive paths). Reviewed 058 recovery (bb8dc1b5e632a9e880df42a59ff2e01a0c351618), 003 document/version structure, 036 onboarding capability, effective 152 upload, 146 definer search-path hardening. Scope: read-only own active customer/party with current application.submit permission; active document, photo_id/proof_of_address, clean allowed MIME; descending version UUID exclusive keyset, limit 1–100, limit+1, hasMore/nextCursor, reject missing/foreign/ineligible cursor without ownership disclosure. Stable statement snapshot, existing four safe metadata fields only; no storage keys, no raw table grants, revoke PUBLIC, execute only existing shehnat_api_onboarding capability and verify ACL/owner/search_path. Preserve 058 legacy response, 152 upload, original migrations and financial/approval behavior. Authorized SQL producer and existing leased kyc-admin.test.mjs regression only; A04/Investor HTTP contract agreement and B01 generated artifact handoff remain pending (#151 comment 7707737697). No HTTP shape change in this increment. Existing 048 own-application permission discrepancy requires separate review; no silent extension of this lease. A02 consent handoff #7707736769, provider revocation, registration outcome and POL-02 remain outstanding. User-directed B01 working coordination decision, not independent PR review. No live DDL, apply only disposable CI, no merge/deploy/financial activation.

A01 prior 5633a8f7 all 11 workflows complete: nine success; two explicit draft DEFERRED; PG17/18 each 282/282; 16/16 DB jobs, selected iOS actual compile. Current fdd5b600 adds tests/tracker only; its own CI pending. Do not count earlier results as current acceptance. Revalidate latest branch/ledger before writing.

## B01 sixth coordination decision — 2026-12-15, A03 durable withdrawal fence

Owner-directed B01 review of #150 request 7710691627. Accepted main a9b768bd3acb35f2553dc9e1a5be38d0cefd53eb, B01 prior 69d988165e18e06ba5e57f6d4eb2a4c5362d9c72, A03 401da782a298642559f6100e1b680ef5dbf7d9e4. All 21 active PR changed-file lists inspected (new #155 A06 has no SQL); #124 149/150/170, #121 184/185 unchanged, #151 211 and #148 213 authored, #147 212 reserved but not authored. 179 retained branch heads (100+79+0), 168 exact unchanged from 177-head inventory, 11 changed/new directory inventories refreshed, none removed; max authored numbered migration 213. Full updated filename/blob/branch evidence in evidence/B01-RETAINED-MIGRATION-INVENTORY.json; 214 issue/PR migration search found no matches. Fresh read-only Supabase staging receipt comparison 51/51 unchanged in version/name/statement count/hash in both directions versus evidence blob 89183ad2982e3645dba7bb771d0d01f81eee3b9f (no raw statements exported); 39 exact numbered 001–039 and historical nonnumbered bootstrap mismatch preserved. No staging schema equivalence or upgrade authorization inferred. Existing 211–213 reservations and all historical identities preserved.

| Exact new migration path | Exclusive owner | Exact SQL signature |
|---|---|---|
| `database/migrations/214_investor_withdrawal_command_fence.sql` | A03 #150 | `public.investor_withdrawal_fence(uuid,uuid,integer,bigint,text)` |

**B01 reserves 214 for A03 only**, subject to revalidation before writing. This is a centralized numeric/path reservation and bounded technical candidate authorization, not a live migration, independent review, client contract acceptance or financial policy activation. Author the internal producer and disposable-CI regressions only under the following constraints; retain owner confirmation of explicit abandonment/gate-off UX semantics and A01/A05/A04/A06/Investor/Broker contract review before exposure/final acceptance. Existing owner authorization removes individual dedicated-file leases; shared writes still conflict-checked.

- Review exact accepted 055 withdrawal_request (4c2e34e7af22101e88a80cac2e3ac950bd303f1f), 070 investor_withdrawal_reviewed (5e55664b43801b668d9ad4409261b6f704688cd6), 190 investor_withdrawal_outcome (0fc54910a87dd03b11d75cfb1fefe833de31cb9e), 146 fixed search path (1ba7cf8a5ba593381d0a54d7bcf5768832550663). Existing 055/070 typed intents now permitted additive CREATE OR REPLACE solely to reject previously fenced actor/key before any hold/ledger operation, preserving all existing gates/eligibility/approval/replay/return semantics. Do not replace ledger_post, bank claim, payout, settlement or shared app code.
- Fence is explicit durable abandonment of an exact saved intent, never a read, automatic timeout, inferred business refusal or cancellation of recorded withdrawal. Same actor/key uniqueness namespace as withdrawals, exact actor/party/bank/version/amount binding, immutable row and no expiry/reuse. Validate canonical payload; require currently authorized active customer and own party; for new fence require active party and bank historically owned by party (do not require current bank version or verified/active bank to abandon stale intent). Deny foreign actor/bank, mismatched payload, revoked actor. A01 confirm current role/revocation locking order; no novel account eligibility policy. Denial or unknown response never releases local intent.
- Serialize fence, reviewed submission and legacy submission on same party row under READ COMMITTED; validate actor/party after lock as needed without new incompatible lock ordering. Existing recorded withdrawal first: exact own receipt including bank version and amount, no cancel or new money movement. Else exact existing fence replay or immutable insertion. Legacy lacks version: deny same fenced actor/key regardless of payload. Reviewed command rejects fenced actor/key before financial writes. No inference from absent withdrawal, no generic 409 treated terminal; rollback/deadlock/serialization/connection loss remains unresolved until exact recorded or fenced response. Preserve original keys and no negative balances. Test both race directions including legacy path and lock ordering; unexpected dual existence fails closed for operator review.
- Proposed internal response union recorded receipt or fenced/null receipt, executionAuthorized=false in both. **Leave existing 190 outcome function and POST /api/v1/me/withdrawals/outcome unchanged**: accepted Investor parser only recognizes unresolved/recorded. Separate explicit fence endpoint is a later A04/B01 generated-contract and consumer decision; no HTTP route/schema/client modifications in the producer increment. No claim of terminal refusal recovery for already-recorded commands. Both Investor and Broker first-attempt refusal allowlists currently include withdrawal_rejected, which also maps 40P01/55P03/40001; explicit consumer compatibility review must prevent loss of saved intent on ambiguous errors. Existing approved money rules unchanged.
- New protected relation public.withdrawal_command_fences (actor/key unique, own party/bank/version/amount, immutable; no raw sensitive data). RLS, revoke PUBLIC and any inherited/default raw runtime/anon/authenticated grants, fixed pg_catalog,public,pg_temp search path, effective owner/ACL and denial tests. Restricted trade capability only for eventual typed function, no new capability or broad grants. B01 owns integration of protected-relation union in db.ts/runtime-privileges tests; A03 must not modify those shared paths. No ledger, fund hold, payout, notification or financial outbox effects from fence; A06 verify no financial notices. Keep read-only recovery gate behavior and money switches unchanged; proposed explicit fence while money gate off requires owner/consumer confirmation before HTTP exposure.
- Required regression: actual PG17/18 restricted login direct write/foreign actor/role denial; recorded exact replay incl closed gates; exact fence replay, mismatch and stale bank; concurrent reviewed/legacy submit vs fence with one durable winner, rollback/retry, no duplicate hold or journal, immutable fence, no financial notices, existing 070/190/legacy/paid/failed tests and API drift. If any condition conflicts with actual contract, stop that portion and report rather than silently invent a rule.
- A03 prior 401da782 retry 49368627607 job 151939322674 PG17 280/280; PG18 49368627836 job 151935061318 280/280, DB 16/16, API drift success; 9 workflow success and 2 explicit draft deferrals, actual selected iOS build. Earlier PG17 55P03 did not reproduce, root cause unknown, no weakening. A01/A04/A05/Investor/Broker comments checked: no independent concurrence yet; A06 #155 newly active. This reservation does not close IBD-22/M2, MB-02/03/46, provider/finality, bootstrap, staging, policy or final acceptance residuals. No migration SQL authored by B01; no merge, deployment, live migration, activation or skip CI.


## Seventh coordination checkpoint — 2026-12-15, A03 protected registry

A03 request 7711447889 reviewed at exact A03 HEAD 118c270209cee9d750d5605de7b107af4030935f, migration 214 blob 74237971013befccee8162ef8e9009e6238446cf. Actual PG17/18 281/281, 16 database jobs and 20 API tests passed; no generated drift; late 070/214 financial-state preservation passed. B01 adds withdrawal_command_fences to the existing protected relation union without removing prior configuration/evidence paths. Shared db.ts and runtime-privileges.test.mjs remain B01 owned; all 20 other active PR changed-path inventories inspected. Existing #121/#124 db.ts overlap remains coordinated under previous sole-writer union decision. Regression checks the query and real restricted-login rejection of table/column write grants in disposable CI, restoring grants afterward; if migration 214 is absent, uses only a catalog fixture and drops it. Actual combined producer/guard integration still requires the integrated candidate. No migration imports or HTTP exposure. Owner explicit abandonment/gate-off UX decision and A01/A04/A05/A06/Investor/Broker independent reviews remain outstanding. Preserve all staging/provider/legal/policy residuals. Fresh CI required.


## Eighth B01 coordination decision — 2026-12-15, A06 inbox and worker reservations

Owner-directed review #155 request 7710927152. B01 prior fdfb3a60b59fe1915c13fa6b558e136ee5352e9e; main a9b768bd3acb35f2553dc9e1a5be38d0cefd53eb; A06 exact 1a94556bce66bcae67e8431feb9aa5a63c418a21. All 21 active PR file inventories inspected: no competing backend writer on the 29 existing paths below; #147 historical A06 tracker copy must retain current #155 evidence at integration. Investor #144/#135 both edit inbox_cubit.dart, notifications_page.dart and notification_inbox_test.dart: freeze overlapping changes until explicit single-writer handoff; no Investor changes in B01. #144 data/inbox.dart remains separate. A09 existing readiness-probe/request-telemetry paths stay A09; no A09 activation or shared configuration changes implied.

| Exact additional path | Sole writer | Main blob |
|---|---|---|
| `production/backend/src/notification-templates.ts` | A06 #155 | `a67f7bed1b55aaee39e96d148f653fdae464b67c` |
| `production/backend/src/external-notification-port.ts` | A06 #155 | `830d9889733c7fc3be3503acdac2914e11a19976` |
| `production/backend/src/domain-notice-worker.ts` | A06 #155 | `f9a8eb3115ef3bc1f4679028ea9aff670195d550` |
| `production/backend/src/financial-notice-worker.ts` | A06 #155 | `db6ea3a4a4333c78aad6115544d281cd864ee0a4` |
| `production/backend/src/local-worker-service.ts` | A06 #155 | `cc026978239ae3b0ebfafd600d05d493b24032a6` |
| `production/backend/src/outbox-loop.ts` | A06 #155 | `76401716290b2fefbd6fcf353d9d3252e0e96234` |
| `production/backend/src/outbox-queue-health.ts` | A06 #155 | `f1aac5d4c7791be6b781d4e0238989c71b33eb24` |
| `production/backend/src/outbox-worker.ts` | A06 #155 | `9710ae2a86189af0e1829e3174774896587ecc60` |
| `production/backend/src/worker-entry.ts` | A06 #155 | `4c01a8236b60a50a132e974d0001d72334e4d3b7` |
| `production/backend/src/worker-main.ts` | A06 #155 | `f9187e3d913d7b0a2f2839436a3c8587db9b5fd7` |
| `production/backend/src/worker-runtime.ts` | A06 #155 | `1a04db5456ea35bf04114ecb964716e532eec6fe` |
| `production/backend/src/worker-telemetry.ts` | A06 #155 | `08c49a267ee364d12612b4456c306e86d80bff32` |
| `production/backend/tests/notification-inbox-projection.test.mjs` | A06 #155 | `bbb49080c3243cf14151ef55a3b66d066ae54ea0` |
| `production/backend/tests/notification-templates.test.mjs` | A06 #155 | `d8699408ca7656f7ec0131da61dbb8fff58adb1b` |
| `production/backend/tests/domain-notice-worker.test.mjs` | A06 #155 | `e18ff1d86ad0a5fab7d65662531a28d9a69aba7a` |
| `production/backend/tests/financial-notice-worker.test.mjs` | A06 #155 | `76b9a287d3bd76c5f6d3a4c5feb012150b2a0be3` |
| `production/backend/tests/local-worker-service.test.mjs` | A06 #155 | `6689a1fb674413c9d24f5cb2998bd1f927b338c7` |
| `production/backend/tests/outbox-loop.test.mjs` | A06 #155 | `4b8993540ee3c3a821157f24fec74acf9d29f77c` |
| `production/backend/tests/outbox-queue-health.test.mjs` | A06 #155 | `cc2cdaa27faca095677a39e976fcdb8f828b8772` |
| `production/backend/tests/outbox-worker.test.mjs` | A06 #155 | `b0032b2f4e20f685ef0a97c9c6b979ca5be27aa3` |
| `production/backend/tests/restricted-worker-login.test.mjs` | A06 #155 | `782579e34a3d45539cfbca131af61fb3f4022cc6` |
| `production/backend/tests/worker-runtime.test.mjs` | A06 #155 | `c2febca22f8a132691a01c9f7445e4dafbefc61a` |
| `production/backend/tests/worker-telemetry.test.mjs` | A06 #155 | `d92cfb67e8ddf1eeeaf2e3540c64b1a42a2f9954` |
| `database/tests/074_outbox_worker_smoke.sql` | A06 #155 | `94c4a28aac8739f66a5fb574c2cc450ef715c84f` |
| `database/tests/079_worker_queue_isolation_smoke.sql` | A06 #155 | `a8fee86fa50dd44da584940bab835e7a92dd7ea1` |
| `database/tests/081_worker_local_dispatch_smoke.sql` | A06 #155 | `e58496551948a224bf2826e5fd1bd6710c7346af` |
| `database/tests/084_worker_financial_notice_smoke.sql` | A06 #155 | `f4d9f8e0fc1dbeff16cbdda0fc8ed5b4a3958912` |
| `database/tests/086_admin_staff_notification_smoke.sql` | A06 #155 | `50f7061f90a2edb8528ca4f88a2eccca6c4d78b2` |
| `database/tests/139_outbox_queue_health_smoke.sql` | A06 #155 | `7a6da944b2a45b9d20203f9b9585c90674f209b8` |
| `production/backend/tests/staff-notification-inbox-projection.test.mjs` | A06 #155 | New dedicated test path, absent on main and active PR lists |

Grant all 29 existing paths and one new dedicated test path, in addition to prior A06 leases. Limit worker-telemetry/outbox-queue-health to existing non-sensitive worker metrics, fixed family semantics, no new exporter/alert/SLO policy; coordinate A09 before changing shared metric contracts. Worker entry/main/runtime/local service changes only existing restricted capabilities, bounded polling, rollback/retry and shutdown, no deployment/config/secret changes. External notification port/templates may implement fail-closed validation/disabled or approved synthetic test adapters only; no real provider activation, consent rule or preference invention. Domain producers remain A01/A02/A03/A05/A08-owned; A06 verifies event/dedupe/recipient interfaces and does not rewrite domain code. Shared app.ts, db.ts, package/CI, schemas remain B01 or existing coordinated owners. No wildcard grant.

### Additive migration reservation 215

179 current retained refs, 176 unchanged from prior complete 179-head inventory; three moved (#150, #135, #152), no removals. Re-read all three migration directories; max authored 214, only A03 214 added (74237971013befccee8162ef8e9009e6238446cf). 211/212/213/214 reserved as before. No 215 issue/PR migration matches. Fresh staging read-only receipt comparison 51/51 identical in version/name/count/hash both directions vs 89183ad2982e3645dba7bb771d0d01f81eee3b9f; historical 39 exact numbered 001–039 and bootstrap discrepancy remain. No schema equivalence or live migration authority. Full updated retained inventory committed.

| Exact additive path | Sole writer | Exact existing signatures |
|---|---|---|
| `database/migrations/215_investor_notification_inbox_consistency.sql` | A06 #155 | `public.investor_inbox(uuid,uuid,boolean)`, `public.investor_notification_read(uuid,uuid)` |

B01 grants 215 as bounded internal additive CREATE OR REPLACE candidate only. 071 remains immutable. Actual 071 inbox counts unread then selects page in separate statements of VOLATILE function (possible different snapshots); use one statement snapshot or STABLE read implementation with same exact own-recipient, delivered in_app, unread filtering, UUID descending exclusive cursor, 50+1, string unreadCount and four existing metadata fields. Preserve null/invalid filter behavior, cursor compatibility and no new kinds/data. Read acknowledgement currently checks active customer before separate UPDATE; serialize active actor authorization with mutation using reviewed compatible user/party lock order, fail closed on revoked/contended actor; do not widen eligibility or invent new party-status requirement. Preserve own delivered in_app only, not-found behavior, original first readAt, exact replay, no new delivery/audit/outbox effects or raw table grants. Existing HTTP shape unchanged. A06 own notifications.ts may wrap read acknowledgement and validated projection in existing tx helper so malformed receipt cannot commit; preserve error mapping and no shared db changes. Coordinate A01 on lock ordering and Investor #144 on contract; A04/B01 generated API changes not authorized. SECURITY DEFINER fixed pg_catalog,public,pg_temp, current owner and trade EXECUTE only; verify effective ACL including PUBLIC/other capabilities, no provider or financial gate changes. Actual PG17/18 restricted-login tests for actor revocation/contention, count/page snapshot, concurrent read replay, cross-actor denied, malformed response rollback, no notification side effects beyond intended readAt. Review all late-upgrade fixtures for dependencies; no original migration edits. Staff inbox SQL, bulk read, preferences, device tokens, provider consent and new signatures remain separately pending. This is B01 candidate authorization, not independent acceptance.

### Exact-head evidence and handoffs

B01 fdfb3a60b59fe1915c13fa6b558e136ee5352e9e PG17 49374932543 job 151957537809 and PG18 49374932429 job 151957537329 both 282/282, actual real restricted-login table/column grant rejection passed, no skipped. Standalone fixture only, actual 214+guard integrated acceptance remains open. DB 49374932498 16/16 and API workflow 49374932552 success. Nine workflows success, Investor Web gate failure pending log verification here; selected iOS 151957800537 queued at inspection, not passed. No confirmed B01 failure corrected. A06 PG18 prior 49370487564 job 151941641100 279/280, sole failure unchanged settlement-v11-reserve-transfer.test.mjs:47 could not obtain lock on public.user_roles. Do not weaken settlement test or assume A06 causation; investigate/retest via next substantive candidate and coordinate A05/B01 if reproducible. A03 owner explicit abandonment/gate-off UX and independent A01/A04/A05/A06/Investor/Broker approvals remain unresolved; no HTTP fence exposure. All canonical A01–A10 requirements, POL-15, provider/operational/legal/staging/financial blockers and original branches preserved. No live SQL or financial changes, no skip CI or merge.


## Ninth B01 coordination decision — A01 own-application authorization

Owner-directed resolution of #152 comment 7712130896. Revalidated 180 retained heads against previous 179-head inventory: 176 unchanged, four changed/new (CI #156 d07a6a1b492a3981bf8e0fde4cf548cea678b55a, A01 4a03599504c84c03dca4ebf87dfe93d3d69f04e9, A04 aec5610cf815f3a9d786750a787c48b1858391f6, B01 d154906698f0eb547aa94645029d8559abbbb3e7), none removed. All four migration directories inspected (151/152/152/151 files; highest IDs 210/213/211/210 respectively); all 22 open PR changed-file lists inspected, existing 211–215 reservations preserved, max authored 214. No observed 216 collision. Fresh staging receipt query not performed; prior bootstrap discrepancy and staging acceptance remain open.

| Exact additive migration path | Sole writer | Exact existing signature |
|---|---|---|
| `database/migrations/216_kyc_own_application_permission.sql` | A01 #148 | `public.kyc_read_own_application(uuid,uuid)` |

Grant A01 exclusive additive replacement of the 048 function only, plus existing A01-owned `production/backend/tests/kyc-admin.test.mjs` regression. Reviewed 048 blob c4bb98ab28d67c9d91abfc4122d74b841f22c6bd and 213 ff090518f8e3d42b72d77f3e8701f2887996a9d4. Preserve P0002 for foreign/missing application, existing active customer/party and identity_kyc scope, seven existing metadata fields and approval projection; for an otherwise eligible own application require current application.submit (active role, unrevoked membership, role permission). Deny revoked permission with 42501. Use a stable read snapshot, fixed pg_catalog,public,pg_temp SECURITY DEFINER, preserve owner and existing onboarding EXECUTE; no new capability, table grant, writes or old migration edits. Test restricted login valid own, foreign, nonexistent, revoked, inactive and ACL isolation on actual PG17/18. Effective catalog ACL verification remains required in CI.

Registration recovery: 020 blob 2572a6a5d7a735a89df2ec14999195aabb3bdd41 and 036 blob 653352f6931f78450415641392187101759d2769 establish existing restricted column SELECT on users, parties and permissions. Prefer a single read-only identity-bound projection using trusted verified issuer/subject, exact cardinality, active customer and own active party; no email lookup, registration replay, account linking or broadened grants. No new SQL signature reserved at this checkpoint; confirm effective restricted access and consumer contract first. Preserve POST conflicts and eligibility. A04 pagination: conditional B01 concurrence with separate GET /api/v1/me/kyc/evidence/page, after UUID, limit 1–100 default 100, 213 safe metadata, hasMore/nextCursor, 22023→400, 42501→403, no-store, unchanged legacy endpoint. B01 retains shared app.ts/generated schema ownership and #121 configuration overlap; no route writes until exact integration handoff and Investor #135/#139 review. POL-02/provider/staging/financial gates remain unchanged. No merge, deployment, live migration or activation; normal CI required.

## Tenth coordination checkpoint — 2026-12-15, owner mandate and integrated runtime guard

Accepted main `0be2f5ab36c241908fae6ffb8e8f771539ead5d6`; prior B01 exact HEAD `9497462c2042ad08229f3edfa5526a9f26057406` 12 ahead/0 behind. Observed 23 open PR changed-path lists (#118,121,122,124,126,132,135,139,142,143,144,146,147,148,149,150,151,152,153,154,155,156,158). Existing A03 wallet.ts write, #121 app.ts/db.ts and #124 db.ts overlap, B01 runtime union ownership, and historical #147 tracker/ledger copies preserved. No competing changed path for A01 staff identity contract fixture or wallet-period.ts. Domain-local implementation is autonomous under current owner mandate; earlier dedicated-file lease restrictions superseded. Shared contracts, migrations, SQL primitives, runtime security, and integrated acceptance remain centrally coordinated.

- A01 #148 [7717067378](https://github.com/shabibmr/shehnat/pull/148#issuecomment-7717067378): exact 7e85bcb6248d7e2bcce7db3977ed8c8441e05588 confirmed 503 vs 200 in admin-staff-identity-contract.test.mjs:19 across jobs 152099794877, 152099794046, 152099798017. Success mocks omit rowCount; A01 owns realistic rowCount correction, retaining strict production checks, secret filtering, and denial/rollback tests.
- IBD-24: [A07 #158 7717068065](https://github.com/shabibmr/shehnat/pull/158#issuecomment-7717068065), [A03 #150 7717068749](https://github.com/shabibmr/shehnat/pull/150#issuecomment-7717068749), [A04 #151 7717069465](https://github.com/shabibmr/shehnat/pull/151#issuecomment-7717069465). A03 sole writer for wallet-period.ts and wallet.ts producer; A07 owns serializer and reporting tests. One bounded read-only repeatable-read snapshot, server-bound actor/party and current eligibility, complete unfiltered pages, exact cents, UTC inclusive window and exclusive cursor. Existing fingerprint covers actor/date/totals/journal IDs, not full row contents or authorization. No client-supplied pages, partial certification, new grants or HTTP/generated change before contract review. Test concurrency, changed rows with same totals, bounds, isolation and revocation. IBD-12 exact original-posted full-account aggregate candidate remains subject to A07 concurrence and exact additive SQL/API review; no page-sum, correction/recovery or fee inference.
- B01 implementation: main 209 lines 128–145 and 210 lines 539–563 create immutable settlement_v11_execution_receipts and settlement_v11_reserve_transfer_requests/executions with explicit runtime revocations. Startup protected-relation list omitted these three. Add them without removing existing union and add actual restricted-login table/column grant rejection test on real merged relations, disposable CI only, grant restored in finally; no fixture substitutes for these tables. No SQL, ACL, financial switch or data changes outside tests. Fresh CI required; not accepted yet.
- Prior exact B01 CI: 9 successful workflows, Investor validation run 49415346535 final gate job 152103765261 explicitly DEFERRED, selected native run 49415346412 still in progress at inspection. A01 has actual failures, not just deferral. A02 #149 latest observed ready; A08–A10 no open PR identified in search, retained heads not freshly reconciled. Other workstream final gates and selected job logs not fully revalidated.
- Existing migration reservations 211–216 preserved, no new identity: active paths reviewed, but full retained and applied inventory not freshly refreshed in this iteration; A03 writer-lock, A05 additional financial source, A06 event/preferences and other pending SQL requests are not allocations. Bootstrap discrepancy, consolidated browser, staging UAT, provider/legal/financial policy remain open. No merge, deployment, live migration, financial activation or skip CI.

## Eleventh B01 decision — A05 exclusive additive reservations

Revalidated all 180 retained branch heads; 167 unchanged, 13 refreshed at exact commits, no removals. Highest authored numeric ID 216; no 217/218 collision. Fresh read-only staging history in this sequence showed numbered 001–039 and no 217/218; bootstrap discrepancy remains open. Existing 211–216 preserved. Parent B01 60501138357a1831d54b7f8a2efb57ba8ad7c00d. Under owner mandate and decision #147 comment 7716582402, A03 concurrence 7716547952, A04 concurrence 7716674057:

| Exact additive migration path | Sole writer | Bounded SQL contract |
|---|---|---|
| `database/migrations/217_settlement_v11_shareholder_source.sql` | A05 #147 | `public.v11_shareholder_settlement_source(uuid) RETURNS jsonb` |
| `database/migrations/218_settlement_v11_late_recovery_integrity.sql` | A05 #147 | Existing `public.execute_v11_late_recovery(uuid,uuid,text)`; private `public.assert_v11_late_recovery_execution(public.settlement_v11_late_recovery_executions) RETURNS void`; private trigger-only `public.check_v11_late_recovery_journal() RETURNS trigger` |

217 exclusively reserved for operator-only nonposting source validation under 7716582402: immutable approval/rule/terms, producer-specific funding and exact journal/audit, contributor weights, refund exclusion, deterministic digest. Fixed search path, no PUBLIC/trade execute or raw grants; no shareholder posting or documentary bypass. 218 exclusively reserved for approved bounded additive integrity candidate: exact replay and incoming claim/source, approved line hash, conservation, no generic reversal/orphan headers; preserve locks, gates, grants, unrelated/manual topup correction. Shared trigger and lock review with B01/A01 required before DDL authoring. Both require actual PG17/18 restricted and negative regressions. Original migrations untouched. No monetary posting/discharge policy invented. B01 retains shared HTTP/schema integration for actual 212. No live migration, activation, deployment, merge or skip CI.

## Main synchronization and reservation 218 suspension — 2026-12-15

B01 482329f120820719f3cf291db89d492dd17a6167: actual PG17 job 152140700387 and PG18 job 152140701098 each 379/379, zero failures/skips; restricted withdrawal fence races, actual protected relation grants, inbox locking/replay, worker crash recovery, settlement and shipment evidence passed. API job 152140700391 21/21; ten workflows successful; Web/native gates 152142993283/152141832879 explicitly DEFERRED. Main bea207d6f8e057f06605b162dadb7805115da8eb includes merged A01, A02 and newer A04/reporting scopes; A01 merge e85fee6641ff14604e9d22bd9dd610fbb1a1eb2e ten successful workflows, native cancelled. Two-parent integration candidate preserves B01 runtime guard and original migrations; adopts seven expanded main A04 files, composes wallet banking validation with statement exports, settlement HTTP recovery with IBD-12 aggregate assertions, and 212-path API declaration. Fresh CI required. Main now contains authored 218_staff_comment_application_binding.sql; conflicting earlier A05 late-recovery 218 reservation is suspended pending fresh retained-branch/applied-history reconciliation. Notice #147 comment 7745372822 published; no replacement number allocated. Preserve original identities, 217 ownership, residuals and safeguards. No release authorization, deployment, live migration or financial activation.

## 2026-12-15 — Retained branches and staging receipts for reservation 218

Two complete GitHub branch enumerations agreed on 182 refs. Reused the 165 unchanged exact heads from [the last complete inventory](evidence/B01-RETAINED-MIGRATION-INVENTORY.json) and re-read the migration directory at each of the 17 changed or new heads. No removals. Highest authored numbered migration: 219.

| ID | Authored file | Git blob | Retained heads with this file |
|---|---|---|---|
| 217 | `217_settlement_v11_shareholder_source.sql` | `2c3edf4655748fccba0b125b07280e514b7aa58d` | 1 |
| 218 | `218_staff_comment_application_binding.sql` | `ea0d35601f381f0e3fd4ea96cffa9be4e3397db3` | 6 |
| 219 | `219_investor_posted_returns_summary.sql` | `c9924d984657c610f1785ac09e304c6255390cd3` | 6 |

The scan found no authored `*_settlement_v11_late_recovery_integrity.sql` on the retained branches. The former A05 reservation 218 stays suspended and is unavailable for late recovery because main already owns 218 for staff-comment application binding. No replacement reservation allocated. Keep the existing A05/B01/A01 trigger and lock-order review before obtaining a fresh ID and authoring DDL.

At 2026-12-15 18:32 UTC, a read-only comparison of Supabase staging PG17.12 receipts returned the same 51 version/name/statement count/SHA-256 tuples in both directions as [the saved applied receipt evidence](evidence/B01-STAGING-APPLIED-HISTORY.json). The existing 39 exact numbered 001–039 receipts and nonnumbered bootstrap discrepancy remain. There were no applied 217–219 receipts. Results concern recorded receipts only.

| Refreshed branch | Commit | Numbered migration files |
|---|---|---|
| `feat/backend-a02-incidents` | `9bcbf4092977b7d74d6c818f62f8f49da0af8993` | 151 |
| `feat/backend-a03-banking` | `abab29e28ba52bc0f05615f38e147229057a2f80` | 152 |
| `feat/backend-a04-ibd-10-11-20-26` | `bea207d6f8e057f06605b162dadb7805115da8eb` | 156 |
| `feat/backend-a04-security` | `6767ef9e9bd828c7fd6154c0f01844bf1bb5bef2` | 153 |
| `feat/backend-a05-api-contracts` | `acb2f42ce17a83bd4e957f7537c56287a3b5b0ff` | 153 |
| `feat/backend-a06-notifications` | `f0852ea5725385611369b89d1e007e5fdd3a4241` | 152 |
| `feat/backend-a07-reporting` | `45c81077058385078d7855ec564d4fc578c476a7` | 151 |
| `feat/backend-a08-infrastructure` | `82778b904b898bb4d7faebc4a518282a74e00476` | 151 |
| `feat/backend-a09-legal` | `35497ca10a26cf3d83e8b44cc622d7d3df38d6e4` | 152 |
| `feat/backend-a10-reconciliation` | `866d7b5a3ef4af69e54cfd1172597d3d500c58bd` | 151 |
| `feat/backend-batch4b-financial-completion` | `a632afb0cac5a89d92bcf24db8d4ab96acb9767f` | 153 |
| `feat/investor-authentication-completion` | `a1e8c8fd6ffd6811c4a4e22fa89c5138a73ba3cb` | 151 |
| `feat/investor-bank-accounts` | `fe60d1fbb93e6c75368df71f91f3f023e4f13282` | 156 |
| `feat/investor-completion` | `d4bd0a06907e18f220cc5191aec64d0bd7808160` | 156 |
| `feat/investor-kyc-completion` | `b500406c5d3601688c3af90eb4e0f846dc47ab40` | 151 |
| `integration/backend-b01-acceptance` | `e17b6c265b53c44a3b14c0d2a99110944d47a45c` | 164 |
| `main` | `bea207d6f8e057f06605b162dadb7805115da8eb` | 156 |

## 2026-12-16 — Review of late-recovery locks and ledger integrity

Reviewed 206, 207, 209 and 210 at B01 parent `bb080f9d970717cf249f04fe42561d17eff52f42`. Reservation 218 is suspended. The review covers existing database behavior and the design constraints for a future additive migration.

| Path | Lock sequence and verification |
|---|---|
| 207 incoming receipt confirmation | 210 takes the maintenance and listing-source barriers and the listing row. Confirmation then takes the active receiving-account row, receipt journal key and ledger account rows in UUID order. The receipt insert runs its source guard and then registers the exact incoming payment claim in the same transaction. |
| 206 approval and initial distribution | 210 takes the same barriers and listing row. Preparation then takes the distribution journal key and UUID-ordered accounts covering the original settlement, incoming receipt and proposed payouts. It rebuilds the source and checks isolated cash before insertion. The execution guard binds the approved line digest, journal kind, reference, key and executor. |
| 206 distribution replay | Takes the source barriers and listing row and rechecks actor, gates and approval identity. Its replay branch checks fewer journal fields than the initial guard and does not verify the current original receipt claim or reversal state. Historical replay must validate immutable sources and the journal without requiring unspent escrow. |
| 209 settlement and 210 Reserve journal checks | Both use fixed-search-path, read-only deferred checks on the posted journal. Their reversal predicates cover their respective typed receipts. 206 and 207 have insert guards on typed rows and 207 has an incoming claim trigger. Those contracts leave ledger finalization for both late-recovery journal kinds to the proposed future integrity check. |

Carry forward the existing maintenance, listing, bank-row, journal-key and sorted-account order for writers. A future deferred check should read the exact typed receipt or execution and incoming claim after their writer completes, including the transition to posted status. It should not acquire a listing, bank, journal-key or account lock after ledger posting. Preserve legacy receipt identification, the global settlement fallback and manual top-up correction semantics. Future disposable verification must cover a successful initial receipt and distribution, replay after escrow consumption, rollback on a source mismatch, domain reversal denial, competing same-listing writers and progress of unrelated listings, with effective permissions checked on both PostgreSQL versions. Runtime evidence from the proposed trigger requires a separately reviewed migration identity and the outstanding A05/A01 shared review.
