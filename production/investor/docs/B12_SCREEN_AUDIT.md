# Batch 12 screen audit (B12-01, B12-02)

Generated from [LOGICAL_SCREEN_RECONCILIATION.md](LOGICAL_SCREEN_RECONCILIATION.md) and [FINDINGS_REGISTER.md](FINDINGS_REGISTER.md). Each logical screen is listed with its disposition and the batch that owns each missing behavior, taken from the register's Batch column. Batch 12 fixes presentation only; a missing financial feature stays with its owning batch.

| Screen | Requirement | Disposition | Runtime evidence | Gap IDs | Owning batch (per register) |
|---|---|---|---|---|---|
| AUTH-01 | Splash Screen | P | /welcome: restore session; standalone branding transition not verified | DEF-13 | see DEF-13 |
| AUTH-02 | Welcome Screen | P | /welcome: login/create account; legal links require approval | GAP-017 | 03 |
| AUTH-03 | Login | P | /login: Google sign-in; specified password/mobile methods not implemented | GAP-001–002,007 | 02 |
| AUTH-04 | OTP Verification | B | No approved OTP journey | GAP-003 | 02 |
| AUTH-05 | Forgot Password | B | No approved password recovery journey | GAP-004 | 02 |
| AUTH-06 | PIN and Biometric Setup | B | No approved PIN/biometric setup | GAP-005–006 | 02 |
| REG-01 | Individual Investor Registration | P | /register: individual Google-based registration | GAP-001–002,009 | 02, 03 |
| REG-02 | Personal Information | P | /kyc: owned profile fields; full jurisdiction coverage open | GAP-009,012–014 | 03 |
| REG-03 | Identity Verification | P | /kyc: evidence workflow; document issue/expiry fields incomplete | GAP-009–011 | 03 |
| REG-04 | KYC Document Upload | P | /kyc: document upload/review and returned correction; candidate fences late file selection | GAP-018 | 03 |
| REG-05 | Address Verification | P | /kyc: address evidence; full structured address coverage not verified | GAP-009,018 | 03 |
| REG-06 | Financial Information | B | Required financial field policy not complete | GAP-012–014 | 03 |
| REG-07 | Bank Account Details | O | Bank management exists after approval; onboarding bank step not established | GAP-015 | 03, 04 |
| REG-08 | Investor Terms and Conditions | P | /kyc: versioned consent; approved legal publication open | GAP-017 | 03 |
| REG-09 | Digital Agreement | B | Separate approved agreement/signature workflow missing | GAP-016 | 03 |
| REG-10 | Review and Submit | P | /kyc: reviewed submission; full field completeness open | GAP-009,018 | 03 |
| REG-11 | Submission Confirmation | P | /kyc: validated submission acknowledgement; candidate displays application reference/version, no invented timestamp; full acceptance open | GAP-018 | 03 |
| REG-12 | KYC Status | P | /kyc/status: manual review/status and correction | GAP-011,018 | 03 |
| DASH-01 | Investor Dashboard | P | /home: wallet, listings, portfolio and activity panels | GAP-019–024 | 06 |
| DASH-02 | Portfolio Overview | P | /home: account-wide portfolio summary | GAP-024 | 06 |
| DASH-03 | Investment Performance | P | /home: posted allocations, not full analytics or forecasts | GAP-019–020,023 | 06 |
| DASH-04 | Active Investments | P | /home: live count and candidate shortcut to active loaded holdings filter | GAP-024 | 06 |
| DASH-05 | Completed Investments | P | /home: completed count and candidate shortcut to completed loaded holdings filter; not settlement proof | GAP-024 | 06 |
| DASH-06 | Upcoming Settlements | O | No authoritative upcoming settlement schedule | GAP-021 | 06 |
| DASH-07 | Recent Activities | P | /home: latest 20 four-category events plus wallet preview | GAP-022 | 06 |
| SHP-01 | Investment Opportunities | P | /shipments: authorized live catalogue | GAP-028,031 | 06, 06, 13 |
| SHP-02 | Opportunity Filters | P | /shipments: search/category/origin/destination filters | B06-16 | see B06-16 |
| SHP-03 | Shipment Details | P | /shipments/:id: approved details and funding | GAP-025–030 | 06, 06, 07, 06, 10 |
| SHP-04 | Commodity Details | P | /shipments/:id: listing/category; complete quantity data open | GAP-028 | 06 |
| SHP-05 | Buyer and Seller Information | B | Approved counterparty disclosure missing | GAP-029 | 06 |
| SHP-06 | Shipment Route | P | /shipments/:id: origin/destination | GAP-028 | 06 |
| SHP-07 | Logistics Information | P | /portfolio/:id: schedule/collection; complete logistics open | GAP-028,030 | 06, 06, 07 |
| SHP-08 | Investment Structure | P | /shipments/:id: approved terms and funding structure | GAP-025–026 | 06 |
| SHP-09 | Risk and Compliance Information | B | Complete approved risk/compliance disclosures open | GAP-025–026 | 06 |
| SHP-10 | Shipment Documents | O | Approved investor document access/download missing | GAP-027 | 06, 10 |
| SHP-11 | Investment Participation | P | /shipments/:id/invest: exact-cent participation, gate enforced | GAP-031 | 06, 13 |
| SHP-12 | Investment Allocation | P | /shipments/:id/invest: server limits and reviewed allocation | B06-20–24 | see B06-20–24 |
| SHP-13 | Investment Review | P | /shipments/:id/invest: approved-version review | B06-20–22 | see B06-20–22 |
| SHP-14 | Investment Confirmation | P | /shipments/:id/invest: confirmation and durable replay | GAP-031 | 06, 13 |
| SHP-15 | Participation Success | P | /shipments/:id/invest: recorded receipt; live UAT open | B06-25 | see B06-25 |
| INV-01 | My Investments | P | /portfolio: version-aware holdings and status filters | DEF-08–09 | see DEF-08–09 |
| INV-02 | Investment Details | P | /portfolio/:id?versionId=…: historical holding detail | B07-05 | see B07-05 |
| INV-03 | Investment Timeline | P | /portfolio/:id: runtime INV-03, schedule and collection | GAP-030 | 06, 07 |
| INV-04 | Financial Summary | P | /portfolio: contribution/refund and posted returns; full settlement producer missing | GAP-034–035 | 07 |
| INV-05 | Investment Documents | O | Approved downloadable investment documents missing | GAP-036 | 07, 10 |
| INV-06 | Profit Statement | P | /portfolio: posted own allocation profit/loss; calculation breakdown incomplete | GAP-034–035 | 07 |
| INV-07 | Settlement Details | B | No accepted settlement producer/detail contract | GAP-032–035 | 07 |
| INV-08 | Settlement History | P | /portfolio: own posted return records; complete settlement history missing | GAP-039 | 07, 13 |
| WAL-01 | Wallet Dashboard | P | /wallet: owned balance and holds | GAP-049,DEP-09 | 10 |
| WAL-02 | Add Funds | P | /wallet/add: staff-recorded top-up history only; no initiation | GAP-041–048 | 05 |
| WAL-03 | Deposit Instructions | B | No approved receiving-account instructions in app | GAP-042 | 05 |
| WAL-04 | Deposit Confirmation | B | No investor payment proof submission; runtime WAL-04 is bank management, not this requirement | GAP-043 | 05 |
| WAL-05 | Withdrawal Request | P | /wallet/withdraw: verified bank and internal hold | GAP-058–059 | 08 |
| WAL-06 | Withdrawal Confirmation | P | /wallet/withdraw: reviewed confirmation and durable retry | GAP-058 | 08 |
| WAL-07 | Wallet Transactions | P | /wallet: exact net posted journal list | DEF-10 | see DEF-10 |
| WAL-08 | Transaction Details | P | /wallet: journal detail expansion, not entry-level breakdown | DEF-10 | see DEF-10 |
| WAL-09 | Transaction Receipt | O | Authoritative downloadable transaction receipt absent | GAP-050 | 10 |
| WAL-10 | Wallet Statement | P | /wallet: UTC date range, period totals and holds; candidate applied-filter and reference-order disclosure; export missing | GAP-049–051 | 10 |
| WAL-11 | Bank Accounts | P | /profile/bank-accounts: runtime WAL-04, add/proof/remove/status; candidate requires refresh after ambiguous submission; durable recovery/live verification open | GAP-052–056 | 04 |
| EQ-01 | Equity Investor Dashboard | P | /profile/equity: server-authorized overview | GAP-068 | 09 |
| EQ-02 | My Equity Capital | B | Authoritative capital/valuation absent | GAP-069 | 09 |
| EQ-03 | Capital Contribution | B | Approved capital contribution command absent | GAP-070 | 09 |
| EQ-04 | Treasury Overview | P | /profile/equity/treasury: own posted distributions only | GAP-071 | 09 |
| EQ-05 | Treasury Investments | O | Treasury-funded listing read absent | GAP-072 | 09 |
| EQ-06 | Treasury Investment Details | O | Treasury investment detail absent | GAP-073 | 09 |
| EQ-07 | Treasury Profit Statement | P | /profile/equity/treasury: own posted distributions; calculation absent | GAP-074 | 09 |
| EQ-08 | Equity Profit Distribution | B | Approved individual allocation/execution absent | GAP-075–076 | 09 |
| EQ-09 | Profit Distribution History | P | /profile/equity/treasury: available posted history; #141 loaded UTC date filters, reference search, sorting and exact matching subtotal | GAP-078 | 09, 10 |
| EQ-10 | Company Information | O | Company information screen not established in inspected routes | B09 | see B09 |
| EQ-11 | Equity Documents | B | Approved agreement/certificate access absent | GAP-077 | 09, 10 |
| EQ-12 | Equity Account Statement | P | Own posted distributions, not full capital and profit ledger | GAP-078–079 | 09, 09, 10 |

