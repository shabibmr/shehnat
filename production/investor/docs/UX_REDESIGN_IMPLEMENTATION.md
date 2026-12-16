# Investor user-centric experience implementation

Design baseline: manual-test b47e1b5668fae603325da109dc0b9503099ec044. Scope: frontend only.
The original 71 logical screens, 18 INV parent tasks and 134 findings remain canonical in the existing navigation specification, TASKS.md, LOGICAL_SCREEN_RECONCILIATION.md, B12_SCREEN_AUDIT.md and FINDINGS_REGISTER.md. This tracker adds UX work and does not change their dispositions. Original logo, API contracts, migrations, financial rules, authorization and deployment gates remain unchanged.

## UX-01 — Product personality and design principles

| ID | Implementation evidence | Acceptance remaining |
| --- | --- | --- |
| UX-01-01 | InvestorStrings welcome copy, capital-loss warning and trade journey language | Product/compliance copy review; Arabic review |
| UX-01-02 | Preserve original trackers; scope and group register below | Reconcile latest integrated main at final gate; individual screen acceptance |
| UX-01-03 | CompanionStatus and localized account/status messaging, existing receipt and recovery semantics retained | Exact-head tests, device review |
| UX-01-04 | Current-account greeting and deterministic verification guidance in Home; contributions after refunds and reserved withdrawal wording | Home persona and full responsive acceptance in UX-06 |
| UX-01-05 | Regression tests for identity, status, capital risk and compact text; visual protocol below | CI, screenshots, compliance/design acceptance |

All five tasks have implementation or planning evidence in this candidate; none is marked engineering-accepted. Existing routes and commands are unchanged. The existing legal agreement and authentication flow is retained. No unsupported language or feature is enabled.

## Voice and state matrix

- Personal greeting only from matching current account and owned party. Loading, unavailable and identity change must not expose previous account data.
- Verification: distinguish incomplete, pending review, correction, rejection/restriction, and approved but inactive. Existing authorization remains decisive.
- Money: contributions after refunds are not present asset value or outstanding capital; posted profit/loss only from authoritative allocations; no new financial computations.
- Request received, proof submitted, verified credit, approval and confirmed external payout are different outcomes. Keep existing receipt validation and replay handling. Unknown outcome means recover the saved command, not submit a new one.
- Trade stages must derive from recorded server information. No invented operational status, ETA or investment projection.
- Plain and respectful language; risk copy visible before participation; never suggest guaranteed returns. Preserve approved legal content and exact revision acknowledgements.
- Synthetic examples must be visibly labeled, never use real investor details, and stay separate from live data.

## Design and test protocol

Use existing Light/Mint tokens, original PNG and Dimensions geometry. Transparent illustration backgrounds; all large art alpha-transparent. Right-align financial figures with tabular numerals; use balanced logical start/end groups, wrapping at narrow widths/200% text. One dominant action, no gamification, no decorative financial charts. Record exact revision, fixture, platform, viewport, locale, theme, accessibility text scale, screenshot and reviewer. Never represent conceptual layouts or synthetic fixtures as real account evidence.

## Remaining groups

| Group | Scope | State |
| --- | --- | --- |
| UX-01 | Personality and design principles | Candidate; acceptance pending |
| UX-02 | Design system and Dimensions | Investor candidate; shared concurrence and acceptance pending |
| UX-03 | Navigation and adaptive shell | Implementation candidate; acceptance pending |
| UX-04 | Welcome and authentication | Implementation candidate; engineering acceptance pending |
| UX-05 | Guided verification | Implementation candidate; policy, scanner and acceptance pending |
| UX-06 | Personalized Home | Implementation candidate; exact-head and persona UAT pending |
| UX-07 | Explore | Implementation candidate; exact-head acceptance pending |
| UX-08 | Participation review | Implementation candidate; exact-head acceptance pending |
| UX-09 | Investment journeys | Implementation candidate; exact-head acceptance pending |
| UX-10 | Wallet | Implementation candidate; exact-head acceptance pending |
| UX-11 | Notifications and activity | Implementation candidate; exact-head acceptance pending |
| UX-12 | You and local preferences | Implementation candidate; exact-head acceptance pending |
| UX-13 | Equity | Implementation candidate; unsupported screens and acceptance retained |
| UX-14 | Guide and learning | Partial candidate; editorial approval and further contextual entries pending |
| UX-15 | Simulator and demo | Implementation candidate; isolation and device acceptance pending |
| UX-16 | Language, RTL, accessibility, appearance | Partial candidate; Arabic, shared copy and device acceptance pending |
| UX-17 | Motion, performance and recovery | Partial candidate; shared read safety and measurements pending |
| UX-18 | Visual regression and usability | Partial candidate; actual acceptance pending |

