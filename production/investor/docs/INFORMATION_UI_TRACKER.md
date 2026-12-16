# Investor information presentation — UI-01–UI-10

Baseline: manual-test e27e1a5acf23218d2e8287c20691a8737ac7b436. Scope is additive to Batch 12 and PR #188 (UX-01–UX-18), not a replacement. Preserve all original 71 logical screens, 18 parent tasks, 134 findings, backend residuals, authorization, exact amounts, review receipts, locks and release gates.

## Groups
| Group | Scope | Status |
|---|---|---|
| UI-01 | Typed display values, grouped metrics, details, financial rows, event/receipt presentation, layout modes, compatibility and tests | 9a5c040: analysis, 562 Flutter tests, 14 browser tests, Web passed; Android/iOS passed; screenshot capture failed |
| UI-02 | Home and account-wide/loaded portfolio summaries | Candidate: dashboard layout, wallet/hold composition, typed portfolio and settlement metrics, actions and account activity; exact-head acceptance pending |
| UI-03 | Shipments, detail, funding, participation review and outcome | Candidate: semantic opportunity cards, route/funding/terms/operations, review and verified receipt; exact-head acceptance pending |
| UI-04 | Portfolio, investment details, posted settlements and historical versions | Candidate: semantic summaries, responsive holdings, recorded contribution references, operational timeline and settlement detail metrics |
| UI-05 | Wallet, statement, top-up, bank instructions, withdrawal and receipts | Candidate: wallet hold separation, semantic period totals, journal grouping, funding and withdrawal request presentation |
| UI-06 | Equity, capital and Treasury distribution history | Candidate: shareholder scope, capital records, loaded posted distributions, filters and history |
| UI-07 | Profile, bank accounts, KYC and registration | Candidate: structured identity details, verification status, evidence and legal sections, registration and bank history |
| UI-08 | Notifications, documents, account activity and support references | Candidate: semantic notice state, session-bound metadata inventory, consent receipts and activity sources |
| UI-09 | Welcome/login, shell, demo invitation/reset, parity | Candidate: responsive capability-aware authentication, KYC preparation, navigation accessibility and demo disclosure |
| UI-10 | All screen/state screenshots, responsive/RTL/accessibility, exact-head engineering acceptance | Pending |

## Actual router inventory (21 routes; tabs/dialogs are not additional routes)
| Route | Widget | Group |
|---|---|---|
| /welcome | WelcomePage | UI-09 |
| /login | LoginPage | UI-09 |
| /register | RegisterPage | UI-07 |
| /kyc | KycPage | UI-07 |
| /kyc/status | KycStatusPage | UI-07 |
| /home | HomePage | UI-02 |
| /shipments | ShipmentsPage | UI-03 |
| /shipments/:id | ShipmentDetailPage | UI-03 |
| /shipments/:id/invest | InvestPage | UI-03 |
| /portfolio | PortfolioPage | UI-04 |
| /portfolio/:id | InvestmentDetailPage | UI-04 |
| /wallet | WalletPage | UI-05 |
| /wallet/add | AddFundsPage | UI-05 |
| /wallet/withdraw | WithdrawPage | UI-05 |
| /profile | ProfilePage | UI-07 |
| /profile/bank-accounts | BankAccountsPage | UI-07 |
| /profile/documents | DocumentInventoryPage | UI-08 |
| /profile/notifications | NotificationsPage | UI-08 |
| /profile/equity | EquityPage | UI-06 |
| /profile/equity/capital | EquityCapitalPage | UI-06 |
| /profile/equity/treasury | TreasuryProfitPage | UI-06 |

Also cover posted statement query, holding/version filters, wallet statements and journal details, activity panel, investment confirmation/recovery, payment/withdrawal history, legal review and registration validation, demo mode invitation/switch/reset, empty/loading/error/restricted/pending/stale states. Reconcile original 71 logical screens separately; route inventory is not proof of feature completeness.

