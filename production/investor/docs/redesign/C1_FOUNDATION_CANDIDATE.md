# C1 illustrated foundation candidate

This record describes the integrated foundation candidate in PR #212, not C0/C1 or product acceptance. Historical context follows, with the current exact-source evidence below. The C0 test block was specific to the environment that ran C0: on 23 December 2026 the full Investor suite ran on the owner's Mac (Flutter 3.50.0, not the pinned 3.50.2) and passed 651/651 with clean static analysis at the commit that adds this sentence. That is engineering evidence, not acceptance; repeat it on 3.50.2. The supplemental validation workflow #213 has not merged as of this commit. On 24 December 2026 the owner approved merging this, with #215 and #216, into #212 ahead of that evidence. Exact-head supplemental validation is now verified at the reviewed source below; owner gallery and pilot visual review plus full CI Policy V2 acceptance remain required.

- Preserve existing shared semantic theme tokens; original brand assets untouched.
- Exported four individual 360px WebP crops from the recovered generated parent (ship, coffee, rice, wallet), verified composited on ivory. Other five concepts remain reference-only for later work. Decorative, excluded from semantics; generic ship fallback for unknown products.
- Existing routing and keyboard/deep-link/redirect rules stay intact. Only the main shell labels change (Explore, Investments, Account); supported locale remains English. Existing adaptive rail and narrow/large-text fallback retained. No new dependency or lockfile changes.
- New foundation test covers name-based art selection, bounded artwork and navigation copy.
- IR-04/05 auth and KYC source unchanged; per approved C2 owner gate, broader changes wait. Existing source review is not test acceptance.
- Source reviewed against #188 and C0 overlap record; no prior branch overwritten, no source changes to financial producers, gates or authorization.
- Historical local run above covers analysis and widget regression only. Pilot child branches have since integrated under owner approval; current supplemental validation is recorded below.


## Current C1A checkpoint — 24 December 2026

