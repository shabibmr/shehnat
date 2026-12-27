# Investor logical screen reconciliation — PR #135

Source: [product specification](../../../docs/investor-app/navigation-and-screen-specification.md), [runtime catalogue](../lib/router/screens.dart), [router](../lib/router/app_router.dart), inspected feature source and [findings register](FINDINGS_REGISTER.md) at `46a9ce425f212a1a6297929dece6199bc9dc8888`. This is a preliminary 71/71 requirement-to-route mapping, not a complete screen-by-screen execution or acceptance audit. P = partial/route or component present; O = open/unestablished in inspected source; B = blocked by policy, dependency or missing approved contract. No row is declared complete. Some dispositions conservatively describe missing parts of a broader implemented screen. Existing finding states are unchanged. Runtime IDs and product IDs are distinct: WAL-04 runtime bank management implements WAL-11 product scope, not deposit confirmation; INV-03 runtime holding detail covers INV-02/03. Profile/inbox routes are additional to the 71-item product table. Older specification profit-sharing language is not authority to implement financial rules; approved current policies and gates prevail.

| Product ID | Requirement | Disposition | Runtime evidence / limitation | Tracker |
|---|---|---|---|---|
| AUTH-01 | Splash Screen | P | /welcome: restore session; standalone branding transition not verified | DEF-13 |
| AUTH-02 | Welcome Screen | P | /welcome: login/create account; legal links require approval | GAP-017 |
| AUTH-03 | Login | P | /login: Google sign-in; specified password/mobile methods not implemented | GAP-001–002,007 |
| AUTH-04 | OTP Verification | B | No approved OTP journey | GAP-003 |
| AUTH-05 | Forgot Password | B | No approved password recovery journey | GAP-004 |
| AUTH-06 | PIN and Biometric Setup | B | No approved PIN/biometric setup | GAP-005–006 |
| REG-01 | Individual Investor Registration | P | /register: individual Google-based registration | GAP-001–002,009 |
| REG-02 | Personal Information | P | /kyc: owned profile fields; full jurisdiction coverage open | GAP-009,012–014 |
| REG-03 | Identity Verification | P | /kyc: evidence workflow; document issue/expiry fields incomplete | GAP-009–011 |
| REG-04 | KYC Document Upload | P | /kyc: document upload/review and returned correction; candidate fences late file selection | GAP-018 |
| REG-05 | Address Verification | P | /kyc: address evidence; full structured address coverage not verified | GAP-009,018 |
| REG-06 | Financial Information | B | Required financial field policy not complete | GAP-012–014 |
| REG-07 | Bank Account Details | O | Bank management exists after approval; onboarding bank step not established | GAP-015 |
| REG-08 | Investor Terms and Conditions | P | /kyc: versioned consent; approved legal publication open | GAP-017 |
| REG-09 | Digital Agreement | B | Separate approved agreement/signature workflow missing | GAP-016 |
| REG-10 | Review and Submit | P | /kyc: reviewed submission; full field completeness open | GAP-009,018 |
| REG-11 | Submission Confirmation | P | /kyc: validated submission acknowledgement; candidate displays application reference/version, no invented timestamp; full acceptance open | GAP-018 |
| REG-12 | KYC Status | P | /kyc/status: manual review/status and correction | GAP-011,018 |
| DASH-01 | Investor Dashboard | P | /home: wallet, listings, portfolio and activity panels | GAP-019–024 |
| DASH-02 | Portfolio Overview | P | /home: account-wide portfolio summary | GAP-024 |
| DASH-03 | Investment Performance | P | /home: posted allocations, not full analytics or forecasts | GAP-019–020,023 |
| DASH-04 | Active Investments | P | /home: live count and candidate shortcut to active loaded holdings filter | GAP-024 |
| DASH-05 | Completed Investments | P | /home: completed count and candidate shortcut to completed loaded holdings filter; not settlement proof | GAP-024 |
| DASH-06 | Upcoming Settlements | O | No authoritative upcoming settlement schedule | GAP-021 |
| DASH-07 | Recent Activities | P | /home: latest 20 four-category events plus wallet preview | GAP-022 |
| SHP-01 | Investment Opportunities | P | /shipments: authorized live catalogue | GAP-028,031 |
| SHP-02 | Opportunity Filters | P | /shipments: search/category/origin/destination filters | B06-16 |
| SHP-03 | Shipment Details | P | /shipments/:id: approved details and funding | GAP-025–030 |
| SHP-04 | Commodity Details | P | /shipments/:id: listing/category; complete quantity data open | GAP-028 |
| SHP-05 | Buyer and Seller Information | B | Approved counterparty disclosure missing | GAP-029 |
| SHP-06 | Shipment Route | P | /shipments/:id: origin/destination | GAP-028 |
| SHP-07 | Logistics Information | P | /portfolio/:id: schedule/collection; complete logistics open | GAP-028,030 |
| SHP-08 | Investment Structure | P | /shipments/:id: approved terms and funding structure | GAP-025–026 |
| SHP-09 | Risk and Compliance Information | B | Complete approved risk/compliance disclosures open | GAP-025–026 |
| SHP-10 | Shipment Documents | O | Approved investor document access/download missing | GAP-027 |
| SHP-11 | Investment Participation | P | /shipments/:id/invest: exact-cent participation, gate enforced | GAP-031 |
| SHP-12 | Investment Allocation | P | /shipments/:id/invest: server limits and reviewed allocation | B06-20–24 |
| SHP-13 | Investment Review | P | /shipments/:id/invest: approved-version review | B06-20–22 |
| SHP-14 | Investment Confirmation | P | /shipments/:id/invest: confirmation and durable replay | GAP-031 |
| SHP-15 | Participation Success | P | /shipments/:id/invest: recorded receipt; live UAT open | B06-25 |
| INV-01 | My Investments | P | /portfolio: version-aware holdings and status filters | DEF-08–09 |
| INV-02 | Investment Details | P | /portfolio/:id?versionId=…: historical holding detail | B07-05 |
| INV-03 | Investment Timeline | P | /portfolio/:id: runtime INV-03, schedule and collection | GAP-030 |
| INV-04 | Financial Summary | P | /portfolio: contribution/refund and posted returns; full settlement producer missing | GAP-034–035 |
| INV-05 | Investment Documents | O | Approved downloadable investment documents missing | GAP-036 |
| INV-06 | Profit Statement | P | /portfolio: posted own allocation profit/loss; calculation breakdown incomplete | GAP-034–035 |
| INV-07 | Settlement Details | B | No accepted settlement producer/detail contract | GAP-032–035 |
| INV-08 | Settlement History | P | /portfolio: own posted return records; complete settlement history missing | GAP-039 |
| WAL-01 | Wallet Dashboard | P | /wallet: owned balance and holds | GAP-049,DEP-09 |
| WAL-02 | Add Funds | P | /wallet/add: staff-recorded top-up history only; no initiation | GAP-041–048 |
| WAL-03 | Deposit Instructions | B | No approved receiving-account instructions in app | GAP-042 |
| WAL-04 | Deposit Confirmation | B | No investor payment proof submission; runtime WAL-04 is bank management, not this requirement | GAP-043 |
| WAL-05 | Withdrawal Request | P | /wallet/withdraw: verified bank and internal hold | GAP-058–059 |
| WAL-06 | Withdrawal Confirmation | P | /wallet/withdraw: reviewed confirmation and durable retry | GAP-058 |
| WAL-07 | Wallet Transactions | P | /wallet: exact net posted journal list | DEF-10 |
| WAL-08 | Transaction Details | P | /wallet: journal detail expansion, not entry-level breakdown | DEF-10 |
| WAL-09 | Transaction Receipt | O | Authoritative downloadable transaction receipt absent | GAP-050 |
| WAL-10 | Wallet Statement | P | /wallet: UTC date range, period totals and holds; candidate applied-filter and reference-order disclosure; export missing | GAP-049–051 |
| WAL-11 | Bank Accounts | P | /profile/bank-accounts: runtime WAL-04, add/proof/remove/status; candidate requires refresh after ambiguous submission; durable recovery/live verification open | GAP-052–056 |
| EQ-01 | Equity Investor Dashboard | P | /profile/equity: server-authorized overview | GAP-068 |
| EQ-02 | My Equity Capital | B | Authoritative capital/valuation absent | GAP-069 |
| EQ-03 | Capital Contribution | B | Approved capital contribution command absent | GAP-070 |
| EQ-04 | Treasury Overview | P | /profile/equity/treasury: own posted distributions only | GAP-071 |
| EQ-05 | Treasury Investments | O | Treasury-funded listing read absent | GAP-072 |
| EQ-06 | Treasury Investment Details | O | Treasury investment detail absent | GAP-073 |
| EQ-07 | Treasury Profit Statement | P | /profile/equity/treasury: own posted distributions; calculation absent | GAP-074 |
| EQ-08 | Equity Profit Distribution | B | Approved individual allocation/execution absent | GAP-075–076 |
| EQ-09 | Profit Distribution History | P | /profile/equity/treasury: available posted history; #141 loaded UTC date filters, reference search, sorting and exact matching subtotal | GAP-078 |
| EQ-10 | Company Information | O | Company information screen not established in inspected routes | B09 |
| EQ-11 | Equity Documents | B | Approved agreement/certificate access absent | GAP-077 |
| EQ-12 | Equity Account Statement | P | Own posted distributions, not full capital and profit ledger | GAP-078–079 |