Execute whole groups, preserve original requirements, and record source and exact CI evidence. No skipped checks count as passes. Follow AGENTS.md and CI_POLICY_V2.md; do not merge, deploy or activate gates. No staging writes.

## UX-02 — design foundations (Investor-owned candidate)

Source: comprehensive Investor Experience Specification §6 and UX-02. Coordination request: PR #188 comment 7768241009. Original shared package remains byte-identical on this branch. No competing shared-package file changes found in the returned 16 open PR file lists. B01 PR #152 is merged; package-owner approval remains unverified.

| Task | Evidence / outstanding |
| --- | --- |
| UX-02-01 | Original logo Git blob 4e8833398e2ad1c2afd78afbff9cf63ad77b1934; 12 original SVG assets retained. |
| UX-02-02 | Original painter and SVG polygon/ellipse counts agree (8/28/11/12/9/7/31/8/6/8/14/6). No full-canvas rect in sources. All 12 shape sequences, fill colors, coordinates and light contour values compared at 5b2feeff: zero mismatches. Rendered parity pending. |
| UX-02-03 | InvestorDimensionsPalette: Light/Mint and explicit signature contrast roles. Existing shared art still uses original fixed fills; shared refinement awaits concurrence. |
| UX-02-04 | 28 new art concepts, transparent 120-unit vector geometry, original commodity painter retained and transparent; new categories wired into CommodityArt. Demo invitation flat token surface; original transparent ship retained. New art visual/alpha golden acceptance pending. |
| UX-02-05 | InvestorMoneyText, InvestorPairedGroup, InvestorMoneyFact, InvestorLedgerRow/Kpi and Home holds integrated. Exact cents, signs, source/time retained. Shared MoneyRow/Kpi/Fact and other screen migrations still pending. |
| UX-02-06 | Original ShehnatLogo and asset unchanged. Rendered logo contrast, lockup/device acceptance pending. |
| UX-02-07 | Widget gallery for all original/new art, enabled/disabled/signature variants, commodity fallback, precision and responsive paired layout; executed acceptance pending. |

UX-01 and UX-02 remain candidates. Existing main-only PR workflows do not automatically run against manual-test. Existing disconnected manual-test evidence workflow supports dispatch but this connector has no dispatch action. No policy or workflow edits; local Flutter SDK unavailable. Require actual exact-head analysis/test/build evidence before acceptance. No backend, API, database, finance gate or deployment changes.


## UX-03 — navigation and adaptive application shell

Source: comprehensive design specification UX-03 (six tasks). Existing router source remains byte-identical: no alias route, redirect, query, branch order or authorization edits. The runtime document inventory route was missing only from the catalogue.

| Task | Candidate evidence |
| --- | --- |
| UX-03-01 | 18 investor + 3 equity destinations reconciled in screens.dart and NAVIGATION.md. 71 logical product screens remain separate. |
| UX-03-02 | Dedicated localized shell labels: Home / Explore / Investments / Wallet / You. Existing screen-specific copy and route paths retained. |
| UX-03-03 | Original Dimensions, selected rail/bar treatment and measured label fit. Compact text fallback and large-text selected rail caption retain five accessible controls; existing safe-area behavior retained. |
| UX-03-04 | Original StatefulShellRoute.indexedStack, goBranch reselect behavior, versionId/group/statement query forwarding unchanged. Widget regression added for tab switching and branch stack preservation. |
| UX-03-05 | Existing signed-out, registration, bank, equity and wallet redirect contracts retained. Actual browser reload and device back validation not executed. |
| UX-03-06 | Adaptive tests cover phone/tablet/desktop, 200% text, RTL, focus and selected state. Execution pending. |

Coordination comment 7768241009 has no response as of this inspection; shared UX-02 modifications remain blocked. UX-01/02/03 exact-head Flutter acceptance unavailable: no recorded runs; manual dispatch unavailable through connector; no workflow modifications. All remain unaccepted candidates.


## UX-04 — Welcome, authentication and onboarding

Specification UX-04 six implementation tasks; AUTH-01–06 and REG-01. Original provider, session fencing, eligibility, registration recovery, router and legal revision receipt code remain unchanged.

