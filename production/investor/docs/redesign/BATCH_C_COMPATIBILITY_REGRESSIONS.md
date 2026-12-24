# PR #212 — Batch C compatibility / regression source

**24 December 2026 — candidate only.** Branch `redesign/compatibility-regressions`; started at the then-current draft parent HEAD `e66a512b3122dec67c66586a9f37a55b83f1bc72`. Parent target: `feat/investor-illustrated-redesign`. No acceptance checkbox or canonical tracker modified.

## Coordination and scope

- Followed root AGENTS.md, CI_POLICY_V2.md, redesign plan/checklist and the owner implementation-first cadence. Parent coordination comment [8018494075](https://github.com/shabibmr/shehnat/pull/212#issuecomment-8018494075) reserved **new** Batch C files only.
- At branch creation, Batch B `redesign/c0-reconciliation` was zero ahead of its common base; subsequently it was two commits ahead with only `production/investor/docs/redesign/C0_PARALLEL_BATCH_B_RECONCILIATION.md` changed. Parent subsequently advanced to `b68f5dbae4a147460dc1f3135b6280327d8dd556` with changes to Home and activity production source, activity/navigation-fit tests and canonical task register. Neither write set intersects these four new files. The coordinator owns reconciliation and any changes to existing tests.
- Existing fixtures, tests, package, lockfiles, production APIs and logic, artwork, trackers and CI workflows are read-only here. No merge, deployment, activation, staging or migrations.
- Do not replace existing tests with these additions. Reconcile against the current parent and B evidence before integration, review overlapping scenarios (particularly Home and navigation), and retain the stronger assertions. No independent merge.

## IR-02.13: shared package compatibility

Reviewed manual-test parent baseline `0042b96257ed35d4bee85573ff2496f83f002b9c` against exact Batch C start SHA. Source/blob comparison (not Flutter execution):

| File / contract | Result |
|---|---|
| `production/packages/shehnat_ui/lib/shehnat_ui.dart` | Both blob SHAs `51e602d387be19e77e0a4c0712d074735cca0840`: identical barrel exports. |
| `production/packages/shehnat_ui/pubspec.yaml` | Identical blob `cd4dd5d9b3b403d0c06e4ec6f08f5bc0d0157c9`; both consumer pubspecs still point to ../packages/shehnat_ui. |
| Investor lockfile | Identical blob `2aeedf573142becdb5404eb6049e54acaa4c575a`. |
| Deal Broker lockfile | Identical blob `45ac9d9031e8d7a866ff7fd887efe4744b12f52e`. |
| `components.dart`, `information.dart`, `semantic_information.dart` | All 27 relocated public class declarations/bodies matched their original source text exactly after omitting the part directive and any preceding class comments. These remain parts of their original library; constructor bodies and private library scope are retained. This is a textual check, not AST/behavior acceptance. |
| Consumer review | Investor Home uses public barrel (button, panel, metric group, financial information); existing Investor modern_ui_components_test, semantic_information_test, structured_information_test, shehnat_confirmation_test, shareable_widget_architecture_test exercise public rendering and source layout. Deal Broker funding, overview, owned-listings, review, onboarding, plan, expenses, sales, operations, bank/wallet and settlement pages import the same barrel (document headers, panels, money rows, data tables, timeline, forms, actions, callouts). No consumer migration requested. |

New `production/deal_broker/test/redesign_batch_c_compatibility_test.dart`: two widget configurations (compact LTR light and wide RTL/Mint, 1.5x scale), covering the broker-style public components together, exact signed/currency direction and source metadata, timeline states, read-only field and explicit confirmation/cancel. Local test counter only; no broker command or network. Existing Investor tests cover the complementary shared-package contracts; do not duplicate their component micro-tests. This proves neither actual device nor strict analysis until executed.

## IR-03.06 / IR-06.06 new source

- `production/investor/test/redesign_batch_c_navigation_test.dart`: two complete 21-route session/destination matrices (restoring, signed out, forced registration, signed in; pending, unavailable, suspended, verified, shareholder), plus one actual app identity-generation/privacy test using the existing Google session and participation fixtures.
- `production/investor/test/redesign_batch_c_home_states_test.dart`: 12 widget instances, six Home states per Normal and Demo (empty, active, partial, failed, restricted, loading). Normal uses existing InvestorFixture; Demo uses DemoHarness and real DemoBackend on manual clock, with fault injection only at read boundaries. Uses actual ShehnatInvestorApp in both modes, with DemoSessionRepository, isolated demo stores and DemoControls for the synthetic responder. It is not a test of authenticating or toggling DemoRoot itself, which the existing demo_widget_test covers. Seeded synthetic holdings are local; the tests monitor requests to prevent financial/non-read dispatch (allow only the already read-only quantity batch POST). Checks count/amount privacy, unknown balance, deferred load completion, restricted routes/no shortcuts, verified Home inbox return and command-route reachability, compact and wide layouts, no secure storage writes and no financial mutation. No production fixture changes.
- New candidate total: 17 test instances (12 Home, 3 navigation/session, 2 Broker). Assertions are source only until consolidated execution. Source may require fixes after exact-head analysis or runtime execution. No new test is marked passed.

## KEEP regression reuse and remaining acceptance

The register remains authoritative; the table is a **source coverage map**, not a claim that any KEEP row passed on the candidate. Reuse the listed already-existing tests rather than reimplementing domain assertions. Execute selected KEEP suites on integrated exact SHA; run full mandatory checks at the policy boundary.

| KEEP | Existing regression source inspected/reused | Batch C delta / retained work |
|---|---|---|
| 01 routes / deep links | router_test, investor_navigation_test, demo/demo_widget_test (route load), equity_access_test | Full route-state matrices; actual Home inbox push/back and verified/restricted wallet routes in both modes. Browser history/back and notification targets still need consolidated browser evidence. |
| 02 session / access | session_lifecycle_test, auth_session_widget_test, token_refresh_test, logout_recovery_test, read_bloc_test | Home privacy reset on retired identity generation, new balance and no stale projection; keep auth/provider, API and durable receipt cases. |
| 03 registration/legal | investor_registration_test, legal_consent_history_test, legal_documents_test | Registration route across entire catalogue; existing version/identity/consent history cases remain. Actual onboarding/consent route changes need feature-stream tests. |
| 04 KYC | kyc_bloc_test, kyc_data_test, kyc_repository_test, kyc_widget_test | Restricted Home and wallet deep-link cases; existing upload scanner, corrections, exact consent/evidence revisions, identity and duplicate-submit tests retained. No staff approval simulation in live mode. |
| 05 money/participation | money_test, investment_calculator_test, participation_bloc_test, accelerated_a03_durable_store_test, accelerated_a03_receipt_test | New Home assertions never turn an unresolved/partial projection into a zero balance or dispatch a command; existing exact-cent loss, review, same-key retry, receipt, consent and limit tests remain authoritative. |
| 06 #210 deal/quantities | deal_amount_test, shipment_quantities_test | Reuse existing actual Home/detail/review/historical approved amount and unit-version assertions; active/partial Home tests retain operational row. |
| 07 holdings/history | portfolio_pagination_test, posted_statement_test, holding_filter_test | Cross-mode empty vs active vs partial discontinuity, unknown aggregate counts visible as unavailable rather than fabricated empty; existing exact return, refund, version, cursor and blocking checks retained. |
| 08 wallet | top_up_cubit_test, wallet_statement_bloc_test, withdrawal_cubit_test (+ cases), withdrawal_outcome_test | No Home commands while loading/failed/restricted, verified read-only navigation to add-funds. Keep proof/non-crediting, statement filters, replay/outcome, session and permission tests. |
| 09 inbox/profile/banks | notification_inbox_test, profile_bloc_test, bank_accounts_widget_test, support_reference_test | Actual Home inbox navigation/return; retain inbox ownership/read cursor, profile validation, bank verification/permission and logout tests. |
| 10 equity | equity_access_test, equity_statement_test, equity_history_panel_test | All equity route destinations deny missing/suspended/unverified/nonshareholder access; retain read-only authoritative records and policy checks. |
| 11 authenticated demo | demo/demo_isolation_test, demo/demo_backend_test, demo/demo_widget_test, restored_ui_matrix_fixture | Real screens over synthetic backend with explicit demo label, isolated store, manual clock and no financial dispatch in 6 Demo states. Retain separate actual entry/exit/reload and synthetic command/recovery suite. |
| 12 language/layout | no_hardcoded_strings_test, instant_format_test, responsive_accessibility_test, route_accessibility_sweep_test, restored_ui_matrix_test | Home active state checks compact/wide in both modes, Broker shared components RTL/LTR and enlarged text. No new production language or appearance mapping; existing whole-app matrices remain needed. |

## Validation handoff

No discretionary tests, analyzer, builds, captures or workflow dispatch performed in Batch C by owner instruction; Flutter/Dart are not installed in the available command environment. Reuse exact-source historical Investor evidence (51436065998 / job 158941045836 at 6d1a4765, 714 widget/unit tests, 14 config checks and analyzer; 51442977912 at 8055c245 as recorded in parent) only for those SHAs. Do not infer acceptance of this branch or Broker compatibility.

The main-targeted Production Investor and Production Deal Broker PR workflows are configured for main; the supplemental component gallery workflow push trigger is scoped to the parent redesign branch. A child PR targeting the redesign branch alone does not establish mandatory validation. No change to their triggers or CI policy. Main protection read returned 403; enforce gates manually until verified by administrator.

At consolidated validation: review current A/B/parent changes and test overlap; run strict analyzer, enforced lockfile and Flutter unit/widget/config/architecture suites for both consumers and package analysis/applicable tests on integrated SHA, applicable platform rotation and final all-platform acceptance under CI Policy V2, plus existing browser batch, product/compliance and gallery/C2 owner gates. Record exact source/run/job/count including failures; only the integration coordinator may update the canonical 94 tasks, 118 historical IDs and KEEP row evidence. C0, catalogue freeze, pilot approval, staging UAT and release authorization remain open.