Total: 71 (49 partial, 8 open, 14 blocked) in this mapping. Validate each against the actual feature, contract, role, device, browser and staged journey before final acceptance. Demo parity and approved POL-16 remain separate.


### Accelerated A01 — KYC recovery checkpoint

B03-04/09/10/15/21, REG-04/10/11, GAP-018: retain selected evidence after refresh only when its version is unique and its document type still matches; use the fresh server-listed metadata. Unconfirmed uploads require authoritative refresh before retry and clear consent; consent changes require an editable application. Failed refresh preserves an already validated submission acknowledgement without implying approval. Three regression cases authored in test/kyc_bloc_test.dart; fresh exact-head CI required. No policy, backend contract, migration, financial gate or release acceptance change. POL-01/02/03, live provider/scanner, Admin review and staging acceptance remain open. All existing IDs and classifications retained.


### Accelerated A01 — authentication intent isolation

B02-12/13/15/17/19, B03-10, DEF-13/GAP-008, AUTH-03/REG-01: bind queued registration to the exact eligible UI state and identity generation observed on submission; reject stale intent after restore or session change before any registration command. Always clear queued intent on handler exit, including logout/revocation early returns. Coalesce concurrent Google sign-in requests and reject interactive dispatch while logout is pending. Two regression cases authored in test/auth_bloc_test.dart. Prior d4505347 Demo run 49177348540 passed; strict analysis failure already corrected; iOS selected compilation ongoing at inspection. Fresh exact-head acceptance required. No new provider, policy, contract, migration or financial behavior; existing findings classifications and staging gates retained.


