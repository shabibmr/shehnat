# C0 reconciliation — PR #212 / Parallel Batch B

> **Integrated 24 December 2026, with two later corrections.** The port and drop proposals here were replaced by the owner's decisions in [OVERLAP_DECISIONS.md](OVERLAP_DECISIONS.md), which port less. The missing pinned baseline is now recorded in [C0_BASELINE_RECONCILIATION.md](C0_BASELINE_RECONCILIATION.md). The rest of this report is kept as written.

**Candidate engineering handoff, 24 December 2026.** Scope IR-01.01, .02, .03, .04, .06 only; IR-01.05 (before screenshots) is not assigned to this batch. This document is additive to C0_BASELINE_RECONCILIATION.md; it does not supersede canonical trackers or mark acceptance. All decisions below are proposed implementation dispositions for the integration coordinator; no old PR closure, merge or port is authorized by this report. PORT means selectively adapt the identified behavior/regression after its dependency gate, not cherry-pick a stale file. DROP means do not import the old implementation because current design/source owns that behavior, not remove a requirement or delete the original branch.

## IR-01.01 — pinned baseline and ownership

| Ref | Exact observed SHA | Disposition |
| --- | --- | --- |
| Parent #212, feat/investor-illustrated-redesign | `e65f8ecb7adf3f18e60b3c0034f7695d4552c645` | Draft, Batch B starts here |
| manual-test, source base of #212 | `0042b96257ed35d4bee85573ff2496f83f002b9c` | #211 merged; untouched baseline evidence still open |
| main | `93cf8c11c57db42eedb43f6669c12423ff6aeb92` | #118 merged; do not synchronize until C2 + owner gate per plan |
| #188 feat/investor-user-centric-ux | `382290596d73b0048795eabd07c99ad90e612bce` | Open draft |
| #193 | `cc25aaf79d539301f473b4d31085fcc7908375a9` | Open, divergent |
| #204 | `20a20ba2ff9e267e6dbdf728a3d364b3333fe558` | Open draft, divergent |
| #210 | `2232bc36aa7a62145e0d82e641869985d045b084` | Merged to manual-test |
| #211 | `01289c0cccd7b9d9113a616043773b26b2efdc41` | Merged to manual-test; ancestor of parent |
| #213 | `03eecf71faa5be05bf2641b5df0adcc3e9bdee53` | Open; no authorization here to merge |
| #217 | `23dd051a5610724b8b97ba3b27b957d2035a157d` | Open draft, unresolved KYC backend coupling |

Reviewed root AGENTS.md and docs/development/CI_POLICY_V2.md from exact parent. Flutter 3.50.2, enforced lockfile, architecture/config checks, strict analyzer and tests required; rotating applicable draft platform build, full exact-head Web/Android/iOS after synchronized main and ready-for-review, API drift, PG17/18, financial/security, browser and staging gates intact. Do not infer pass from skipped or absent workflows. Main branch endpoint reports protected=false; required final gate enforcement cannot be assumed. Owner decision register remains authoritative; no change to it.

Ownership checked against parent IMPLEMENTATION_PLAN.md (integration owns shared pages, strings, tracker and pilot integration; foundation owns router/shell/theme/widgets except Explore card, gallery, assets and shared coordination; feature owners own split libraries and parts). Open child PR query targeting feat/investor-illustrated-redesign returned no PRs at inspection; redesign branches visible were foundation, home, explore, pr212-id-expiry and parent. Other chat's unpublished changes are not observable; treat **all production paths and canonical docs as exclusively reserved to other writers**. Batch B exclusive write set is this new file only. No edits to prior C0 file, task register, component inventory, plan, PR #212, other branches, workflow, migrations or production/test files. Coordinator should recheck actual head and intersection before integrating.

## IR-01.02 — trace verification and actual route/feature homes