- Startup and Welcome: adaptive single/two-column layout, original logo and transparent shipment illustration, capital-risk copy before entry, responsive trade steps, loading announcement.
- Provider entry: capability-based Google, eligible registration and development-only buttons; unconfigured repository cannot advertise a usable method. Existing developer credential guard retained; credential field cleared after submission.
- Registration: original names only, matching identity, bounds aligned with existing AuthBloc, ephemeral controllers, legal consent explicitly deferred to actual identity verification, no new acceptance claim.
- Session recovery: shared sanitized error and existing retry events; logout-pending state disables alternative sign-in and registration commands. Ambiguous registration uses existing eligibility recheck rather than new endpoint.
- Regressions: capability, cancellation, registration validation, identity change, narrow/wide text and prior UX-03 walkthrough label changes. Existing AuthBloc concurrency and provider tests retained; no tests executed in this environment.
- Gated methods and POL-01 retained. Actual provider configuration, signed device UAT, legal/compliance review and all platform acceptance outstanding. Coordination comment 7768241009 still unanswered; no shared edits. No exact-head CI runs or authorized dispatch tool found.


## UX-05 — guided identity verification

Source: comprehensive specification UX-05; REG-02–12 plus PROF-DOCS. Inspected actual KycDraft required fields, country/type values, repository clean scan and exact submission receipt checks, KycBloc revision recovery and existing owner-scoped document/consent readers. Seven implementation tasks:

| Task | Candidate / residual |
| --- | --- |
| UX-05-01 | Existing required fields and evidence audited; no additional data fields, bank step or digital signature. POL-02/03 remain open. |
| UX-05-02 | Five preparation sections plus review; in-memory progress and scroll navigation. Presence indicator is not validation; KycDraft.payload remains decisive. Existing revision prefill reset retained. |
| UX-05-03 | File constraints, explicit clean-scan selection/reuse, request processing and refresh-before-retry guidance. Existing picker fencing, scan receipt and evidence distinctness unchanged. Real scanner UAT pending. |
| UX-05-04 | Published English document revision identity, explicit unchecked consent, selected-for-submission language. Existing legal payload and review validation unchanged. |
| UX-05-05 | Returned reasons and participant comment reader retained; correction CTA, validated submission reference/version and status navigation. Inventory remains metadata only; optional existing consent receipt reader, no signature or historical document reconstruction. |
| UX-05-06 | Session guard before publishing form/inventory, existing late picker and reload-required controls retained. No persistence added. |
| UX-05-07 | Three preparation model tests plus guided-section widget regression; existing revision, revoked access, legal, scanner, comment and receipt tests retained. Tests not executed. |

No new backend/API contracts, migrations, shared UI files or auth/financial gate changes. Existing source repository, KycBloc, KycDraft, legal and receipt reader implementation preserved. UX-02 concurrence comment 7768241009 still unanswered. No exact-head workflows or local Flutter tooling; all acceptance pending.

Follow-up UX-05: grouped frozen review values by personal/address/financial/evidence/legal section, and distinguished an individual selected clean scan from the complete two-scan preparation step. Progress wording explicitly counts entered values and selections, not validated completeness. No command or receipt behavior changed.


## UX-06 — personalized Home (DASH-01–07)

Specification §8 and UX-06: ten personas, seven tasks. Source inspection of existing wallet, portfolio, posted summary, holding revision, progress and four-category account activity contracts. No new endpoints or financial arithmetic other than existing exact contribution-minus-refund calculation.

| Task | Candidate / residual |
| --- | --- |
| UX-06-01 | Session and account identity first, non-active party restriction before KYC, deterministic next-action classification. |
| UX-06-02 | Greeting retained; verification/status/corrections/refresh or permitted read navigation. Demo synthetic banner and exit; authorized ownership link. |
| UX-06-03 | Exact wallet, holds, contribution/refund and posted allocation totals with explicit scope, no NAV or exposure inference. In-memory wallet-only privacy keyed to FinancialScope, not persisted. |
| UX-06-04 | Active/completed/cancelled shortcuts retained. Up to three loaded active holding rows, version-specific progress and recorded stage/time, no invented dates. Listing completion is not settlement. |
| UX-06-05 | Four-category activity retained; latest delivered notice metadata and inbox navigation, existing wallet preview; right-aligned exact event money. |
| UX-06-06 | Panel-level reads and recovery retained; unknown wallet not zero; posted summary independent of history; current access before wallet actions. |
| UX-06-07 | Ten-persona deterministic unit regression plus unknown/partial and stage label regressions. Real visual/device, end-to-end persona, timing and exact-head engineering acceptance outstanding. |