A01 revision-bound correction form (B03-09/10/15; REG-02/10/12; GAP-018): same application revision preserves unsaved in-memory edits across refresh; changed application identity/version/status clears obsolete form values and resets dropdown state from the owned server profile. Widget regression authored for same-version and changed-version refresh. No persistent local KYC data, policy or contract change. Exact-head acceptance pending.


A01 authoritative KYC recovery (B03-09/10/15, REG-10/11/12, GAP-018): preserve server newest-first terminal history from migration 043, prefer the single unresolved identity application under migration 041, fail closed on contradictory unresolved/duplicate IDs, and reject reads behind a confirmed submission receipt. A genuinely newer returned revision can resume corrections with fresh consent. Three regressions authored; exact-head execution pending. No new business policy, endpoint, migration or financial activation.


### A01 exact-head engineering evidence — ac39face

Investor run 49178298481/job 151284907099: strict analysis passed, 282/283 tests passed, all nine new A01 auth/KYC regressions individually passed (two auth, seven KYC). The sole failure is participation_test.dart:201 expecting the obsolete wallet pagination notice 'Unable to load older records'; runtime deliberately uses 'Unable to load more records' because reference ordering is not chronological. Correct assertion and additionally check retained posted row, exact cursor on failure/retry and cleared error. No production behavior or financial safeguards changed. Demo 49178298486/job 151284857864 passed; Deal Broker 49178298517 succeeded with non-applicable app builds; Android/iOS on 49178298530 pending at inspection. Full suite/Web and exact-head native verification remain open. Findings classifications unchanged; no skipped checks treated as passes.