Read exact parent LOGICAL_SCREEN_RECONCILIATION.md (2ca96741e1a1), FINDINGS_REGISTER.md (f7e921ae19cb), TASKS.md (87cc2fa4d1f5), TASK_REGISTER.md (49fef82e5734), router/app_router.dart (7f5453630fd4) and router/screens.dart (456c880c7166). Parsed actual rows: **94 distinct canonical task rows** (54 Pending, 13 In progress, 24 Implemented, 3 Verified, 0 accepted; 91 IR + CO-1–3), **118 distinct historical IDs** at planning SHA 69b9884bd6a53c8c108747fcb5b479888878c79e (76 retained directly + 42 explicitly redirected to KEEP, screen gates, IR or CO; zero unmapped). Expanded each trace-table range and compared sets to original logical/finding tables: **71/71 unique screens, 134/134 unique findings, no duplicates or omissions; 18/18 parent headings INV-01–18**. This is source/document trace integrity only, not proof of individual finding closure. Parent's 21 GoRoutes and catalogue should not be inflated to 71 runtime routes.

| Trace group | Logical screen IDs / finding ID home (all IDs per register) | Current runtime/source anchor and residual |
| --- | --- | --- |
| IR-04 | AUTH-01–06, REG-01; GAP-001–008, DEF-13 | /welcome, /login, /register; screens/auth_pages.dart, app.dart, AuthBloc. POL-01 email/password and recovery pending provider + code; deferred OTP/PIN/biometrics stay mapped, not built. |
| IR-05 | REG-02–06, REG-08–12; GAP-009–014, 016–018 | /kyc, /kyc/status; KycPage, VerificationStepper, KycStatusPage, KYC Bloc and consent. #217 expiry coupled to backend/Admin/Broker; no fake completion, consent revision fencing remains. |
| IR-06 | DASH-01–07; GAP-019–024 | /home HomePage, home_overview.dart, owned account activity/portfolio/read models; no forecast/upcoming settlement without authoritative producer. |
| IR-07 | SHP-01–10; GAP-025,027–029 | /shipments, /shipments/:id; ShipmentsPage, ShipmentDetailPage, QuantityLines, ShipmentMilestoneTimeline; counterparty/logistics/document and approved risk gaps remain; preserve exact quantities and units. |
| IR-08 | SHP-11–15; GAP-026,031, DEF-14 | /shipments/:id/invest InvestPage + Participation Bloc; matching approved revision, exact amount, consent, eligibility, unknown-result same-key recovery and receipt. |
| IR-09 | INV-01–08 logical; GAP-030,032–039, DEF-08–09 | /portfolio and /portfolio/:id?versionId=…; PortfolioPage, InvestmentDetailPage, posted_statement.dart, #211 timeline. Full posting/document/settlement producer and acceptance residuals remain. |
| IR-10 | WAL-01–11, REG-07; GAP-015,040–059, DEF-10–11 | /wallet, /wallet/add, /wallet/withdraw, /profile/bank-accounts; WalletPage, AddFundsPage, WithdrawPage, BankAccountsPage, wallet statement. Bank wire proof, holds, exact journals, bank ownership and restricted/unknown-result handling retained. Runtime WAL-04 is bank management, product WAL-04 is deposit confirmation. |
| IR-11 | GAP-060–067, DEF-12 | /profile/notifications and account activity panel; actual delivery and read receipts only, no stale account. |
| IR-12 | GAP-094, DEP-17 | /profile, /profile/documents; ProfilePage, ProfileDetails, DocumentInventoryPage, revision-bound legal history. Do not invent settings server mutation. |
| IR-13 | EQ-01–12; GAP-068–079 | /profile/equity, /profile/equity/capital, /profile/equity/treasury; EquityPage, EquityCapitalPage, TreasuryProfitPage and EquityHistoryPanel. Authorization and owner-recorded/read-only data; no forecast/valuation/entitlement. |
| IR-15 | GAP-080–085 | app.dart and demo/demo_app.dart; authenticated Home invitation/Profile switch uses synthetic engine without real commands; cross-tab last-write-wins remains a limitation. |
| IR-01, IR-16 | GAP-086–093, DEF-15 | router catalogue, feature string split, source/acceptance mappings; UI accessibility and review not inferred from route presence. |
| IR-18 | DEF-01–07, DEF-16–20, DEP-01–16, DEP-18–20 | original roadmap and findings retain exact engineering/CI/staging/compliance and dependency obligations. |