Shared coordination 7768241009 unresolved. No Flutter SDK or dispatch access; no executed tests. No API/backend/database/shared package modifications. POL-17 remains deferred. Source stage meanings verified against docs/production/trade-management/SHIPMENTS.md; no new stage calculation.

UX-06 follow-up: explicit AccessReady import; verified party status vocabulary in migrations 002/041; withdrawal navigation uses its independent options contract, not the investment execution flag. Unique next-action/notice/holding labels retain existing regression selectors; latest notice UTC formatting; exact-revision active progress refreshed explicitly. Added two Home widget regressions for wallet amount removal/restoration and unverified commands. Tests remain unexecuted. No code changes to migration or withdrawal rules.


## UX-07 — opportunity discovery and details

Reopened comprehensive specification UX-07 and SHP-01–10/SHP-11 entry. Actual approved catalogue has name/category/countries, target, min, cycle, expected listing sale, percentages, stage and shareholder disclosure; detail adds approved version, status, funding amounts, route names and rule revision. Current funding and progress are independent reads. No counterparty identities, quantities or download contract.

| Task | Candidate / residual |
| --- | --- |
| UX-07-01 | Existing approved fields and independent funding/progress identity checks audited. |
| UX-07-02 | Category-first whole-word transparent art, generic fallback, paired route/min/cycle and visible risk. |
| UX-07-03 | Existing live search, compact categorical sheet apply/reset/cancel, wide toolbar; unchanged debounce/pagination. |
| UX-07-04 | Detail hero, exact approved revision, prominent risk; distinct terms, projection, funding, commodity and unavailable counterparty/document sections. |
| UX-07-05 | Listing-level projections separate from personal returns; recorded operational plan only, no tracking or payout ETA. |
| UX-07-06 | Catalogue funding explicitly unknown until authorized on-demand read; exact ratio unchanged, invalid/oversubscribed unavailable. |
| UX-07-07 | Five regressions (mapping, ratio, filter/funding, direct detail, narrow RTL); existing filter and Home amount test selectors reconciled. Not executed. |

Policy-specific risk/fees, quantities, documents and counterparties remain residuals. No new data or authorization; existing SHP-11 review/command rules unchanged. Shared coordination 7768241009 unanswered. No local Flutter or dispatch. No backend/API/database/shared package/workflow changes.

UX-07 source follow-up: corrected unmatched responsive-test delimiter identified by readback; keyed the Home detail lease by listing ID to keep reordered catalogue entries from retaining the wrong listing read. Flutter execution remains outstanding.


## UX-08 — investment review and confirmation (SHP-11–15)

Specification six tasks, inspected actual ParticipationContext, ParticipationBloc, exact cents validator, pending store and receipt decoder. No monetary rules or mutation contracts changed.

- UX-08-01: immutable reviewed listing/rule identity and existing independent limits audited.
- UX-08-02: exact USD input guidance and paired current wallet/remaining/minimum display; retain exact remainder exception and original validator.
- UX-08-03: grouped reviewed/requested debit and amount, exact version and rule, profit allocation terms only if matched, no itemized fee or payout inference; unchecked acknowledgement for new review retained.
- UX-08-04: stale revision revokes acknowledgement; current account/access and read identity checked at dispatch UI boundary; processing-only screen, no duplicate/alternate action. Existing locks and server preflight unchanged.
- UX-08-05: recorded contribution rather than listing-funded status; validated contribution and journal references, submitted revision (not legal receipt), historic/legacy recovery navigation unchanged; separate unresolved recovery copy and original amount/key.
- UX-08-06: four new widget regressions for exact cents/limits/unchecked review, stale revision restoration, delayed response and single command, blocked legacy recovery. Existing duplicate, timeout, malformed receipt, permission and session tests retained. Not executed; no executable acceptance environment.

Shared coordination 7768241009 unanswered. Exact-head CI absent. No new financial calculations, funding methods, legal documents, backend/API/database changes or shared edits. Itemized fees and investment-specific disclosures remain policy/data residuals.

UX-08 follow-up: recheck current session before read-state and receipt rendering; legacy pending review cannot fall back to current draft terms. Read failure includes safe unresolved-outcome guidance. No new recovery path or mutation.


## UX-09 — portfolio and investment journeys (partial candidate)

Specification UX-09-01–06: INV-01–08, DASH-02–06, SHP-07. Audited actual shipment stage documentation (0 funding, 1 goods purchased, 2 loaded, 3 at sea, 4 customs cleared, 5 goods sold; 6 is settlement outcome, not a shipment step), milestone read records, holding identity, portfolio summary and posted-return snapshot agreement. Existing active/completed/cancelled grouping, approved schedule distinction, exact refund totals, historical version navigation and snapshot conflict handling retained.