## Redesign reconciliation, 24 December 2026 (IR-18.01)

Counted by script against the [redesign task register](redesign/TASK_REGISTER.md). This checks that nothing is unaccounted for; it does not change any disposition above, several of which predate the redesign work.

| Set | Result |
|---|---|
| Product screens | 71 in this mapping, 71 in the register's trace table; none missing or extra |
| Findings | 134 in the findings register, 134 in the trace table; none missing or extra |
| Redesign tasks | 94 unique IDs |
| Old IDs | 118: 76 kept their number, 32 moved to the keep-working checklist or screen gate, 10 `IR-P` IDs became CO-1–3 |

The 18 parent tasks in [TASKS.md](../TASKS.md) map to the redesign groups below. A parent ID such as `INV-01` in this table is a parent task, not the product screen with the same ID.

| Parent | Feature | Redesign tasks |
|---|---|---|
| INV-01 | Flutter BLoC architecture | IR-01, KEEP-02 |
| INV-02 | Firebase and Google authentication | IR-04, KEEP-02 |
| INV-03 | CI and HTTPS staging hosting | IR-18 |
| INV-04 | Registration and legal consent | IR-04, KEEP-03 |
| INV-05 | KYC form, evidence, submission | IR-05, KEEP-04 |
| INV-06 | KYC status and access control | IR-03, IR-05 |
| INV-07 | Profile | IR-12, KEEP-09 |
| INV-08 | Dashboard and discovery | IR-06, IR-07 |
| INV-09 | Participation hardening | IR-08, KEEP-05 |
| INV-10 | Portfolio and returns | IR-09, KEEP-07 |
| INV-11 | Wallet statements | IR-10, KEEP-08 |
| INV-12 | Add funds | IR-10, KEEP-08 |
| INV-13 | Bank accounts and withdrawals | IR-10, KEEP-08 |
| INV-14 | Inbox and delivery | IR-11, KEEP-09 |
| INV-15 | Equity and Treasury | IR-13, KEEP-10 |
| INV-16 | Demo | IR-15, KEEP-11 |
| INV-17 | Design and accessibility | IR-02, IR-16, IR-17, screen gate |
| INV-18 | Release acceptance | IR-18 |

## Account tab report routes (`PROF-07`–`PROF-10`)

Additional runtime routes under `ScreenDestination.account` (separate from the 71-item product table):
- `PROF-07` `/profile/account-statement` — reuses `WAL-01` `WalletSummaryHeader` and `WalletStatementView` (date range filter + CSV/PDF export).
- `PROF-08` `/profile/my-trades` — reuses `PortfolioOverview`, `HoldingFilter`, and shared `PortfolioHoldingRow`, synced with `?group=`.
- `PROF-09` `/profile/gains-and-losses` — `ShehnatSummaryCard` + per-trade posted returns breakdown with loaded-only UTC date/outcome filters. Server date-filtered/export endpoints for returns remain open.
- `PROF-10` `/profile/profit-and-loss` — `ShehnatSummaryCard` account-level posted capital, profit/loss, payout, and settlement count summary. Server export remains open.