All 21 route builders were inspected: WelcomePage, LoginPage, RegisterPage, KycPage, KycStatusPage, HomePage, ShipmentsPage, ShipmentDetailPage, InvestPage, PortfolioPage, InvestmentDetailPage, WalletPage, AddFundsPage, WithdrawPage, ProfilePage, BankAccountsPage, DocumentInventoryPage, NotificationsPage, EquityPage, EquityCapitalPage, TreasuryProfitPage. #188 adds /profile/guide; not present in #212 and not approved for immediate navigation change. Source baseline document contains historical statuses (e.g. quantity disclosures, deposit proof, prior KYC policy); do not treat these as up-to-date acceptance; IR-01.10 remains the separate policy-state reconciliation. Preserve all IDs even where the current implementation exceeds historical notes.

## IR-01.03 — #188 feature-by-feature port/drop decisions

Read 44 changed production lib paths in #188 and their current same-path counterparts (including confirmed absent candidate-only paths), 24 candidate tests where returned, and actual split screens/models/strings on parent. Existing older C0 report contains 71-path fork/target/main matrix. The dispositions below apply to all fourteen rows in the plan. Tests are **candidate regression source**, not executed here. Prefer current reusable components, one shareable widget per file; no bulk migration before CO-2 gallery freeze, C2 owner review and IR-01.09 synchronization.

