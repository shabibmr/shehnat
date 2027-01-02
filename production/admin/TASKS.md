# SHEHNAT Admin — Workspace Development Task Register

**Current owner scope:** 2027-01-01 (UAE) · **Source baseline:** `ui-by-claude` @ `105f9f285499286c9aa829247dde4b2c8a05d549`  
**Active register:** 62 tasks, ADW-001–062, grouped into 5 delivery milestones. All are initially open for source reconciliation; these are scoped deliverables, not 62 necessarily unimplemented features.

## Scope and supersession

The owner redefined Admin as an entity-centric business workspace rather than a collection of isolated approval pages. This register replaces the previous Admin active backlog. The prior register (102 ADM tasks, 57 historical checked and 45 open) remains accessible at its [immutable Git history](https://github.com/shabibmr/shehnat/blob/105f9f285499286c9aa829247dde4b2c8a05d549/production/admin/TASKS.md); its completion plan and workstream evidence are historical inputs, not duplicate active tasks. Reuse compatible implemented capabilities; do not remove code, controls, accepted behavior, migration history or original evidence merely because an old task is outside this redesign. The root [TASKS.md](../../TASKS.md) remains canonical for platform/backend residuals, not additional Admin redesign tasks.

### Owner decisions (2027-01-01)

1. Dashboard is the landing page. Each entity has its own menu item, not merely a dashboard card. Investor and Deal Broker workspaces have hub, pending approvals, directory and selected-entity details, transactions and reports.
2. Separate Open Deals / Listings, Active Deals and Consignments. A Consignment is the existing Shipment entity, and a Deal has exactly one (ADR 0027; owner decision 2027-01-02, replacing "multiple Consignments"); preserve authoritative lifecycle and linkages.
3. Separate Treasury, Accounting, Banks, Master Data, Users & Access and Notifications. Master Data is products and trade references, not a stock control module. Currencies are separate masters; do not change USD transaction currency.
4. Treasury shortfall queue begins five days before Deal start date if funding is incomplete; no earlier warning. Fully funded deals leave automatically. Transfer Treasury funds to that Deal's escrow only via an authorized approved command; arrival in the queue never moves money.
5. Authorized Admin can directly create Investor, Deal Broker, Staff User and Deal; upload Investor/Broker KYC and shipment evidence directly; independently add an investment on behalf of an Investor without requiring an Investor or Broker login. Direct entry is not a bypass of existing consent, eligibility, identity, approval, financial, privacy or audit controls.
6. Do not treat previously proposed features not discussed in this redesign as new active requirements. Mark legacy requirements outside this scope, do not duplicate them, and do not erase already accepted safeguards.
7. Owner decisions 2027-01-02: approval opens the escrow account and credits the Broker contribution to it (a short Wallet returns the listing, ADR 0026); full funding opens the Shipment automatically; owner, operations and finance see every Opportunity, Shipment and escrow statement, while reviewers see only listings assigned to them.

## Delivery milestones

| Milestone | Task IDs | Count | Exit criteria |
| --- | --- | ---: | --- |
| M1 — Foundation, Master Data & Access | ADW-001–003, 048–056 | 12 | Permission-aware shell, master records and direct staff/user access management ready; reuse audit completed. |
| M2 — Investor & Broker Workspaces | ADW-006–013, 015–021, 062 | 16 | Both hubs, directories, selected-party profiles, reports, direct onboarding and secure KYC uploads ready; financial detail consumes authoritative read contracts. |
| M3 — Deals & Consignment Workspaces | ADW-022–035 | 14 | Listings, active deals and consignments separate; Admin creates deals/consignments, uploads shipment evidence and accesses approvals/tracking. |
| M4 — Financial Workspaces | ADW-014, 036–047 | 13 | Independent Admin investment, Treasury five-day queue and approved escrow transfer, Accounting and Banks verified; no gate activation. |
| M5 — Dashboard, Notifications & Acceptance | ADW-004–005, 057–061 | 7 | Integrated dashboard, alerts, exact contracts, mandatory CI and scoped synthetic acceptance evidence; staging/release gated separately. |
| **Total** | **ADW-001–062** | **62** | No duplicate active task IDs. |

M1 establishes navigation and access; M2 and nonconflicting M3 slices may be developed in parallel after shared contracts are agreed. M4 depends on the corresponding party and Deal contracts. Build backend contracts alongside each feature (ADW-059), not at the end; M5 consolidates verification. Final UI/report drilldowns may only claim completion when their authoritative data dependencies are available. Keep existing engineering architecture and financial restrictions; no implementation, merge, deployment, live migration or financial activation is authorized by this register.

## Status and evidence

- `[ ]` = open/pending reconciliation; `[x]` = acceptance at the named scope supported by exact commit/PR and verification evidence. Record implementation, CI, merge and staging UAT separately; never infer acceptance from a route or historical checked item.
- Priority P0 = safety/dependency or release blocker; P1 = core functionality. Each task is required within this redesign unless owner changes scope. Mark a missing dependent policy/contract blocked, not complete.
- Initial source observation: `src/App.tsx` contains individual approvals, KYC, Broker review, listings, sales/proceeds, overrun, treasury, bank top-ups/accounts, settings, staff directory, brokers, audit and notifications. `src/components/Layout.tsx` redirects landing to first visible route. These are reuse candidates, not evidence of a complete hub or positive workflow. Demo is separate from `production/admin`; demo appearance is not production acceptance.

## Active tasks

### M1 — Foundation, Master Data & Access

#### Foundation and navigation

- [ ] **ADW-001** — P0 — **Source reconciliation.** Inventory existing production Admin routes, UI, API contracts and backend commands against this register; reuse working code and record gap/evidence per task.
- [ ] **ADW-002** — P0 — **Workspace navigation.** Build permission-aware sidebar with Dashboard, Investors, Deal Brokers, Open Deals / Listings, Active Deals, Consignments, Treasury, Accounting, Banking, Master Data, Users & Access, Notifications. Keep entity menu items distinct; responsive layout and deep links.
- [ ] **ADW-003** — P0 — **Shared workspace structure.** Consistent hub, searchable paginated directory, entity details, approvals, reports and role-aware actions; preserve existing signed-in session isolation and secure data access.

#### Master Data

- [ ] **ADW-048** — P1 — **Master Data workspace.** Separate menu for Products, Countries, Currencies and supporting Categories, Units of Measurement and Ports; use existing authoritative references.
- [ ] **ADW-049** — P1 — **Product masters.** Manage product code/name, category, unit, description/status and applicable trade fields (HS code, grade/specification, packaging, weight, origin, shelf life, storage conditions, certificates). Trade-specific counterparties/prices stay on Deal. Validate uniqueness and referenced-record changes.
- [ ] **ADW-050** — P1 — **Country masters.** Manage country codes/names and active/blocked status through authorized existing restriction policy; preserve historic references and compliance controls.
- [ ] **ADW-051** — P1 — **Currency masters.** Manage currency code/name/status/reference metadata. Existing platform monetary transactions remain USD exact-cent unless separately approved.
- [ ] **ADW-052** — P1 — **Supporting masters.** Manage product categories, UOM and ports needed by the trade workflow; reuse existing master-data contracts; no new financial rules or stock-management workflow.

#### Users & Access

- [ ] **ADW-053** — P0 — **Users directory.** Separate users workspace for authorized Investor/Broker/Staff user identities, account status and identity links; business details stay in respective workspaces.
- [ ] **ADW-054** — P0 — **Create Staff User.** Authorized Admin creates staff identity directly, assigns approved role/access, confirms identity binding and enrollment/MFA; reuse audited provisioning without bypass. *Username and password creation built 2027-01-02, not deployed; live Firebase check open. See [the plan](docs/ADW-054-STAFF-ACCESS-PLAN.md).*
- [ ] **ADW-055** — P0 — **Roles and permissions.** Manage roles, permission grants/revocation and approval authority using server enforcement and existing owner boundary; test access per route, record and action. *Owner-managed custom roles built 2027-01-02, not deployed; staff managers open. See [the plan](docs/ADW-054-STAFF-ACCESS-PLAN.md).*
- [ ] **ADW-056** — P0 — **Account lifecycle and audit.** View and manage authorized user status and access history; preserve suspension/withdrawal controls, session invalidation and immutable audit.

### M2 — Investor & Broker Workspaces

#### Investors

- [ ] **ADW-006** — P1 — **Investor Hub.** Dashboard of investor totals/status, pending KYC/approvals, investment capital, wallet balances and outstanding withdrawals with authoritative aggregates.
- [ ] **ADW-007** — P1 — **Investor directory.** Search/filter/page investors, select investor and navigate to Investor 360; show role-scoped identity/status.
- [ ] **ADW-008** — P1 — **Investor 360 — Profile and KYC.** Show selected investor details, KYC documents/status, approval history and verified bank account details; reuse secure existing review components.
- [ ] **ADW-009** — P1 — **Investor 360 — Investments.** Show selected investor's deal participations and associated consignment progress, invested/returned capital, estimated versus realized results.
- [ ] **ADW-010** — P1 — **Investor 360 — Transactions.** Show investor-scoped wallet movements, deposits, withdrawals, payouts and transaction details; reconcile read projections to ledger receipts.
- [ ] **ADW-011** — P1 — **Investor 360 — Reports.** Provide investor-scoped account statement, investment/return and transaction reports with date filters, totals and drilldowns.
- [ ] **ADW-012** — P0 — **Create Investor.** Authorized Admin creates an Investor directly without impersonating a self-service session; validate duplicates, identity binding, registration requirements, lifecycle and audit actor.
- [ ] **ADW-013** — P0 — **Admin KYC upload.** Authorized Admin uploads documents on behalf of selected investor, with applicant, uploader, timestamp, evidence type, secure storage and scan history; retain separate review and approval.
- [ ] **ADW-062** — P1 — **KYC renewals.** Added by owner request 2027-01-02. Renewals list (expiring, expired, waiting for review), renewal submission and review, and a renewal step in the Investor app. Owner-approved rules: (1) remind the investor 30 days and again 7 days before the ID expires; (2) after expiry block new investments until the renewal is approved; (3) existing investments continue and returns are still credited; (4) withdrawals stay open after expiry; (5) a rejected renewal can be submitted again. Do not enable the investment block before a renewal can be submitted and approved.

#### Deal Brokers

- [ ] **ADW-015** — P1 — **Broker Hub.** Dashboard of total/status counts, pending registration approvals, listed/active deals, exposure, investments/deposits and relevant action counts.
- [ ] **ADW-016** — P1 — **Broker directory.** Search/filter/page Deal Brokers and open Broker 360.
- [ ] **ADW-017** — P1 — **Broker 360 — Profile and approvals.** Selected broker registration, KYC/trading evidence, status, approval history, exposure and verified bank information using authorized data.
- [ ] **ADW-018** — P1 — **Broker 360 — Deals and consignments.** Selected broker's submitted/open/active/completed deals and consignments, with related detail links.
- [ ] **ADW-019** — P1 — **Broker 360 — Transactions and reports.** Broker-scoped contributions, transactions, settlements and related reports; no inferred financial totals where authoritative data is unavailable.
- [ ] **ADW-020** — P0 — **Create Deal Broker.** Authorized Admin independently creates Broker with validated party/identity and registration data; retain trading verification, required declarations, authorization and registration review.
- [ ] **ADW-021** — P0 — **Admin Broker document upload.** Upload selected Broker's KYC/trading documents directly with secure evidence provenance and separate approval.

### M3 — Deals & Consignment Workspaces

#### Open Deals / Listings

- [ ] **ADW-022** — P1 — **Listings Hub and directory.** Separate listings workspace for drafts, pending approval, returned/rejected, approved/open/funding statuses; searchable list and authoritative counts.
- [ ] **ADW-023** — P1 — **Deal detail and review.** Show broker, terms, funding requirement, purchase/sales evidence, costs, its consignment and approval history with existing review actions and immutable revisions.
- [ ] **ADW-024** — P0 — **Create Deal.** Authorized Admin creates draft Deal directly on behalf of authorized broker; capture terms, buyer/supplier, products, estimated costs/prices, funding and start dates; preserve broker consent and existing review/deposit/funding rules.
- [ ] **ADW-025** — P0 — **Deal consignment planning.** Plan the one consignment of a draft Deal, including products, quantities, Step plans, supporting documents and authoritative cost totals; validate existing business constraints.
- [ ] **ADW-026** — P0 — **Submit and approve Deal.** Reuse approved listing workflow; display pending review and decisions, preserve maker-checker, review versions, required deposit, approved rule and no premature listing activation.

#### Active Deals

- [ ] **ADW-027** — P1 — **Active Deals Hub.** Separate funding-level workspace for active deals; show current funding target, funded, remaining, start date, status and relevant action counts.
- [ ] **ADW-028** — P1 — **Active Deal detail.** Show capital contributions and investor/broker/treasury breakdown from authoritative records, its consignment and financing history; deep-link to independent Add Investment and Treasury shortfall action.
- [ ] **ADW-029** — P1 — **Deal state lifecycle.** Keep draft/review/open/active/funded/completed states distinct based on actual approved lifecycle; don't duplicate records or infer funding from display state.

#### Consignments

- [ ] **ADW-030** — P1 — **Consignment Hub and directory.** Separate menu entry for linked shipment/consignment records, filtering by status, deal, broker, planned dates and operational pending actions.
- [ ] **ADW-031** — P1 — **Consignment detail.** Show product/quantity, buyer/supplier links, route, planned versus actual dates, step status, expenses, sales and settlement status; distinguish milestones from financial closure.
- [ ] **ADW-032** — P0 — **Create/link consignment.** Authorized Admin creates consignment within existing deal workflow, or links via permitted action; validate deal ownership, template, quantities, costs and immutable approval boundaries.
- [ ] **ADW-033** — P0 — **Direct shipment document upload.** Admin uploads consignment documents by shipment/step, with document categories, uploader provenance, secure scans and access control; keep Deal-level documents separate.
- [ ] **ADW-034** — P1 — **Consignment operations.** Reuse existing authorized shipment assignment, tracking, evidence, status and approvals; expose pending operational actions without bypassing validated transitions.
- [ ] **ADW-035** — P1 — **Consignment transactions and reports.** Display recorded expenses, sales, receipts and settlement reports scoped to this consignment; respect existing financial rules and approvals.

### M4 — Financial Workspaces

#### Investors

- [ ] **ADW-014** — P0 — **Independent Add Investment.** Authorized Admin selects investor, live eligible deal and USD amount in an independent action from Investor workspace or deal detail; no broker or investor login required. Preserve appropriate investor consent/evidence, balance and eligibility checks, financial gates, approval requirements, idempotency, authoritative receipt and ledger/audit. No direct balance edit.

#### Treasury

- [ ] **ADW-036** — P1 — **Treasury Hub.** Show available Treasury funds, reserve, allocation/exposure history, funding shortfalls and pending Treasury approvals from authoritative financial projections.
- [ ] **ADW-037** — P0 — **Five-day funding shortfall queue.** Show a deal once authoritative start date falls within five calendar days and positive funding shortfall remains. No earlier warning queue. Use server-owned date/status/timezone and funding balance; resolve missing start date and transition/overdue handling against approved policy rather than hardcoding assumptions. Remove immediately when funding completes.
- [ ] **ADW-038** — P0 — **Shortfall request.** Show target, funded, shortfall, start date and available Treasury balance; authorized staff proposes transfer to that Deal's escrow. Requote against current funding and balance; reject overfunding or stale quote.
- [ ] **ADW-039** — P0 — **Treasury to escrow execution.** Independent authorized approval and existing gated ledger command only. No automatic transfer when queue entry appears. Exact-cent posting, funds availability, atomic transfer, concurrency/idempotency, immutable receipt, audit and closed financial gates.
- [ ] **ADW-040** — P1 — **Treasury history and reports.** Show authorized proposals/decisions, transfers, balances, reserve and reconciliation; link receipts to deal and accounting record.

#### Accounting

- [ ] **ADW-041** — P1 — **Accounting Hub.** Provide distinct accounting overview for recorded ledger balances, receipts/payments and pending financial work; never derive ledger from UI estimates.
- [ ] **ADW-042** — P1 — **Accounts and journals.** Expose chart of accounts, approved journal entries and transaction/ledger drilldowns for wallets, escrow and Treasury; use current immutable ledger.
- [ ] **ADW-043** — P1 — **Financial reports.** Trial balance, profit and loss, balance sheet and scoped account/transaction statements using verified approved accounting mappings; clearly mark reports blocked by absent policy/contract.
- [ ] **ADW-044** — P0 — **Accounting reconciliation.** Reconcile accounting views and exact cents to authoritative journals/receipts; no ad hoc balancing, deletion or adjustment of immutable postings. Existing financial correction pathways only.

#### Banking

- [ ] **ADW-045** — P1 — **Banks Hub and accounts.** Separate Banks workspace with company bank accounts and relevant bank account verification queues from authoritative sources.
- [ ] **ADW-046** — P1 — **Bank account verification.** Investor/Broker account details and verification actions; secure masking and role checks; keep existing owner/finance boundaries.
- [ ] **ADW-047** — P1 — **Bank transactions and reconciliation.** Bank statements, receipt/payment matching and reconciliation status with ledger reference; no assumed provider connectivity or automatic external money movement.

### M5 — Dashboard, Notifications & Acceptance

#### Dashboard

- [ ] **ADW-004** — P1 — **Admin landing.** Replace default first-menu redirect with authorized overall business dashboard; show key investor/broker, deals, funding, consignments and cash summaries from authoritative data.
- [ ] **ADW-005** — P1 — **Pending actions and alerts.** Show pending approval counts and critical operational/financial alerts with permission-scoped drilldown; distinguish unavailable, stale and zero values.

#### Notifications

- [ ] **ADW-057** — P1 — **Notifications workspace.** Inbox and unread counts, approval reminders, deal/consignment and financial alerts with scoped deep links; durable read status and recipient isolation.
- [ ] **ADW-058** — P1 — **Notification management.** Authorized notification templates, announcements and delivery history where supported; reuse existing outbox/notification controls and approved event scope.

#### Acceptance and integration

- [ ] **ADW-059** — P0 — **Backend contracts and data integrity.** Reconcile missing API/data capabilities by task, generate exact OpenAPI types, preserve restrictive grants, migration numbering, current financial rule versions, cross-app behavior and session isolation.
- [ ] **ADW-060** — P0 — **Positive and negative workflow verification.** Verify all scoped hubs, drilldowns, role denials, entity creation, Admin evidence upload, independent investment and shortfall boundary/queue removal; concurrency, idempotency, consent, immutable receipts and closed-gate tests.
- [ ] **ADW-061** — P0 — **Combined acceptance.** Validate responsive Admin, accessibility, exact candidate CI and required PG17/18/browser integration. Separate staging synthetic UAT and owner sign-off; do not deploy, modify live DB or activate financial gates without authorization.

## ADW-001 reconciliation checkpoint

[Checkpoint 01 — pinned source inventory and individual ADM/ADW traceability](docs/ADW-001-SOURCE-RECONCILIATION.md) records 61 ADW and 102 legacy IDs. ADW-001 remains open: checkpoint 02 adds targeted semantic comparisons, KYC/history/Treasury/IAM SQL and test-source evidence, and overlapping open PR inventory. Checkpoint 03 records exhaustive Admin blob inventory (28 divergent files) and exact overlapping PR path lists. Checkpoint 04 records generated schema field presence and four exact PR #122 helper blob matches. Checkpoint 05 reconciles all 22 PR #122 Admin source paths (21 identical; preserve target TreasuryPage withdrawal audit/payout additions). Checkpoint 06 records PR #183 comparison (56/59 identical) and three divergent source reviews. Checkpoint 07 traces the named KYC, approval history, Treasury and staff IAM definitions, ACL changes and wrappers, compares four route-specific generated declarations, and prepares isolated Mac runtime commands. Effective database ACLs, full generated contract parity, runtime evidence, remaining semantic review and ownership remain pending. No feature completion inferred.

## Legacy disposition (reference only; not additional tasks)

Every prior ADM-001–102 identity remains accessible via the immutable link above. The ranges below show where relevant work should be reused or verified; items outside the 2027-01-01 scope are marked rather than silently treated as new requirements.

| Historical IDs | Disposition |
| --- | --- |
| ADM-001–016, 018, 020–021 | Reuse existing foundation, auth, contracts, tooling and navigation in ADW-001–003, 053–056, 059–061. |
| ADM-017, 019 | Existing real staff MFA/identity operator acceptance remains a release dependency; not a new independent workspace task. |
| ADM-022–040 | Reuse relevant approval, assignment, KYC, secure evidence and return/reject controls in ADW-006–013, 015–021, 059–061; compliance providers/policy not newly scoped. |
| ADM-041–049 | Reuse Broker registration, exposure and lifecycle in ADW-015–021; no newly agreed compliance or exposure policy. |
| ADM-050–059 | Reuse listing review, plan, evidence, revised terms and counterparty verification in ADW-022–029; new create flow must preserve accepted constraints. |
| ADM-060–066 | Shareholder-specific work not newly discussed; retain existing policy, ownership, gated behavior and unresolved release obligations; no redesign task or activation independently authorized. |
| ADM-067–071 | Reuse existing country restrictions, prohibited goods, categories and settings as applicable in ADW-048–052; standalone settings expansion not newly scoped. |
| ADM-072–073 | Financial rule version editing and workflow/Step-template publishing not newly scoped. Preserve versioned constraints and reuse existing template/master references for ADW-025, 032, 048–052, 059. |
| ADM-074–075 | Reuse audited staff provisioning and owner-managed roles for ADW-053–056. |
| ADM-076–077, 079–080 | Reconcile funding queue to the new five-day start-date rule (ADW-037–039); retain prior Treasury, withdrawal, refund and maker-checker safety under ADW-036, 040–047. No independent new refund scope. |
| ADM-078, 081–086 | Reuse existing overrun, settlement, expense, sales, operational evidence and timeline controls within ADW-030–035, 036, 040–044. New write-off/resale policy enhancements not newly scoped. |
| ADM-087–088 | Reuse existing audit and staff notification capabilities under ADW-056–058, 059–061. Standalone audit-export expansion not separately scoped. |
| ADM-089–097, 100–101 | Retain actual infrastructure, staging and release prerequisites; verify ADW-059–061. No deployment, production acceptance or live changes implied. |
| ADM-098–099 | Arabic localization and advanced productivity enhancements were not newly discussed; mark separately outside this redesign, preserve existing behavior and existing release obligations. |
| ADM-102 | Existing architecture decision context retained; no stack migration or reopening decision is part of this new scope. |

The legacy register is not deleted from Git history. The previous completion plan and per-workstream records remain historical evidence and may contain compatible residuals to reconcile, not instructions to expand this 61-task active backlog. Owner clarification is required before adding scope.

## Required acceptance safeguards

- Server-side permission/record authorization for every view and command; audit actual staff actor and target party, no impersonation, no self-approval where separation required. Verify account/session changes, owner approval, privacy and evidence scans.
- Preserve approved versioned terms/rules, exact USD integer cents, eligibility, consent, immutable evidence/receipts and ledger parity; validate all monetary commands under restricted DB runtime, concurrency and replay. New direct Admin creation/entry must use approved authoritative commands, never raw ledger writes.
- Date-rule tests: six days prior absent; exactly five days prior with shortfall visible; fully funded absent; repeated/competing fill cannot overfund; unavailable date or ambiguous policy cannot silently authorize transfer. No early warning or automatic transfer.
- Follow migration numbering and mandatory CI; no skip-CI bypass. Synthetic disposable acceptance for positive financial scenarios only with approved policy; production gates stay closed. Staging remains separate and read-only until specifically authorized.
