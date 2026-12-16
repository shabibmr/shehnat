# UX-18 — Exact-revision acceptance matrix (candidate, not accepted)

Source checkpoint: `c74d5d12d1d1afc798b2b26701dab54d170e05a1`. Draft PR #188. Original specification p54 UX-18-01–07. This additive matrix does not modify the canonical 71 logical screens, 18 parent tasks or 134 findings. Counts checked directly against LOGICAL_SCREEN_RECONCILIATION.md, TASKS.md and FINDINGS_REGISTER.md: 71 unique rows (49 P, 14 B, 8 O), 18 parent rows, 134 unique findings. These are inherited dispositions, not newly verified completion. All exact-head engineering and independent design/compliance/device/UAT acceptance remain open.

## Runtime catalog (21 original + 1 local extension)

| Runtime ID | Path | Evidence |
| --- | --- | --- |
| AUTH-02 | `/welcome` | Source catalog; execution pending |
| AUTH-03 | `/login` | Source catalog; execution pending |
| REG-01 | `/register` | Source catalog; execution pending |
| REG-04 | `/kyc` | Source catalog; execution pending |
| REG-12 | `/kyc/status` | Source catalog; execution pending |
| DASH-01 | `/home` | Source catalog; execution pending |
| SHP-01 | `/shipments` | Source catalog; execution pending |
| SHP-03 | `/shipments/:id` | Source catalog; execution pending |
| SHP-11 | `/shipments/:id/invest` | Source catalog; execution pending |
| INV-01 | `/portfolio` | Source catalog; execution pending |
| INV-03 | `/portfolio/:id` | Source catalog; execution pending |
| WAL-01 | `/wallet` | Source catalog; execution pending |
| WAL-02 | `/wallet/add` | Source catalog; execution pending |
| WAL-04 | `/profile/bank-accounts` | Source catalog; execution pending |
| WAL-05 | `/wallet/withdraw` | Source catalog; execution pending |
| PROF-01 | `/profile` | Source catalog; execution pending |
| PROF-02 | `/profile/notifications` | Source catalog; execution pending |
| PROF-DOCS | `/profile/documents` | Source catalog; execution pending |
| EQ-01 | `/profile/equity` | Source catalog; execution pending |
| EQ-04 | `/profile/equity/capital` | Source catalog; execution pending |
| EQ-07 | `/profile/equity/treasury` | Source catalog; execution pending |
| UX-GUIDE | `/profile/guide` | Source catalog; execution pending |

Demo practice is a local overlay, not a new financial route. Original screen IDs remain unchanged.

## Canonical logical requirements (preserved)