| Feature | Decision and source evidence | Port/verify instructions, candidate regression tests and owner gate |
| --- | --- | --- |
| Navigation IR-03 | DROP old shell/router replacement. #212 shell.dart is a compatibility library, screens.dart has explicit destination metadata/21 routes, old router adds Guide; parent has adaptive measured labels + keyboard candidate. | Keep current canonical paths/guards/branch state. Adapt only missing regression coverage from investor_navigation_test.dart/router_test.dart (compact scale, keyboard, pinned holding version); do not add Guide before IR-14 approval. Foundation/coordination. |
| Sign-in IR-04 | PORT safe welcome context, risk copy, deterministic cancellation/loading presentation from auth_pages.dart selectively. DROP old Google-only layout, which lacks current reference login. | Keep existing reference logo, session fences and authoritative capabilities; #193 address-bar fix independently needed. auth_onboarding_test.dart/widget_test.dart: provider-unavailable, cancel, validation, late event. Stream A after C2/main sync; POL-01 Firebase email/password requires owner/provider action and recovery implementation. |
| Verification IR-05 | PORT selected guidance/section intent from verification_stepper.dart + kyc_page.dart, not whole files. Existing KycJourney and VerificationStepper already present. | Preserve selected current evidence, review status, revoked account, legal revision and consent invalidation; kyc_widget_test.dart and kyc_journey_test.dart (prior identical); #217 expiry not usable until coherent backend/apps/migration authorization. Stream A. |
| Home IR-06 | DROP old wholesale Home and companion replacement: #216 integrated and newer scope-keyed privacy/posted results in home_overview.dart, split HomePage. | Retain current action selector; port missing tests only from home_presentation_test.dart/investor_companion_test.dart for personas, stale identity and uncertain reads. Expand privacy to all displayed sensitive amounts and test revocation; C2 owner review. |
| Explore IR-07 | PORT compact filter-sheet draft/apply/cancel behavior from opportunity_widgets.dart only if still absent after pilot review; DROP parallel route/minimum/cycle/funding widgets in favor of existing cards and shared primitives. | Keep current shipment params, exact funding and #210 quantities, refresh generation and stale retry. opportunity_presentation_test.dart/discovery_widget_test.dart: cancel no request, no invented funding, 320/200% RTL, approved revision. Explore owner/C2. |
| Investing IR-08 | PORT ContributionStep/ContributionLimits **presentation** from contribution_review_widgets.dart, split shareable classes and reuse current exact money, art and buttons. | Never adopt old pages.dart or validators; preserve pinned review and quantity revision check, saved intent and eligibility/risk consent. contribution_review_experience_test.dart: exact cents/limits, cleared acknowledgement, pending no double-confirm, legacy intent amount. Stream B. |
| Investments IR-09 | DROP RecordedInvestmentJourney as duplicate of merged #211 ShipmentMilestoneTimeline; PORT only additional negative/empty/stale record regression and tabular fact presentation through canonical widgets. | Verify version-pinned holding, recorded milestones only, Stage 5/6 not payout proof. investment_journey_experience_test.dart + existing shipment_milestone_screens_test.dart, deal_amount_test.dart. Stream B. |
| Wallet IR-10 | PORT RecordedTransactionTracker display distinction and privacy interactions, not old top_up/withdrawal/bank/history/read mutation implementations. | Reuse exact posted journal and server status/hold explanation, preserve current proof/receipts and same-key recovery; recorded_transaction_tracker_test.dart, investor_recovery_experience_test.dart (credited without journal, paid without receipt, restriction, privacy, error). Stream C. |
| Inbox IR-11 | PORT InboxDeliveryCard and RecordedAccountActivityRow presentation without old page replacement; artwork maps only recorded categories. | Current mark-read/recipient/retry handling controls callback; no optimistic acknowledgement, current data only, retained pagination and error handling. notification_activity_experience_test.dart (exact ID, busy, recorded event kinds, source/amount). Stream C. |
| Account IR-12 | PORT local privacy display and nonsensitive local preferences from profile_identity_facts.dart/local_appearance_preferences.dart, using current ProfileDetails and existing appearance system. | Do not persist identities/secrets, do not alter verified profile fields, route documents to existing inventory and legal history. profile_privacy_experience_test.dart/local_appearance_preferences_test.dart; reset privacy on session replacement, respect OS reduced motion. Stream A. |
| Equity IR-13 | PORT helpful equity formatting/empty access presentation from equity_pages.dart/equity_history_panel.dart only. | Current producer, role, version and exact signed history authoritative; no valuation or invented allocation. equity_experience_test.dart (negative entry, non-ledger scope, exact references). Stream B. |
| Guide IR-14 | PORT GuideCatalog model + approved-only index/learning architecture, no direct old router or unapproved copy release. | Drafts default approved=false and Arabic not enabled; review version/language, no misleading financial/settlement advice. guide_learning_test.dart (unapproved suppression, search, progress session scope, route guards); owner/compliance editorial approval before publication. Stream D. |
| Demo learning IR-15 | PORT DemoJourneySnapshot read-only synthetic record projection and practice UX, adapt to actual current engine schema. DROP independent hypothetical net-rate calculator as a second financial calculator; use reviewed canonical calculator limited to explicit hypothetical examples if owner approves. | Preserve authenticated normal/demo shared route tree, scope and reset by button; no production command, real-money receipt or cross-account data. demo/demo_learning_test.dart (synthetic actual records, signed bounded examples if retained), existing Demo drift/session tests; Stream D. |
| Shared IR-02/17 | DROP old multi-widget files/duplicate art (investor_dimensions.dart, trade_art.dart, investor_financial.dart) because current inventory, 9 assets and compatibility parts exist; PORT narrowly the fail-closed read-loader fix and regression below; port missing accessibility semantics through approved widgets. | investor_dimensions_test.dart, experience_accessibility_test.dart, ux17_read_safety_test.dart, investor_recovery_experience_test.dart; use exact-cent formatter, reduced motion, independent scale/RTL tests; foundation owner, not Batch B. |

### High-priority reusable safety candidate — ReadBloc

Parent features/investor_data/presentation/bloc/read_bloc.dart blob 40d0e838117a still catches quiet refresh failures without clearing a ready value and can retain pageError with prior data. #188 blob 8fac23c450f8 adds _invalidatesRead (FormatException, SessionRevoked, 401/403/404, invalid_response, portfolio_version_conflict, financial_snapshot_changed), a recognized-transient allowlist and pagination generation handling. **PORT** as an isolated source/test candidate to the authorized writer, after checking current API exception contracts and any other scope owners. Improve the old implementation rather than blindly copying: its pagination catch retains unknown errors, whereas a fail-closed contract should limit retention to explicitly permitted transient failures; visibly flag valid stale snapshots, release superseded loading flags, and drop denied/revoked/malformed/changed/unknown ownership responses. Keep exact owner/session/version fence and no command retry; tests from ux17_read_safety_test.dart include prior page cannot restore after denial, quiet transient allowed, normal refresh clears, and superseded pagination flag. Test Normal/Demo and account change. This is unresolved safety behavior, not authority to weaken producer gates.