Totals: 71 screens — B: 14, O: 8, P: 49. P = partial, O = open, B = blocked.

## Batch 12 findings from this audit

- Presentation work owned here: GAP-086 to GAP-091, GAP-093, GAP-094. GAP-092 (Arabic/RTL) is deferred to Phase 2 under POL-17.
- No screen is marked complete: acceptance needs device, screen-reader and staged-journey evidence that tests cannot supply.
- Automated route sweep (`test/route_accessibility_sweep_test.dart`): 10 routes at 320 px and 200% text show no overflow and meet the Android tap-target and labelled-target guidelines. The `/wallet/withdraw` check ran on the fixture's initial state.

## Layout, shared states, dialogs and accessibility results

| Task | Result |
|---|---|
| B12-03 to B12-05 layout | Sweep `test/route_accessibility_sweep_test.dart`: 10 routes × 5 viewports (phone 320/390, tablet portrait/landscape, desktop 1440) × text 100%/200% = 100 cases. Each shows tab bar below 840 px and rail from 840 px, no overflow, and passes tap-target, label and text-contrast guidelines. No layout change was needed. Content stays capped at 720 px (INV-17). |
| B12-07 states | Eight ad hoc loaders/errors in consent history, KYC comments, legal documents, equity and participation now use `InvestorLoading`/`InvestorNotice` (live-region announcements). |
| B12-08 dialogs | `showShehnatConfirmation` in `shehnat_ui` replaces the withdrawal and bank-removal dialogs: safe action focused first, heading title, destructive styling, scrolls under large text. Tested in `test/shehnat_confirmation_test.dart`. The participation review is an inline page, not a dialog, and is unchanged. |
| B12-09 support reference | Top-up, bank-account and statement-export errors now append the same bounded `Reference: …` as the other read and write paths. Covered for top-up by a test. |
| B12-10 shared widgets | `ShehnatHeading` and `showShehnatConfirmation` moved into `shehnat_ui` (used by several screens). Other widgets stay in the investor app. |
| B12-12 disposal | Inspection found every `TextEditingController`, `StreamSubscription`, `Timer`, router and bloc has a matching dispose/cancel/close (`app.dart`, `app_router.dart`, 11 form states, 9 blocs/cubits). No gap found. Not a leak profile. |
| B12-13 semantics | `ShehnatPanel` titles and 11 section headings are exposed as headings (previously plain text). Tested. |
| B12-14 keyboard | Every shell destination is reachable and activated by Tab and Enter on phone and desktop layouts. Dialog focus starts on the safe action. Not verified: focus order inside long forms. |
| B12-15 contrast | Text-contrast guideline passes on all swept routes and sizes in the light theme. Dark theme and error/disabled states are not covered. |

Not verified by these tests: TalkBack/VoiceOver, real browser zoom, physical devices (Batch 14). `/wallet/withdraw` and similar routes were checked in the fixture's initial data state.