- Investor-only recorded journey widget displays actual records only, raw timestamps and unknown stages, with no inferred completed steps or settlement. Integration into participation/pages.dart awaits overlapping write-set coordination with #163/#139.
- Portfolio overview and posted statement now use trailing-aligned tabular monetary facts preserving existing localized exact-cent copy; original independent summary/history and conflict behavior retained.
- Three new candidate widget regressions cover sparse/unknown milestones, empty milestone history and zero payout/loss with historical version and snapshot drift. Existing portfolio refund and grouping tests retained. No test execution available.
- Shared UX-02 concurrence 7768241009 remains unverified. Exact-head #188 PR/push/dispatch runs, check runs and combined statuses empty at 02cfb95d; no supported dispatch action or Flutter runtime. No shared package, shared page, localization, backend, API, database or financial change. UX-09 not complete; UX-10–18 remain pending.

UX-09 follow-up: correct false no-posted-settlements copy when authoritative count is nonzero but the legacy history read is empty, and avoid an empty-account assertion when history includes rows. Keep original summary/snapshot agreement and read contracts. Money alignment is physically right in RTL. Added three candidate regressions for empty partial history, exact historical navigation callback and RTL money alignment. Direct narrow integration concurrence requested on #163 comment 7770602116 and #139 comment 7770603192, linked to #188 comment 7770380287. No shared page/localization/package edits. No Flutter/Dart executable or supported dispatch; exact-head engineering acceptance remains outstanding. UX-09 remains partial.

UX-09 owner-authorized integration: #188 comment 7770803322, notified #163/7770804224 and #139/7770805135. Refreshed competing changed-file inventories; prior actual patches #163/#139 did not change InvestmentDetailPage's intended milestone block. Wired RecordedInvestmentJourney only to existing shipment.milestones in InvestmentDetailPage, retained original collection/schedule, scope/version/refresh/route contracts, and added exact existing contribution-after-refund and listing status presentation. Portfolio card and shipment-wide monetary facts use existing exact-cent formatting with right alignment. Added route-level historical-revision, sparse/empty milestone and no-write regression in the dedicated UX-09 test file. UX-09 implementation candidate now integrated; engineering, visual/device and policy acceptance remain pending. UX-02 shared package request not authorized. No competing branch, API, backend, database, command or gate changes.


## UX-10 — wallet and transaction tracking (partial candidate)

Specification UX-10-01–07, WAL-01–11, REG-07, DASH-01. Existing data/command boundaries retained: wallet ledger and separate holds, top-up capability plus validated instructions, owned bank status/version, withdrawal receipt/internal hold and exact saved-intent recovery, authoritative period totals and snapshot. Open #163/#144/#135 modify wallet_statement_view.dart, wallet statement BLoC and associated tests; #163/#139 modify participation/pages.dart. Owner's 7770803322 authorization is UX-09 only.

- UX-10-02/03: existing wallet signature/holds retained; independent statement totals and withdrawal balance presentation use exact-cent right-aligned InvestorMoneyFact. Full wallet privacy, net journal detail and shared statement screen refinement remain pending.
- UX-10-04/06: Investor-only RecordedTransactionTracker integrated into deposit and withdrawal history, using only current server status, hold and evidence. No inferred intermediate steps or successful external payment. Existing instructions, proof, bank selection, review, locks, receipt and saved-intent recovery unchanged.
- UX-10-05: masked bank list artwork reflects recorded verification status, preserving existing labels and actions.
- UX-10-07: three candidate regressions for exact large cents/legacy credited caveat, held approval versus paid without receipt, and disabled deposit controls with history. Existing recovery and account scope tests retained; not executed.

Remaining: complete UX-10 wallet and journal integration after bounded concurrence, then full acceptance. No shared package/localization, backend/API/database or financial activation changes. UX-11–18 remain pending.

UX-10 bounded owner authorization #188/7770935773; notified #163/7770936657, #139/7770937562, #144/7770938468, #135/7770939307. Refreshed all open PR changed-file inventories before edits. Wallet balance privacy is a local display-only state keyed by current FinancialScope; balances and both holds are removed from the widget tree when hidden, withdrawal restriction remains visible, statement and commands unchanged. Existing read bloc, refresh, filters, pagination, period/export gates and account scope retained. Expanded journal now displays exact signed net cents with the existing direction and ledger code/time/reference/scope. Added a route-level privacy and no-write regression to the dedicated UX-10 test. UX-10 implementation candidate integrated; exact-head, design/device and policy acceptance outstanding. UX-02 shared package stays untouched. No competing branch edits or financial activation.