### Exact path evidence (production library files)
Old and current blob prefixes below establish same-path identity or divergence; missing paths are absent at this parent, not evidence that semantics are absent at split paths. See feature decisions above, and the earlier 71-path matrix for fork and main.
| Path | #188 blob | #212 blob | Disposition at file level |
| --- | --- | --- | --- |
| `lib/app.dart` | 30d4aa4e111e | daf8b9efb70e | divergent or split; do not replace |
| `lib/demo/demo_app.dart` | 4e6e4549fa67 | bde6e24aa410 | divergent or split; do not replace |
| `lib/demo/demo_learning.dart` | 0e8ffb417928 | absent | candidate-only at this path; see feature decision |
| `lib/features/activity/presentation/account_activity_panel.dart` | 8f9e10fdabc2 | 0b16fcb78d9a | divergent or split; do not replace |
| `lib/features/activity/presentation/recorded_account_activity_row.dart` | a9eba3dc9d69 | absent | candidate-only at this path; see feature decision |
| `lib/features/discovery/presentation/opportunity_widgets.dart` | 0363d21ffce2 | absent | candidate-only at this path; see feature decision |
| `lib/features/documents/presentation/document_inventory_page.dart` | f984b8097c28 | 529b0e492be6 | divergent or split; do not replace |
| `lib/features/equity/presentation/equity_history_panel.dart` | ed81f3896d06 | 6cc3a7d2eb69 | divergent or split; do not replace |
| `lib/features/equity/presentation/equity_pages.dart` | cf84daa2a1e4 | 0f04c752335d | divergent or split; do not replace |
| `lib/features/guide/domain/guide_catalog.dart` | f505eb054fa7 | absent | candidate-only at this path; see feature decision |
| `lib/features/guide/presentation/guide_learning_panel.dart` | 427d6d117e97 | absent | candidate-only at this path; see feature decision |
| `lib/features/guide/presentation/guide_page.dart` | 7dd4cfbcd10b | absent | candidate-only at this path; see feature decision |
| `lib/features/home/presentation/home_overview.dart` | a4ee2556db36 | 55d6f0c5a5c9 | divergent or split; do not replace |
| `lib/features/investor_data/presentation/bloc/read_bloc.dart` | 8fac23c450f8 | 40d0e838117a | divergent or split; do not replace |
| `lib/features/kyc/presentation/kyc_page.dart` | e9738725fa39 | 835b333e1d79 | divergent or split; do not replace |
| `lib/features/kyc/presentation/verification_stepper.dart` | 661541328da1 | 118c18d52a9a | divergent or split; do not replace |
| `lib/features/notifications/presentation/inbox_delivery_card.dart` | 5c8316974610 | absent | candidate-only at this path; see feature decision |
| `lib/features/notifications/presentation/notifications_page.dart` | b04eaada71c9 | 9fe35c909f01 | divergent or split; do not replace |
| `lib/features/participation/presentation/contribution_review_widgets.dart` | 35f3b2f7cf10 | absent | candidate-only at this path; see feature decision |
| `lib/features/portfolio/presentation/portfolio_overview.dart` | a5ec180c0e52 | bd78f65a6f10 | divergent or split; do not replace |
| `lib/features/portfolio/presentation/posted_statement.dart` | d6476303e96c | 3c08ca8dde78 | divergent or split; do not replace |
| `lib/features/portfolio/presentation/recorded_investment_journey.dart` | a09dcc4342c9 | absent | candidate-only at this path; see feature decision |
| `lib/features/profile/presentation/local_appearance_preferences.dart` | 0a283132bf2d | absent | candidate-only at this path; see feature decision |
| `lib/features/profile/presentation/profile_details.dart` | f39aa0808007 | 3b23327846d5 | divergent or split; do not replace |
| `lib/features/profile/presentation/profile_identity_facts.dart` | 624ff5f051ee | absent | candidate-only at this path; see feature decision |
| `lib/features/top_up/presentation/top_up_page.dart` | 6750bc634850 | 9d91402ddba9 | divergent or split; do not replace |
| `lib/features/wallet_statement/presentation/recorded_transaction_tracker.dart` | 8a5c1313358b | absent | candidate-only at this path; see feature decision |
| `lib/features/wallet_statement/presentation/statement_totals_panel.dart` | 154f4c6de113 | 3b1f20c4c055 | divergent or split; do not replace |
| `lib/features/wallet_statement/presentation/wallet_statement_view.dart` | 299b43814cba | 70c85bcec392 | divergent or split; do not replace |
| `lib/features/withdrawal/presentation/bank_accounts_page.dart` | ec30223115a5 | 661266b5007c | divergent or split; do not replace |
| `lib/features/withdrawal/presentation/withdrawal_page.dart` | 71a027b4e64a | 58b6267267e0 | divergent or split; do not replace |
| `lib/l10n/experience_copy.dart` | bbe572c94e3e | absent | candidate-only at this path; see feature decision |
| `lib/l10n/investor_strings.dart` | e49b959c9f0a | e523fcc88fc6 | divergent or split; do not replace |
| `lib/participation/pages.dart` | 5e10d139288f | b71a072f8ae0 | divergent or split; do not replace |
| `lib/router/app_router.dart` | 12a0f195a8e6 | 7f5453630fd4 | divergent or split; do not replace |
| `lib/router/screens.dart` | 4890d6e17e6a | 456c880c7166 | divergent or split; do not replace |
| `lib/screens/auth_pages.dart` | c9646189b403 | 564924568641 | divergent or split; do not replace |
| `lib/screens/investor_pages.dart` | 6ef8c56fe28f | 7b4765d4cba5 | divergent or split; do not replace |
| `lib/screens/shell.dart` | dc24baf1b79a | 03efc36ad21f | divergent or split; do not replace |
| `lib/widgets/investor_companion.dart` | 0f740a5c368d | 5695685af7cf | divergent or split; do not replace |
| `lib/widgets/investor_dimensions.dart` | 710519cd6573 | absent | candidate-only at this path; see feature decision |
| `lib/widgets/investor_feedback.dart` | 99a8fa56efe5 | b93f3f87e8f1 | divergent or split; do not replace |
| `lib/widgets/investor_financial.dart` | e2211e867df1 | cb7ab9979ac4 | divergent or split; do not replace |
| `lib/widgets/trade_art.dart` | b63ad6e3a25f | c01c903e411c | divergent or split; do not replace |