## UI-01 contract
- Reuse Modern V2 tokens, typography, panel, KPI, money, status, timeline, artwork and material_ui; no new packages.
- Typed display values carry localized label/value and explicit numeric direction; no parsing, inferred currency/sign, arithmetic, synthetic date/status or permission.
- Legacy fact calls remain compatible; non-emphasis facts lose individual outlines; emphasized facts retain contrast treatment.
- Metric groups adapt to available space and large text, with no fixed-height or ellipsis of monetary information.
- Layout modes are opt-in; legacy max width remains 720; authentication 480, form 640, detailed form 800, detail 1000, dashboard/report 1440. Keep scroll and child identity.
- Later groups adopt components at their feature boundaries, preserving server scope, expected/realized distinction, source/date, exact sign and receipts. No destructive rewrite of PR #188.

## Evidence and acceptance
Baseline run 49780543571: analysis, widget tests, browser lock test, Web, Android and iOS passed; screenshot capture failed (mobile and desktop); prior evidence cannot accept this candidate. Flutter SDK unavailable in current local execution environment. New semantic component tests must pass on actual CI. Do not claim visual acceptance until candidate screenshots are generated, inspected and approved; do not overwrite approved goldens. Test 320/390/768/1440 widths, both themes, RTL, enlarged text, exact monetary strings, source/scope, focus/semantics and all states. No CI bypass, merge, deployment, staging writes or financial activation.

## UI-02 implementation evidence
- Baseline CI 49785364397: 562 Flutter tests and 14 browser lock tests passed; Web compiled. Candidate capture failed mobile obscured checkbox and desktop reset dialog. Center and verify hit-testability before tapping, assert risk acknowledgement and confirmed receipt; keep reset dialog assertion and all 21 routes. No golden acceptance claimed.
- Concurrent draft PR #188 head 1c8d6ec0: greeting and wallet hold inner paired group edits retained in its own branch. This change preserves the original hold inner block and changes its surrounding layout, not the concurrent patch. Reconcile shared page file before integration; no merge authorization.
- Dashboard uses explicit page scope, original BigInt totals, no exposure/profit reinterpretation, account count and loaded disclaimers, status navigation and operational-date warning. Posted settlement reconciliation gate and history suppression retained. Missing activity amounts stay absent; no invented zero. Quick actions retain access predicate. New display labels use current English copy; extract additional localized labels during UI-10/localization (no translation approval inferred).

## UI-03 implementation evidence
- UI-01 exact-head 9a5c040, workflow 49785364397: Android 153378883671 and iOS 153378883405 both passed; 562 Flutter tests, 14 browser tests and Web passed; mobile and desktop visual capture failed. UI-02 run 49786868091 still executing when this candidate was prepared; no screenshots available. Do not mark either group visually accepted.
- Shipment discovery uses responsive two-column cards at wide widths and one column for compact/large text; retains search, filter, pagination, empty and error behavior. Live funding is shown only where the existing authorized read is available. Detail uses separate approved funding, approved terms and current operational projection groups. Expected values are not realized returns; recorded expenses/sales are shipment-wide, not investor payouts. Existing risk, missing information, shareholder and eligibility notices retained.
- Participation review remains pinned to the same command, acceptance, session, authorization, idempotency and recovery path. Verified receipt is rendered only in ParticipationSucceeded, with original pending amount, actual contribution and journal IDs, submitted revision references and replay notices; no fabricated timestamp. All financial gates unchanged.
- PR #188 head 412f82d0 modifies Home greeting/hold composition and other UX files. Shared pages.dart is touched, but the new edits are outside its Home hunks. No merge, cherry-pick or replacement of concurrent work. Integrate with explicit review later.
- Update existing UI-02 tests to assert exact label/value association in semantic metrics; add shipment operational projection regression. No acceptance claimed until actual results. Existing localization gaps retained; new labels use the current English terminology and require localization reconciliation.

### Confirmed UI-02 CI failures and corrective candidate
Exact-head dc89baa, run 49786868091, job 153386552060: analysis passed; Flutter 556 passed / 6 failed (localization guard, operational completion text, posted statement presentation and three dashboard metric assertions). Browser/Web/visual steps were not reached. Corrective code moves new copy to the Investor locale boundary and assertions verify exact label/value association, retained warning and history conflict hiding. UI-03 operational projection assertions retain both separately scoped expected margins. No claim of a successful rerun; verify exact new HEAD. Full visual acceptance remains open. No changes to localization guard itself.