## UX-11 — notifications and activity (partial candidate)

Inspected the actual InboxItem allowlist, delivery/read timestamps, InboxCubit authoritative counts and acknowledgement refresh, and typed account event projection/filter. Independent Investor-only InboxDeliveryCard and RecordedAccountActivityRow added with responsive source-specific illustration, raw validated labels, recorded timestamps, exact cents and distinct request/posting/inbox semantics. No optimistic read marker, no notification financial inference, no new route or provider. Three candidate widget regressions cover exact-id acknowledgement, disabled action and typed signed amounts. Existing shared notification page, activity panel, data/Cubit, filters and read contracts unchanged. Active #163/#144/#135 overlap notifications_page.dart; #163/#139 overlap account_activity_panel.dart. Integration needs bounded coordination, then exact-head acceptance. UX-12–18 pending. No shared package or financial changes.

UX-11 bounded owner authorization #188/7771131859; notified #163/7771133134, #139/7771134035, #144/7771134843, #135/7771135642. Refreshed active PR write sets. Integrated InboxDeliveryCard into the existing notification list with unchanged Cubit, authoritative counts, pagination and session scope; acknowledgement remains exact-ID and disabled during busy/loading. Integrated RecordedAccountActivityRow into the existing filtered activity list; preserved source filters, loaded counts, read scope and routes. Added Home source-filter/no-write candidate regression. UX-11 implementation candidate integrated; exact-head engineering and visual acceptance outstanding. No shared data, package, backend, API, database, or competing branch modifications.


## UX-12 — You and local preferences (partial candidate)

Reviewed actual ProfilePage, ProfileDetails, ProfileRepository and ProfileState, English-only locale registration and fixed theme in app.dart. Independent profile presentation now groups existing read-only identity fields with an illustrated local hide/show control, scoped to the current ProfileBloc. Existing display-name versioned command, refresh, receipt and access checks remain unchanged; no server preference or identity change. One candidate route regression covers local privacy and zero profile mutations. Existing shared ProfilePage in screens/investor_pages.dart overlaps #163/#144. Profile-shell organization and actual local appearance/language preferences still need coordinated implementation and review. English-only approval constraint retained; no unsupported language or theme claimed. UX-12 remains partial; UX-13–18 pending. Engineering execution outstanding.

UX-12 bounded owner authorization #188/7771223381; notified #163/7771224243 and #144/7771225206. Refreshed active PR write sets. ProfilePage groups existing verification, local appearance, account services and session actions without changing callbacks or access predicates. LocalAppearancePanel selects actual Light/Mint theme via existing shehnatTheme(mint:...), with English fixed as the sole supported locale. Preference stored under independent device key investor.appearance.mint using existing live DemoRoot preference dependency; injected/test/demo app without that dependency uses session-local display state only. No demo prefix or financial store edits; no identity or API mutation. Added theme-switch/no-command regression. UX-12 integrated candidate; persistence failure handling and actual device/engineering acceptance remain to verify. UX-02 shared package untouched.


## UX-13 — Equity (implementation candidate)

Reviewed dedicated equity dashboard, owner-recorded capital, posted distribution pages, EquityAccess/EquityCapital/EquityStatement validation, loaded-history selection and existing access/route/cursor tests. Retained all server eligibility checks, session fences, denial clearing, pagination and loaded-only scope, financial flags and existing routes. Refined dashboard loaded totals, capital balance and signed entry rows, and distribution history monetary alignment using existing exact-cent presentation. Capital entries now retain recorded and effective dates, immutable references; an empty history with nonzero balance no longer claims no capital exists. Distribution history retains UTC filter, sort, exact references and loaded-only totals. Added two candidate regressions for actual capital route signed entries and exact large distribution cents. No API, authorization, ownership, valuation, return, Treasury, ledger or financial changes. Dedicated equity files had no overlapping changed paths in the refreshed inventory. Exact-head engineering/visual/device acceptance outstanding. UX-14–18 pending.

