# Investor Modern Light v2 — manual-test adoption

Source baseline: 4298a6653ea7e0598711a155c2987f63ad90e1b5. Shared package reused unchanged. This is an implementation candidate, not final visual or engineering acceptance.

| Screen group | Adoption |
|---|---|
| Authentication / registration | Welcome logo uses supplied full master via ShehnatLogo; flat canvas and shared buttons; login/registration use common frame |
| KYC / legal review / status | Shared frame, persistent input labels and buttons; pending/returned feedback styled; legal consent and submit conditions unchanged |
| Dashboard | Wallet/hold grouping, adaptive gated shortcuts, responsive content |
| Shipments / opportunity / participation | Shared journey layout and current exact-cent funding display; risk callout; existing review and command paths unchanged |
| Portfolio / settlement / holdings | Shared journey layout and updated shared panels; existing filters, detail and statement code retained |
| Wallet / statements / top-up / withdrawal | Shared journey and common frame; restriction callout; existing ledger, bank verification and transaction controls retained |
| Profile / bank accounts / documents / notifications | Common frame, grouped profile form, account empty/error states, document feedback, notification error tone |
| Equity / capital / Treasury | Common frame and shared components; existing authorization and financial reads unchanged |

No changes to router, auth/session BLoCs, API models or commands, database, package dependencies, deployment, financial confirmation helper or gates. The display-only progress ratio is rounded down to basis points, rejects invalid/oversubscribed values and is not used for eligibility. Welcome uses the supplied shared-package original PNG (the Investor legacy asset remains untouched). English only remains the approved locale; RTL-safe presentation is not a claim of Arabic translation.

Regression sources: `test/modern_investor_layout_test.dart` and existing `test/modern_ui_components_test.dart`. The new tests cover responsive geometry, navigation rendering and exact-cent funding ratio; approved screenshot/golden baselines, real browser/device visual inspection, analysis, unit/widget execution and full platform acceptance are outstanding. No fabricated acceptance.

Concurrent work: PRs #163, #139, #144 and #135 overlap Investor presentation files. This manual-test-only candidate must be semantically reconciled with their accepted changes before integration; do not overwrite active work. No changes to those branches.

Concurrent manual-test commit 0b239c42fe76685f07db26e1f3e7922c16196cce was preserved and the UI candidate was reapplied on top: demo entry, profile reset/exit, demo picker injection and all other demo implementation changes retained. Both demo and regular journeys use the shared screen frame. No demo or live financial behavior was rewritten.

## Follow-up visual refinement and validation

Portfolio net contribution emphasis, posted settlement agreement callout, empty holding filters, statement amount typography and error feedback, withdrawal restrictions and empty history, equity errors and KYC status errors are refined without changing calculations, state transitions or authorizations. The demo refresh regression distinguishes determinate funding progress from indeterminate loading. Actual screenshots and CI results remain pending until run and reviewed. No golden baseline is approved yet.

### Supplemental branch validation

The dedicated `Investor manual-test visual and engineering evidence` workflow uses the existing pinned Flutter toolchain, locked dependency resolution, strict analysis, unit/widget tests, architecture and build configuration checks, browser contribution-lock regression, disconnected Web smoke, CI-only signed Android smoke and unsigned iOS smoke. It runs on manual-test only, does not alter main/PR workflows or count as synchronized-main release acceptance. The separate capture harness `test/visual/modern_light_capture.dart` captures 18 candidate images using the real screen tree and isolated fixed-clock demo data. The explicit capture command writes only candidate files, not approved baselines. Review actual output for logo, layout, large text, contrast and copy before adopting any golden; no screenshot is pre-approved. Widget geometry regressions remain separate. No deployment or financial gate actions.

## SHEHNAT Dimensions — 2.5D illustration adoption

Original transparent SVG artwork and equivalent dependency-free native vector geometry are retained in shehnat_ui. Investor welcome, quick actions, wallet KPI, shipment cards/details and all five bottom/rail destinations use the illustrations. No photos or raster backgrounds are added. Original logo and evidence records remain untouched. Financial amounts, status and eligibility remain textual and authoritative; illustrations are decorative only. Selected navigation retains its indicator and labels, disabled shortcuts retain null callbacks. This is a candidate pending exact-head analysis, widget tests and screenshot review.

### Expanded Dimensions adoption

The original SVG/native geometry cargo illustration includes refined rail, bridge windows, antenna and container ribs. Optional decorative artwork now extends the shared standard button, empty-state and Investor purpose panel. Explicit integrations cover KYC, bank accounts, wallet funding/withdrawals, documents, notifications, profile shortcuts, participation review, statement downloads and portfolio/transaction empty states. Existing callback conditions, copy, routes, loading indicator and semantic financial status remain intact. The new widget regression checks illustrated standard button loading/disabled behavior and empty-state copy. No approved screenshot baseline is implied.