## UI-04 candidate and integration boundary
- Account-wide versus loaded summary preserved with exact BigInt net capital; filtering never changes account totals. Holding cards remain keyed by listing and version, with existing status query, pagination and navigation. Detail uses historical version in both reads and refresh, exact capital/refunds and actual contribution/journal references.
- Recorded shipment milestones only (no invented future milestones), optional collection values remain omitted when missing, recorded shipment-wide amounts are not personal payouts. Settlement history remains hidden on conflict, signed profit/loss and posted capital remain distinct from payout. Regression assertions cover huge exact-cent totals, filtered scope, optional collection values and statement conflict.
- PR #188 at a70c5565 now rewrites Home, including session-bound HomeNextAction, HomeWalletOverview, HomePostedOverview, active holding history reads and notice. Shared pages.dart conflict is substantial; this candidate intentionally leaves its Home edits untouched. Integration must preserve both semantic summaries and new session/eligibility guards, version-scoped active reads, notice and navigation, reconcile its tests and keep both branches. No merge performed.
- UI-02 dc89baa iOS passed; Android still running at last observation. UI-03 exact-head run 49788283562 pending at inspection. No screenshot artifacts available; UI-01–03 visual acceptance remains open. This group is a source candidate, not acceptance.

## UI-05 implementation evidence
- Wallet keeps the signature ledger KPI and currency, source, unknown date and separate holds; period totals show authoritative opening/credits/debits/closing, journal count, UTC as-of and snapshot, without altering exact-cent reconciliation or export eligibility. Filter/date controllers, keys, retry, pagination, and export callbacks unchanged. Journal rows preserve original ledger amount/source/date with details grouped under each record.
- Top-up: beneficiary/account/SWIFT instructions retain selectable identifiers and existing initiation/read/session conditions. History and open/reference receipts distinguish recorded request status from wallet credit. Withdrawal review preserves exact input and verified bank identity, current hold/approval warning, existing cubit and recovery callbacks. Receipt contains actual request identity/status, no invented amount or timestamp. No payout finality inferred.
- UI-02 Android and iOS both passed at dc89baa; Flutter 556/562 and visual steps not reached. UI-03 run 49788283562 had no jobs at inspection; UI-04 run 49788836454 executing. No new screenshot acceptance. PR #188 a70c5565 Home rewrite remains separate; UI-05 edits outside its Home replacement; integration still open. Full exact-head acceptance required.

### UI-04 exact-head analysis correction
Run 49788836454 job 153391545565: strict analysis failed on unnecessary null comparison/dead code (lastContributionAt is non-nullable) and prefer_if_null_operators in the test helper. Both code sites corrected; no analysis exclusions or guard changes. Tests and screenshots were not reached. UI-05 open transfer uses its existing status explanation to avoid duplicate request-history status labels. Reverify actual latest HEAD.

### PR #188 Home safety reconciliation (partial)
Ported current-auth/session and scope-closed Home guards, current access account identity check, wallet-ready/nonrestricted withdrawal shortcut, and version-specific progress reads and refresh from PR #188 head a70c5565 into the semantic Home layout. Both branches remain intact. This is not a merge: companion header, next-action presentation, privacy toggle, recent notice and bounded preview design still require integration review and test reconciliation. Existing disabled shortcut behavior is retained rather than hiding controls. Verify actual current-session and historical regression results before acceptance.

## UI-06 implementation evidence
- Equity access/statement/capital cubits, generation checks, 403 refresh, cursor order, exact cents and capability flags are unchanged. Dashboard and filtered history use loaded-only totals; no inferred valuation or ownership percentage. Treasury and Reserve Fund platform balances/allocations are explicitly unavailable from the shareholder statement. Capital record is administration-recorded, not a wallet ledger balance. Signed capital entries retain effective and recorded timestamps and actual entry IDs. Distribution rows retain actual posted timestamp and immutable distribution/journal IDs; no external payment inference.
- Existing UTC date/reference filters, order, cursor continuation, denial/refresh behavior retained. Regression asserts exact loaded amount, count, posted date and reference identity. UI-06 is a source candidate, not accepted.
- At initial inspection: UI-04 iOS passed, Android still running; UI-04 analysis failed previously and corrections are committed. Runs 49789684543, 49789459344, 49788283562 have no jobs available yet. No candidate screenshots available. Prior UI-02 native successes retained; no visual acceptance claimed.