Source reconciliation against original Investor Experience Specification pages 48–50: UX-12-01/02 existing profile and grouped links, UX-12-03 device-local PreferencesCubit with Light/Mint, English-only and reduce motion; UX-12-04 existing documents/verification routes retained (full inventory review outstanding); UX-12-05 existing demo entry retained, Guide link depends on UX-14; UX-12-06 existing account-switch test plus candidate preference persistence/no-command tests. System reduce-motion flag never overridden false. Theme and motion preferences use independent non-sensitive device keys; demo/test instance without live store remains session-local. Do not classify UX-12 as complete until Guide/inventory and acceptance requirements are reconciled. UX-13-01–04 existing protected equity reads and presentation refined; UX-13-05 EQ-01–12 remain in canonical screen reconciliation, unsupported ownership, valuation, Treasury totals and document screens remain blocked under POL-11–13; UX-13-06 existing access/cursor tests plus candidate route tests, unexecuted. Guide scope UX-14-01–06 requires approved bilingual article register, offline topics/index, deterministic context and guarded links, two-interaction contextual help, local progress/reset and review. No approved article corpus or standalone Guide route found in repository; content approval and shared navigation coordination required before exposing it. UX-14–18 not accepted.


## UX-14 — Guide and learning (partial candidate)

Source: original Investor Experience Specification p50, UX-14-01–06. Added isolated local article register (six English editorial candidates, unapproved), approval/version and English-only publication filter, topic/keyword search, deterministic context mapping, guarded typed target callback, local article-only progress/reset Cubit and learning panel. No production article is marked reviewed, Arabic remains disabled, no AI, forecast, advice, support service, financial or network dependency. Three candidate tests cover fail-closed publication, contextual search, progress/reset and rechecking target permission. Existing router/profile and contextual entry points not modified; active #163/#144 overlap app_router.dart/profile; #163/#135 overlap screens.dart. UX-14-01 editorial bilingual approval, UX-14-03/04 guarded host integration and two-interaction entry points, UX-14-05 account-scoped host lifecycle, UX-14-06 offline/exact-head and content review remain outstanding. UX-15–18 pending. No CI bypass, shared package or financial changes.

UX-14 bounded owner authorization #188/7771404413; notified #163/7771405295, #144/7771406150, #135/7771407143. Added authenticated local /profile/guide extension, profile entry and verification/demo context links; no existing route removed or authorization redirect changed. GuideSessionProgress is router-owned, ephemeral, exact-session scoped and retired on replacement/logout/disposal; demo router separate. Typed target allowlist rechecks current session/access before activation. Unapproved content remains excluded, English only. Two candidate regressions cover session retirement and actual route fail-closed publication. Other contextual screen entry points need separate shared-file coordination; editorial bilingual approval and acceptance remain outstanding. UX-12-04 reviewed DocumentInventory metadata validation, current-session read fences, truncation/category handling, consent history and existing no-download contract; preserved. UX-12-05 now includes Guide and existing demo links, scoped preferences and original identity/account-switch regression retained. UX-12 implementation candidate, not accepted. UX-15–18 retained.

UX-14 static reconciliation detected the existing router_test.dart canonical 18 investor + 3 equity route counts. Guide registered in additive localUxScreens, and screenById includes the extension without changing legacy catalog counts. Added route/auth regression in dedicated Guide test; not executed.


## UX-15 — Educational simulator and guided demo (implementation candidate)

Original specification p51 UX-15-01–07. Inspected DemoRoot/DemoApp, DemoBackend mock-only HTTP client, DemoEngine contribution/funding/milestone/allocation state, account namespace, pending/withdrawal stores, existing isolation and widget tests. Existing engine always generates profitable deals; no new engine capability or financial rule added. Added independent DemoJourneySnapshot projection of earliest recorded mock contribution and actual funding/stages/posted allocation, with visible persistent pretend-money practice guide and exit on the demo banner. Added bounded integer-cent transient hypothetical net-rate calculator with positive, negative, zero and complete-loss examples; delay explanation explicitly not a recorded engine outcome. No API, network, account store or actual command dependencies. Existing profile reset/exit and namespace retained; reset creates fresh engine and practice state. Three candidate regressions verify exact arithmetic, actual mock outcomes/reset and offline widget behavior. UX-15-06/07 browser network capture, cross-tab last-write-wins limitation, device and exact-head acceptance still required; no claim of execution. UX-14 remains editorial/contextual integration blocked. UX-16–18 retained.


## UX-16 — Language, RTL, accessibility and appearance (partial candidate)