### Full route adoption and nested presentation pass

Dedicated illustrations now cover Login, Registration, KYC status, Profile, participation (including recorded confirmation), Portfolio, Investment details, Equity, Equity Capital and Treasury; together with prior work this covers all 21 routed screens at source level. The purpose panel stacks at narrow/large text sizes. Shared empty states use contextual or generic vector art, confirmation dialogs accept explicit contextual art (withdrawal, bank removal, demo reset), and theme tokens style dialogs and filter chips. Financial status symbols, accessibility labels, loading indicators, risk checkboxes, receipt references, and confirmation actions are retained. No artwork is used as evidence or as a substitute for a status. Visual acceptance still requires actual captures, interaction-state inspection and owner-approved baselines. Browser replay regression separately identified loss of the Dart exception at the JS Promise boundary; the lock adapter preserves the original error/stack and rethrows after lock release, with no change to command payload, acquisition or retry policy. Android plugin-resolution failure is infrastructure evidence, not a UI source defect.

### Expanded visual candidate matrix

All 21 real routes are included at 390×844 and 1440×1000. Authentication uses local registration fixtures; a holding is created by the isolated DemoEngine before capturing investment details. Registration validation, participation review/receipt, reset confirmation and a clearly identified component-state fixture extend the matrix to 52 candidate PNGs (26 per viewport). Inter and Manrope are explicitly loaded for legible candidate text. No approved goldens are created, and fixture captures do not substitute for real-device or live/staging acceptance. Added narrow/large-text purpose-panel and confirmation cancellation regressions; the browser suite asserts typed exception identity and release after failure. Candidate execution and inspection remain outstanding.

### Structured information design

New `ShehnatFact` and `ShehnatDataGrid` components distinguish existing formatted labels and values, provide responsive natural-height metric cells and preserve complete source copy without interpreting monetary strings. Panels optionally include transparent Dimensions artwork. Dashboard and portfolio summary, posted settlement summary/history, period statement balances, route/logistics, funding and participation terms, contribution review, profile personal information, KYC review, equity summaries, withdrawal and funding receipts, document and notification metadata adopt the shared hierarchy. Existing exact-cent calculations, scope disclosures, record references, authorization conditions and callbacks remain unchanged. No charts infer unrecorded performance, actual vessel route or approval. Further rendered visual inspection and exact-head acceptance remain required.

Structured-information regressions retain exact formatted negative amounts, large exact values, responsive natural-height cells, and separate statement label/value text. Previous route-walk failure was an offscreen treasury button tap; reveal the actual control before tapping, preserving all navigation assertions.

### Food-export demo and dollar presentation

New demo data uses a separate v2 synthetic namespace, preserving the old v1 data rather than rewriting past simulated transactions. All new shipment funding targets are whole container-lot costs in the inclusive $40,000–$300,000 range. Food catalog uses plausible exporter origins; assumed per-tonne costs and bundled handling are simulation inputs, not freight quotes. Expected sale is a distinct projected value and may exceed the funding target. Benchmarks: APEDA March 2026 rice dashboard (Indian basmati ~$1,075/t); World Bank June 2026 Pink Sheet (May Arabica ~$6.95/kg, Robusta ~$3.67/kg, coconut oil ~$2,244/t, palm oil ~$1,140/t). Other unit values and shipment charges are illustrative. No actual pricing or production accounting changes. Display uses dollar symbols and exact cent formatting while internal USD codes, exports and API validation retain their currency contracts.

Contrast: all twelve retained SVGs and the native painter share the revised teal/gold/slate palette and contour geometry, with pale adaptive contours over dark surfaces. No opaque background is introduced. Dollar display regressions retain exact existing values and negative signs; the API currency code remains USD. Demo tests cover 100 deterministic seeds and verify food identity, origin and lot cost. Benchmark references: https://apeda.gov.in/sites/default/files/2026-06/MIC_March_Monthly_dashboard_Rice_290426.pdf and https://thedocs.worldbank.org/en/doc/74e8be41ceb20fa0da750cda2f6b9e4e-0050012026/related/CMO-Pink-Sheet-June-2026.pdf . These are historical reference inputs, not live quotes.

### Exact-head accessibility correction

Workflow 49767201774, job 153317472754: strict analysis passed; 525 tests passed, 17 failed. Food lot economics and demo isolation explicitly passed. Twelve route sweeps reported 4.18:1 muted label contrast on the sage emphasis surface. The shared fact component now chooses normal ink when muted ink fails 4.5:1 against its actual background. Five legacy currency-display failures are corrected with exact dollar-format expectations, retaining original financial values and counts. Added light/mint text contrast coverage; no accessibility thresholds or financial assertions relaxed. Acceptance must be rerun at the corrected HEAD.