### Home reconciliation candidate against PR #188 dd5280a7
Ported companion greeting and deterministic next-action classification with its exact copy, scope-keyed wallet privacy/unknown/restricted state and wallet navigation, active loaded holdings preview bounded to three with version-specific progress, latest recorded inbox delivery, and unauthorized shortcut omission. Kept semantic portfolio and posted metrics; independent posted totals remain visible when history is unavailable, and actual ready history uses existing agreement gate. Retained UI-02 exact financial assertions and adapted PR #188 Home persona/privacy regression to shared semantic widgets. Source-level Home reconciliation only; combined CI and screenshot acceptance pending. PR #188 remains open and unchanged, including later discovery-specific UX changes; no broad merge performed.

### Exact-head UI-05 CI failure correction
Run 49789684543 job 153396628229: strict analysis passed, Flutter 553 passed / 10 failed. UI-04 Android and iOS passed. Real wallet ExpansionTile/ListTile ink assertion fixed by adding transparent Material directly around the tile inside decorated journal panel. All ten failure cases addressed: receipt identity and category/funding/logistics/journal metric assertions now verify exact structured content; full 18-screen journey centers and checks opportunity action hit-testability before tap; wallet route, export and demo tests share the Material fix. Existing authorization, settlement, receipt, export and full route assertions preserved. Equity walkthrough assertion updated for structured recorded capital summary. No successful rerun claimed; no screenshots generated by the failed run.

## UI-07 candidate
Profile identity uses typed detail rows and separates editable display name; KYC retains exact fields, evidence, corrections, submission/recovery, review and consent events while grouping identity, residential, evidence and legal sections. Status page retains recorded revision and decision reason, no inferred approval. Registration remains provider-bound, with explicit legal/verification distinction. Legal preview/immutable receipts retain actual revision/body/hash/IDs and existing load callbacks. Bank records display masked suffix, actual status/default/reason and recorded review history; add/remove/default and upload security unchanged. Profile regression checks exact identity label/value and visible values. PR #188 02cfb95d has overlapping profile/KYC/auth sources and participation work; no replacement of its branch; combined non-Home integration still outstanding. No successful latest CI or screenshots claimed.

UI-07 bank widget assertions retain the masked suffix/status/branch association within the same metric group and the exact rejection reason, along with existing removal, pagination and authorization tests. Source-level adaptation; latest run has not verified execution.

## UI-08 candidate
Exact-head UI-07 run 49791877184: Android/iOS passed; strict analysis failed only on Home line 55 curly-braces lint, corrected here without exclusions. UI-05 native builds also passed; previous ten test corrections still unverified. No screenshots available. Notifications retain server unread count, exact delivery/read timestamps, acknowledgement and cursor behavior with current-session render guard. Document inventory reconciles PR #188 consent preview, current-session guard and metadata scope with structured expandable records; no evidence download or fabricated verification. Account activity retains semantic signed amounts, no amount on inbox notices, PR #188 payment disclaimer and source navigation. Ledger history and verified request receipt presentation remain from UI-03–05. Tests assert exact read state, delivery and acknowledgement controls, signed amount and no invented inbox amount. Full exact-head acceptance pending. PR #188 unchanged; other overlapping KYC/auth/participation changes remain to reconcile.

## UI-09 candidate
UI-08 first run 49793948802 failed undefined copy in notification route, corrected in 3035a278; successor 49794026016 reached Flutter tests, no final results at inspection. Reconciled PR #188 eaffa0312 capability-aware welcome/login/recovery, provider-bound registration, token clearing, responsive shell measured label fit and compact caption; kept existing canonical navigation labels for compatibility pending combined visual acceptance. KYC preparation stepper and evidence/recovery guidance are presentation-only; existing review uses typed detail rows and current-session guard. Participation retains semantic receipt/amount and ports stale fresh review acknowledgement reset, exact account/listing and access binding, pinned recovery review and closed scope guards; broader PR #188 participation and portfolio presentation remains separate. Demo banner reinforces synthetic scope; storage/engine/reset/sign-out unchanged. Ported auth, navigation and KYC preparation tests. No merge, deployment or financial activation. Exact-head engineering and actual screenshots pending.