#188 changed-test inventory (retain original branch; select only relevant regression cases):
- `test/auth_onboarding_test.dart`
- `test/contribution_review_experience_test.dart`
- `test/demo/demo_learning_test.dart`
- `test/discovery_widget_test.dart`
- `test/equity_experience_test.dart`
- `test/experience_accessibility_test.dart`
- `test/guide_learning_test.dart`
- `test/home_presentation_test.dart`
- `test/investment_journey_experience_test.dart`
- `test/investor_companion_test.dart`
- `test/investor_dimensions_test.dart`
- `test/investor_navigation_test.dart`
- `test/investor_recovery_experience_test.dart`
- `test/kyc_journey_test.dart`
- `test/kyc_widget_test.dart`
- `test/local_appearance_preferences_test.dart`
- `test/notification_activity_experience_test.dart`
- `test/opportunity_presentation_test.dart`
- `test/profile_privacy_experience_test.dart`
- `test/recorded_transaction_tracker_test.dart`
- `test/router_test.dart`
- `test/ux17_read_safety_test.dart`
- `test/visual/modern_light_capture.dart`
- `test/widget_test.dart`

## IR-01.04 — #211 / #193 / #204

**#211 RETAIN (no port/cherry-pick).** Compare parent vs #211 returned status behind, candidate ahead=0, parent ahead=40, merge base #211 exact SHA. Actual source: participation/shipment_timeline.dart (bb04092b5b77), ShipmentDetailPage and InvestmentDetailPage import and call ShipmentMilestoneTimeline; investment detail reads the pinned holding version and progress/quantities with versionId. Retain test/shipment_milestone_screens_test.dart: multiple shipments, empty/no invented steps, retry/read lease, signout/account switch, pinned revision and Demo no real writes. Do not interpret milestone as settlement or external ETA.