Original specification p52 UX-16-01–07. Extracted the new Investor-owned Guide, demo and profile preference/privacy copy into an English-only typed ExperienceCopy catalog, without editing shared InvestorStrings (active #163/#135). Existing Light/Mint PreferencesCubit and reduce-motion system override retained; no Arabic locale enablement. Excluded underlying demo navigation from focus while the practice overlay is open. Added candidate dual-theme contrast assertions and 320/1024, 200% text/RTL layout tests for the new learning and simulator components, including exact LTR/right-aligned monetary value. Source token calculation performed outside Flutter: Light/Mint primary text pairs all >=4.5; Light attention/surface 4.43 is used by shared chips/callouts for nontext icon/border (>=3), actual text uses ink. No shared token changes or blanket WCAG claim. Full shared-copy inventory, approved bilingual/Arabic catalog, all-screen focus/layout, TalkBack/VoiceOver and executed visual/device acceptance remain outstanding. UX-17–18 retained.


## UX-17 — Motion, performance and recovery (partial candidate)

Original specification p53 UX-17-01–07. Inspected InvestorLoading/InvestorNotice/InvestorReadView, startup recovery and shared ReadBloc. InvestorLoading now respects MediaQuery.disableAnimations, rendering a stable accessible pending label even when the visual label was suppressed; no fabricated progress fraction or financial command retries. Fixed local stage-copy interpolation during source readback. Added candidate reduced-motion/read-only retry and copy tests. Existing command locks, persisted intent, session fencing and error contracts remain unchanged. Confirmed source edge: ReadBloc._onRead catches quiet refresh errors without clearing ready data even for SessionRevoked/401/403/404/snapshot conflicts; _onMore already fails closed for these. Active #163/#139 modify read_bloc.dart, so no unauthorized correction; request bounded cross-domain coordination to reconcile actual denial behavior and tests. Startup/render/scroll benchmarks, bundle size, lifecycle/device measurements, offline and exact-head acceptance remain outstanding. UX-18 retained.


## UX-18 — Visual regression and usability (partial candidate)

Added UX18_ACCEPTANCE_MATRIX.md: checked 71 unique original logical screen rows (49 P, 14 B, 8 O inherited), 18 parent rows and 134 unique findings; all preserved without reclassifying completion. 21 original runtime routes + 1 local Guide extension retained, demo overlay separate. Extended the existing manual-test candidate capture harness with Guide/context, practice, hypothetical loss and Mint captures, plus compact/tablet/wide 200% Light/Mint local-component capture cases. Existing workflow command unchanged. No generated or approved golden baselines, no executed tests, no screenshots or timed usability/device/compliance acceptance. Arabic, prior shared-file/editorial blockers, full exact-head CI, full route/state matrix and staging UAT remain open.

UX-17 bounded correction: owner authorization #188/7787010601; notified #163/7787011428 and #139/7787012229. Verified all 16 competing open PR write sets; only #163/#139 overlap read_bloc.dart, both retain ordinary failure clearing. On #188, quiet refresh now clears old data for revoked session, 401/403/404, invalid responses, format/snapshot conflicts and unclassified errors. Only recognized transient transport/service interruptions may keep the previous read; a superseded pagination flag is released. Existing request-generation fences and ordinary failure behavior retained. Dedicated ux17_read_safety_test.dart adds denial, malformed snapshot, retry, transient and overlapping pagination regressions. Source candidate only; Flutter execution, performance measurements and exact-head manual-test acceptance remain outstanding. No change to competing branches, editorial/Arabic gates, shared package, backend/API/database, financial commands or release gates.

UX-14-02 follow-up against original specification: added explicit responsive topic selection to the dedicated local Guide panel; the selector is derived exclusively from published English articles, combines with the local keyword query, and does not affect contextual route guards or progress. No production editorial drafts approved and no Arabic topic exposed. Added dedicated synthetic-fixture widget regression (unreviewed and disabled-locale topics hidden, topic and keyword filter composition). Execution remains pending. No shared InvestorStrings, routes, package, network or financial changes.

UX-14/16/17 independent follow-up: learning progress now explicitly rejects unsupported locales and duplicate completion events; Guide result count/empty state is a live region for accessibility. Removed unused shared UI import in dedicated Guide panel without changing the shared package. Added two Guide regressions and five rendered read-recovery widget scenarios covering revocation, denial, changed/invalid snapshot and transient interruption. All are source candidates, not executed. Existing UX-17 read_bloc.dart and UX-14 topic filters preserved; all 16 current competing PR write sets checked with no overlap in this change. Editorial and English-only gates retained. No backend/API/database, real financial tracking, workflow or financial changes. Exact-head manual evidence workflow active but dispatch unavailable in connector; operator acceptance still required.