| Product ID | Requirement | Inherited disposition | Runtime evidence / limitation from original reconciliation | Finding / tracker | UX-18 execution |
| --- | --- | --- | --- | --- | --- |
| AUTH-01 | Splash Screen | P | /welcome: restore session; standalone branding transition not verified | DEF-13  Pending |
| AUTH-02 | Welcome Screen | P | /welcome: login/create account; legal links require approval | GAP-017  Pending |
| AUTH-03 | Login | P | /login: Google sign-in; specified password/mobile methods not implemented | GAP-001–002,007  Pending |
| AUTH-04 | OTP Verification | B | No approved OTP journey | GAP-003  Pending |
| AUTH-05 | Forgot Password | B | No approved password recovery journey | GAP-004  Pending |
| AUTH-06 | PIN and Biometric Setup | B | No approved PIN/biometric setup | GAP-005–006  Pending |
| REG-01 | Individual Investor Registration | P | /register: individual Google-based registration | GAP-001–002,009  Pending |
| REG-02 | Personal Information | P | /kyc: owned profile fields; full jurisdiction coverage open | GAP-009,012–014  Pending |
| REG-03 | Identity Verification | P | /kyc: evidence workflow; document issue/expiry fields incomplete | GAP-009–011  Pending |
| REG-04 | KYC Document Upload | P | /kyc: document upload/review and returned correction; candidate fences late file selection | GAP-018  Pending |
| REG-05 | Address Verification | P | /kyc: address evidence; full structured address coverage not verified | GAP-009,018  Pending |
| REG-06 | Financial Information | B | Required financial field policy not complete | GAP-012–014  Pending |
| REG-07 | Bank Account Details | O | Bank management exists after approval; onboarding bank step not established | GAP-015  Pending |
| REG-08 | Investor Terms and Conditions | P | /kyc: versioned consent; approved legal publication open | GAP-017  Pending |
| REG-09 | Digital Agreement | B | Separate approved agreement/signature workflow missing | GAP-016  Pending |
| REG-10 | Review and Submit | P | /kyc: reviewed submission; full field completeness open | GAP-009,018  Pending |
| REG-11 | Submission Confirmation | P | /kyc: validated submission acknowledgement; candidate displays application reference/version, no invented timestamp; full acceptance open | GAP-018  Pending |
| REG-12 | KYC Status | P | /kyc/status: manual review/status and correction | GAP-011,018  Pending |
| DASH-01 | Investor Dashboard | P | /home: wallet, listings, portfolio and activity panels | GAP-019–024  Pending |
| DASH-02 | Portfolio Overview | P | /home: account-wide portfolio summary | GAP-024  Pending |
| DASH-03 | Investment Performance | P | /home: posted allocations, not full analytics or forecasts | GAP-019–020,023  Pending |
| DASH-04 | Active Investments | P | /home: live count and candidate shortcut to active loaded holdings filter | GAP-024  Pending |
| DASH-05 | Completed Investments | P | /home: completed count and candidate shortcut to completed loaded holdings filter; not settlement proof | GAP-024  Pending |
| DASH-06 | Upcoming Settlements | O | No authoritative upcoming settlement schedule | GAP-021  Pending |
| DASH-07 | Recent Activities | P | /home: latest 20 four-category events plus wallet preview | GAP-022  Pending |
| SHP-01 | Investment Opportunities | P | /shipments: authorized live catalogue | GAP-028,031  Pending |
| SHP-02 | Opportunity Filters | P | /shipments: search/category/origin/destination filters | B06-16  Pending |
| SHP-03 | Shipment Details | P | /shipments/:id: approved details and funding | GAP-025–030  Pending |
| SHP-04 | Commodity Details | P | /shipments/:id: listing/category; complete quantity data open | GAP-028  Pending |
| SHP-05 | Buyer and Seller Information | B | Approved counterparty disclosure missing | GAP-029  Pending |
| SHP-06 | Shipment Route | P | /shipments/:id: origin/destination | GAP-028  Pending |
| SHP-07 | Logistics Information | P | /portfolio/:id: schedule/collection; complete logistics open | GAP-028,030  Pending |
| SHP-08 | Investment Structure | P | /shipments/:id: approved terms and funding structure | GAP-025–026  Pending |
| SHP-09 | Risk and Compliance Information | B | Complete approved risk/compliance disclosures open | GAP-025–026  Pending |
| SHP-10 | Shipment Documents | O | Approved investor document access/download missing | GAP-027  Pending |
| SHP-11 | Investment Participation | P | /shipments/:id/invest: exact-cent participation, gate enforced | GAP-031  Pending |
| SHP-12 | Investment Allocation | P | /shipments/:id/invest: server limits and reviewed allocation | B06-20–24  Pending |
| SHP-13 | Investment Review | P | /shipments/:id/invest: approved-version review | B06-20–22  Pending |
| SHP-14 | Investment Confirmation | P | /shipments/:id/invest: confirmation and durable replay | GAP-031  Pending |
| SHP-15 | Participation Success | P | /shipments/:id/invest: recorded receipt; live UAT open | B06-25  Pending |
| INV-01 | My Investments | P | /portfolio: version-aware holdings and status filters | DEF-08–09  Pending |
| INV-02 | Investment Details | P | /portfolio/:id?versionId=…: historical holding detail | B07-05  Pending |
| INV-03 | Investment Timeline | P | /portfolio/:id: runtime INV-03, schedule and collection | GAP-030  Pending |
| INV-04 | Financial Summary | P | /portfolio: contribution/refund and posted returns; full settlement producer missing | GAP-034–035  Pending |
| INV-05 | Investment Documents | O | Approved downloadable investment documents missing | GAP-036  Pending |
| INV-06 | Profit Statement | P | /portfolio: posted own allocation profit/loss; calculation breakdown incomplete | GAP-034–035  Pending |
| INV-07 | Settlement Details | B | No accepted settlement producer/detail contract | GAP-032–035  Pending |
| INV-08 | Settlement History | P | /portfolio: own posted return records; complete settlement history missing | GAP-039  Pending |
| WAL-01 | Wallet Dashboard | P | /wallet: owned balance and holds | GAP-049,DEP-09  Pending |
| WAL-02 | Add Funds | P | /wallet/add: staff-recorded top-up history only; no initiation | GAP-041–048  Pending |
| WAL-03 | Deposit Instructions | B | No approved receiving-account instructions in app | GAP-042  Pending |
| WAL-04 | Deposit Confirmation | B | No investor payment proof submission; runtime WAL-04 is bank management, not this requirement | GAP-043  Pending |
| WAL-05 | Withdrawal Request | P | /wallet/withdraw: verified bank and internal hold | GAP-058–059  Pending |
| WAL-06 | Withdrawal Confirmation | P | /wallet/withdraw: reviewed confirmation and durable retry | GAP-058  Pending |
| WAL-07 | Wallet Transactions | P | /wallet: exact net posted journal list | DEF-10  Pending |
| WAL-08 | Transaction Details | P | /wallet: journal detail expansion, not entry-level breakdown | DEF-10  Pending |
| WAL-09 | Transaction Receipt | O | Authoritative downloadable transaction receipt absent | GAP-050  Pending |
| WAL-10 | Wallet Statement | P | /wallet: UTC date range, period totals and holds; candidate applied-filter and reference-order disclosure; export missing | GAP-049–051  Pending |
| WAL-11 | Bank Accounts | P | /profile/bank-accounts: runtime WAL-04, add/proof/remove/status; candidate requires refresh after ambiguous submission; durable recovery/live verification open | GAP-052–056  Pending |
| EQ-01 | Equity Investor Dashboard | P | /profile/equity: server-authorized overview | GAP-068  Pending |
| EQ-02 | My Equity Capital | B | Authoritative capital/valuation absent | GAP-069  Pending |
| EQ-03 | Capital Contribution | B | Approved capital contribution command absent | GAP-070  Pending |
| EQ-04 | Treasury Overview | P | /profile/equity/treasury: own posted distributions only | GAP-071  Pending |
| EQ-05 | Treasury Investments | O | Treasury-funded listing read absent | GAP-072  Pending |
| EQ-06 | Treasury Investment Details | O | Treasury investment detail absent | GAP-073  Pending |
| EQ-07 | Treasury Profit Statement | P | /profile/equity/treasury: own posted distributions; calculation absent | GAP-074  Pending |
| EQ-08 | Equity Profit Distribution | B | Approved individual allocation/execution absent | GAP-075–076  Pending |
| EQ-09 | Profit Distribution History | P | /profile/equity/treasury: available posted history; #141 loaded UTC date filters, reference search, sorting and exact matching subtotal | GAP-078  Pending |
| EQ-10 | Company Information | O | Company information screen not established in inspected routes | B09  Pending |
| EQ-11 | Equity Documents | B | Approved agreement/certificate access absent | GAP-077  Pending |
| EQ-12 | Equity Account Statement | P | Own posted distributions, not full capital and profit ledger | GAP-078–079  Pending |