### UI-08 acceptance readback and residual fixes
Run 49794026016 investor job 153410604667 passed strict analysis and 566/569 Flutter tests. Remaining failures: route walkthrough and equity history Material/ListTile rendering assertion; demo sweep duplicate capital-scope disclosure. Corrected transparent Material around the equity sort switch and removed duplicated capital and filter scope text (original disclosures retained). No tests weakened. Earlier ten failure cases no longer appear in failing set, but the full walkthrough is still failing for a different reason. New UI-09 combined candidate requires full exact-head CI and screenshot inspection.

## Independent design reset — owner direction
No further source is imported from PR #188. Reimplemented authentication, navigation and Home identity/next-action presentation using the manual-test semantic system; restored our UI-07 KYC implementation with current-session and recovery guards. Existing preparation component rewritten independently; original branch and prior history retained. These are candidate changes, not engineering or visual acceptance. Document inventory and remaining previously imported Home presentation/test/copy provenance require follow-up audit. No merge, deployment or financial activation.

Independent UI revision continued: rebuilt document inventory without imported presentation code, integrated our own KYC preparation and section navigation, preserved current account and evidence guards. Corrected known six test failure mechanisms from 49795603583 (574/580), maintaining real interaction and validation assertions. Screenshot capture now runs in its own required manual-test job, preserving partial diagnostic images even on failure without bypassing engineering or native acceptance. Exact-head CI and human screenshot review still pending. No further PR #188 source reads or imports.

### Independent provenance audit
Inspected only manual-test commits a43626ea, 90df6f0b, 8a10a061e and ec37a5f3 and the current tree. Prior full-file imports in auth, shell, KYC and document inventory have been replaced; remaining Home action presentation now rebuilt with account-scoped semantic controls. Reauthored account/verification/document explanatory copy and removed shadowed duplicate extension getters. Kept established generic labels and independent security contracts. Added own regression for authoritative nonzero posted totals with empty legacy history. Prior 49795603583 native jobs both successful; latest 49797948803 queued/running at audit. No actual screenshot artifacts at initial inspection. Earlier behavioral regressions retained, not treated as imported production components. No PR #188 source retrieval. Exact-head CI and visual acceptance outstanding.

### First actual visual evidence — independent revision 09fdb10
Run 49797948803 visual job 153423254614 passed, artifact 16999591143 downloaded and decoded: 54 PNGs, 27 mobile (390x844), 27 desktop (1440x1000), routes 01–21 plus states 22–27. Reviewed all captures via contact sheets. Blocking defects: unreadable primary summary/receipt amounts and desktop rail labels (black Ahem glyph blocks), missing Material icons, debug banner over demo text, crowded input labels/controls (top-up, withdrawal, registration, wallet filters, equity filter), duplicate demo guidance. Independent Home action rewrite already removed duplicate text. Investor-only theme now fills missing typography roles and explicit rail label fonts; capture harness loads MaterialIcons and Roboto fallback from bundled font, disables debug banner, spacing corrected and beneficiary dropdown permits wrapped item heights. These are corrections to confirmed visual defects, not an acceptance claim. Re-capture and inspect exact-head artifacts; mint/large-text and offscreen scroll-state review remain outstanding. No shared package or financial logic changes.

Run 49797948803 engineering job 153423254929: strict analysis passed; 579/580 Flutter tests passed. Only keyboard traversal test failed at missing widget lookup. Added explicit compact navigation focus group with directional arrows and Home/End, preserving existing tap and route behavior; test now fixes viewport, traverses actual keyboard focus and asserts destination changes. Added typography regressions (both brand themes) and 2x-text Mint summary candidate captures; no successful execution claimed. Exact-head engineering/visual acceptance remains required.

### Extended visual coverage
Verified baseline artifact 16999591143 remains 54 captures. Baseline mobile wallet/top-up/withdrawal/profile/bank/documents initial views omit lower history/form content; no newer visual artifact was available for 49799380718 or 49799153603 at inspection. Added overlapping 80%-viewport actual scroll captures for 16 account/financial routes and contribution review/receipt, both viewports, with explicit bottom-reached assertion and restoration of initial offset. No approved golden replacement or production change. Prior 49797948803 iOS completed successfully; Android release compile still running at readback. New captures require execution and inspection. No PR #188 access.