**#193 PORT remaining narrow fixes, DROP whole branch.** Compared all 24 changed-file patches; compare exact parent vs #193 diverged, 2 candidate-only and 106 parent-only commits. Parent top_up_page.dart already has both 48dp account and SWIFT constraints; app.dart already uses InvestorStrings.brandTitle (not #193's brandName spelling). Keep one canonical title, verify login logo semantics matches brand and visual tests' keys. Current screens/auth_pages.dart still uses context.push('/register') at two sites, including reference login, while #193 uses context.go('/register') for login-create-account. Port only reference login transition if the browser path must equal /register, and verify welcome/login back semantics and sign-out redirect (do not blindly change both). Candidate visual assertions login-svg-logo, login-google, login-create-account and absence of old Return to welcome must be reconciled with current capture file. Most #193 remaining edits are braces/unused locals/imports and test lint fixes; review current split files (home, invest, wallet, portfolio, widgets and l10n) rather than replace with pre-split pages.dart. Existing newer strict CI failures must be fixed by foundation/pilot owner, no old analyzer result substitutes. #193's own reported 605 tests/eight visual captures/clean Flutter 3.50.2 analyzer are branch-specific; browser-origin test was not run. Do not close #193 without owner approval.

**#204 DROP duplicate Investor presentation port, retain original branch and reconcile main synchronization later.** #204 compare is diverged (236 ahead, 253 behind); #210 is merged in manual-test with wider quantity projection, API and Demo coverage. Current source proves ListingSummary.dealAmountCents => fundingTargetCents (records.dart 3a2adc56aadd2); ListingProgress.dealAmountCents => expectedCostCents (participation/data.dart 854310417662); Holding.dealAmountCents nullable authoritative parsed field; common_strings.dart names Deal Amount (total planned trade cost). Current Home, portfolio, Details and Invest split source show exact server costs; InvestPage compares quantity version to approved version before new command, historical detail fetches holding version. test/deal_amount_test.dart has six display contexts plus exact mapping tests; preserve #210 shipment_quantities_test.dart and restricted revision-bound read producer, no quantity fabrication. When IR-01.09 syncs main, coordinator must reconcile #204 documentation, backend quantity source/tests and Demo prototype against #210/current source and preserve approved disclosure; no replacing main / historical holding aliases indiscriminately and no new migration, gate or ledger calculation. B01 owns any genuinely missing authoritative producer; #204 remains untouched until separate disposition/owner approval.

## IR-01.06 — baseline matrix, open items and exact evidence