### Candidate overlays requiring actual verification

- UX-09 adds recorded milestones and historical version/refund presentation to INV-02/03/04; does not supply a settlement producer or approved documents.
- UX-10 refines existing wallet, request and statement presentation. Candidate instructions/proof are not provider acceptance, and WAL-04 runtime is not product WAL-04.
- UX-12/14 extends profile with local preferences, owned document/consent inventory and Guide. Unapproved content remains hidden.
- UX-13 refines owner-recorded capital at runtime EQ-04 /profile/equity/capital (candidate product EQ-02 scope), not a valuation or ownership percentage. Retain POL-11–13 and all blocked equity screens.
- UX-15 adds transient synthetic arithmetic and actual mock progress. No claim of a real settlement or supported loss-engine path.
- UX-16/17 partial; approved Arabic, shared copy, silent-refresh denial reconciliation, measurements, keyboard/device and performance evidence outstanding.

## Evidence plan

| Requirement | Candidate evidence | Actual disposition |
| --- | --- | --- |
| UX-18-01 | Above complete inherited logical inventory + route catalog; source overlay | Runtime execution open |
| UX-18-02 | Existing modern_light_capture.dart augmented with Guide, practice, hypothetical loss and Mint; compact/tablet/wide at 200% local component captures in Light/Mint | No screenshots produced; Arabic blocked |
| UX-18-03 | Existing authorized investor-manual-test-evidence workflow; strict analyze/test/lockfile, browser locks, disconnected Web, Android/iOS and policy gates | Exact-head execution absent |
| UX-18-04 | Existing route_accessibility_sweep_test and new experience_accessibility_test candidates | Device and assistive technology open |
| UX-18-05 | Synthetic pending/approved/shareholder and demo personas; timed independent usability study | Not conducted |
| UX-18-06 | Per-SHA workflow/job, fixture, viewport, locale, theme, scale, capture, reviewer and blocker evidence required | No accepted results |
| UX-18-07 | Independent design, compliance and UAT review | Not approved |

Capture command already used by the existing workflow: `flutter test --no-pub --update-goldens test/visual/modern_light_capture.dart`. Outputs are candidate screenshots under ignored test/visual/candidates, not approved baselines. No workflow changes or skipped checks. Full 71-screen/extension state matrix, native signing, consolidated browser acceptance and staging UAT remain independently required. No deployments or financial activation.