Reviewed source: `6d1a4765608328bb0587ec19bbe0d9838da43f16` on `feat/investor-illustrated-redesign` (#212, draft). Current foundation contains the original pilot code, separate participation screen and localized feature-string files, reusable component inventory, compatibility-library widget-part split, extracted opportunity surface, and development-only interactive gallery. The actual shared package organization and supplemental workflow are explicitly recorded in the plan; there is no authority to change existing CI policy, financial gates, shared behavior, live runtime or staging.

| Evidence | Result |
| --- | --- |
| [GitHub Actions run 51436065998 / job 158941045836](https://github.com/shabibmr/shehnat/actions/runs/51436065998/job/158941045836) | Success; exact checkout SHA confirmed in job logs |
| Flutter | 3.50.2, stable |
| `flutter pub get --enforce-lockfile` | Success |
| Architecture/offline configuration | 14/14 Python configuration tests; architecture checks pass |
| `flutter analyze --no-pub` | No issues found |
| `flutter test --no-pub` | 714/714 Flutter tests including six gallery widget cases |
| Isolated gallery capture | 2/2 (mobile and desktop), separate from the 714 |
| [Artifact 17707350381](https://github.com/shabibmr/shehnat/actions/runs/51436065998/artifacts/17707350381) | Candidate gallery PNGs and exact lockfile; expires 30 December 2026 |
| Full source-tree audit | 228 production Dart files read, exact blob SHAs matched; 115 public widget classes, including 89 reusable/feature-owned classes in 89 distinct files, 21 route-only widgets, five app/bootstrap widgets. All 65 relocated declarations confirmed. |
| Component use | Current exact-source component-to-consumer matrix and 12 feature/route groups recorded in [COMPONENT_INVENTORY.md](COMPONENT_INVENTORY.md#current-head-source-audit-and-adoption-matrix). 73/89 have a literal direct Investor lib constructor use, 29/89 have direct gallery samples; unused-looking components are not safe deletions. |

This runtime test evidence is tied to the cited SHA. A later documentation-only reconciliation does not constitute a fresh exact-head execution. C0 untouched baseline on the pinned SDK and prior branch/overlap decisions still need reconciliation; the passing combined-source run is not a baseline run. The gallery is a stand-alone debug-only target with synthetic fixtures, not a route or production Demo Mode. It has no production imports; normal/demo continue through shared Investor UI and existing state and authorization contracts.

## C1B and C2 — outstanding acceptance

1. Complete outstanding C0 and IR-02/03/17 foundation conditions, including remaining art assets, exact grouped amount display, independent responsive/appearance/text/accessibility coverage, and 1.15× navigation fit; real-route finite/reduced motion and validated success effect are not proven by gallery fixtures.
2. IR-02.11: owner reviews actual rendered gallery; independently verify appearance, direction and text scales, keyboard/accessibility, state preview and width/orientation. Record owner acceptance and freeze the canonical component list (CO-2) before bulk page migration.
3. IR-02.13: retain compatible public package imports, behavior and financial safeguards; validate `shehnat_ui` and Deal Broker as well as Investor using exact lockfiles/test gates, and applicable native/Web checks under CI Policy V2. Investor supplemental gallery passing does not prove shared package/Deal Broker acceptance. Existing #213 was open at the review; no merge or workflow change authorized by this reconciliation.
4. IR-02.12: continue page-specific adoption after C1B, integrated with the C2 Home, Explore and Opportunity Details and later four streams. Owner separately reviews actual pilot screens after applicable G1–G7/KEEP checks. Main synchronization follows C2, before feature streams.
5. Keep all 94 tasks (88 previous plus IR-02.08–13), 118 historical IDs, 71 logical screens, 18 Investor parents and 134 findings. The task register distinguishes scoped verification and implementation from acceptance. No checkboxes are accepted. Full CI Policy V2, native/platform/browser, device/UAT, security, compliance and financial safeguards remain mandatory; no unauthorized merge, staging write, deployment, live migration or activation.


## Foundation iteration following 8055c245

The preceding exact-head supplemental run [51442977912 / job 158964865753](https://github.com/shabibmr/shehnat/actions/runs/51442977912/job/158964865753) completed successfully. Reconstructed and hash-matched 720 tracked Investor/shared/Broker/CI-policy blobs before editing. On the new local candidate, pinned Flutter 3.50.2 / Dart 3.14.2, offline enforced lockfiles and static analysis for Investor and Deal Broker succeeded. Standalone money formatting smoke passed 33 assertions; local Flutter widget tests failed to initialize because sandbox loopback binding is prohibited. This is **not** widget failure evidence or acceptance. Hosted exact-head gallery capture/tests must run.

Production changes use the existing exact-cent formatter for grouped USD display and preserve canonical editable amounts; adaptive compact navigation measures localized labels at actual text scale and keeps an accessible selected caption when needed. Development-only gallery adds independent appearance, direction and fixture controls, component states, financial boundaries and confirmation/shipment samples. New source-structure guard checks separate public component declarations (lexical direct Flutter widget declarations only; not an AST proof). No new shared-package API, financial logic, deployment, migration or release entry point. Remaining artwork, exhaustive cross-app runtime/native acceptance, full visual/accessibility matrix, page adoption and both owner review gates remain open.


## Implementation-first iteration following 72446952

Added all five remaining prepared WebP illustrations, typed choices and a size/provenance manifest; expanded decode/fallback regression. Added the missing document catalogue entry and destination metadata; preserved the actual router and redirects. Added finite confirmation motion to the synthetic gallery and entrance motion to the existing Home and Details decorative artwork only. No new public widget classes. Production success animation adoption is not yet implemented. All changes remain candidates: no analyzer, test, build or capture executed as part of this iteration. Existing automatic required CI is unchanged. Owner requested consolidated verification at substantial approximately 25-point implementation milestones; gallery/freeze/pilot gates are still mandatory.