| Evidence | Status / limitation |
| --- | --- |
| Original C0 at f76ca777 | Flutter 3.50.2 offline enforced lockfile, clean analyzer and 14 configuration tests reported; local Flutter loader blocked, zero tests executed there. The owner's Mac **did** run 648 tests successfully on Flutter 3.50.0; not currently a blanket environment block and not pinned-SDK acceptance. |
| Untouched latest manual-test 0042b962 | No push or pull_request workflows returned for exact SHA; previous baseline differs (#211 merged), so no pinned 3.50.2 full suite or before matrix claimed. IR-01.01 acceptance still open; IR-01.05 is separately assigned/not executed. |
| Supplemental [51436065998](https://github.com/shabibmr/shehnat/actions/runs/51436065998) | Exact push SHA 6d1a4765608328bb0587ec19bbe0d9838da43f16 success verified via run metadata; earlier C1 report records clean analyzer, 14 config, 714 Flutter tests, two gallery captures. Not untouched baseline, latest parent, cross-app, owner or release acceptance. |
| Supplemental [51442977912](https://github.com/shabibmr/shehnat/actions/runs/51442977912) | Exact push SHA 8055c245568f300e731024b2ff3e81f2024d7b19 success verified via run metadata. Do not extrapolate to newer changes. |
| **Latest parent [51495524341 / 159141402675](https://github.com/shabibmr/shehnat/actions/runs/51495524341/job/159141402675)** | **Failed** exact e65f8ecb7adf3f18e60b3c0034f7695d4552c645. Checkout logged, pinned 3.50.2, enforced lockfile and architecture/offline config succeeded. Strict analyze failed 3 issues: undefined InvestorCompactPanel in lib/participation/home_page.dart:135:22 and :290:13 (restore canonical import/verify source); deprecated TickerMode.of in lib/widgets/investor_decorative_motion.dart:34:63 (use supported valuesOf semantics). Tests and captures skipped, not passed. Notify/reserve to Batch A/integration owner; this batch must not edit those paths. |
| #213 supplemental runner | Open, no merge/dispatch by Batch B. If later authorized, use exact current baseline and eligible refs after workflow available. Mandatory CI policy unaltered. |
| C1B/C2 | Gallery visual/accessibility, shared UI and Broker compatibility, CO-2 freeze, independent owner pilot review, then main sync; existing 9 art/source candidates aren't runtime acceptance. |
| #217 IR-05.07 | Candidate introduces required idExpiryDate, old server rejects new field and new server rejects missing field. Migration 231 in candidate is unreserved in B01 ledger and overlaps existing migration coordination. Require B01 reservation/contract, PG17+18/API drift, current approved existing-record policy and coordinated app/Admin/Backend release. Existing candidate contains skip-ci historical commit; no CI bypass or rollout authorized. No unapproved migration or credentials. |
| Release obligations | All original 94 tasks/118 IDs/71 screens/18 parents/134 findings and residuals retained. Real staging UAT/auth provider, compliance and financial activation remain independent; no new money policy, no staff-only fallback, no account/session bypass. |

Coordinator handoff: IR-01.01 partial (heads/policy pinned; untouched latest baseline evidence missing); IR-01.02 implementation evidence complete (unique trace set, route/source mapping; acceptance open); IR-01.03 decision candidate complete (all 14 explicit dispositions, selective ports in future authorized streams); IR-01.04 decision candidate complete (#211 retained, #193 narrow port, #204 duplicate drop with future sync); IR-01.06 baseline matrix published and reconciled, acceptance remains open until applicable evidence. Do not tick acceptance boxes. Do not count ports as implemented code. Recheck parent/head and active Batch A file ownership, preserve this document, reconcile canonical register only in coordinator run, and investigate latest CI failure before mandatory checkpoint/owner review. No duplicate tests, build, analysis, screenshots, dispatch, merge, deployment, staging write, live migration or financial activation by Batch B.

## Concurrent Batch A handoff — parent advanced during review

At publication check, #212 advanced to `e66a512b3122dec67c66586a9f37a55b83f1bc72`, one commit ahead of our pinned branch point. Compared exact commit diff and child comparison: Batch A changed 15 files (register, production, tests, gallery); our child contains only this new document, zero path intersection. No rebase or edit of their files. The new parent restores investor_art_panel.dart import in Home and changes TickerMode.valuesOf(context).enabled, addressing all three prior analyzer diagnostics **in source**. It also adds session-scoped route metadata, card funding/risk copy, width-adaptive wallet actions and gallery cases. ReadBloc now invalidates recognized 401/403/404, SessionRevoked, FormatException and snapshot/version conflicts even during a quiet refresh; candidate tests cover these. Thus the read safety PORT decision above narrows to **remaining** gaps: verify invalid_response classification, explicit transient allowlist vs retaining unknown exceptions, superseded pagination flag release and valid stale indication. Do not duplicate the newly implemented logic or tests. Existing #193 registration decision and C0 baseline gate unchanged. No assertion that new parent passed until exact-source CI is verified. At child comparison, one parent-only commit and one child-only commit; new document only. Coordinator should integrate/reconcile both without overwriting source.
